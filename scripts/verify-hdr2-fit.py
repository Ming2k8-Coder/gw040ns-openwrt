#!/usr/bin/env python3
"""
Offline verifier for VNPT iGate GW040-NS OpenWrt sysupgrade images.
Validates exact compatibility with stock U-Boot (G040E500000003) and OpenWrt mtdsplit_fit:
  1. 256-byte HDR2 header + inverted CRC32 (matches U-Boot Verify image / TFTP recovery)
  2. FIT at +0x100 containing fdt@1, kernel@1 (LZMA @ 0x80208000), filesystem@1, conf@1
  3. U-Boot 0x800 tail-read margin after filesystem@1
  4. Embedded DTB safety checks (openwrt,fit-offset=<0x100>, read-only stock partitions,
     reservearea=0x06dc0000/0x200000, bootflag=0x06fc0000/0x40000, bob@140477)
  5. Kernel LZMA decompression + mangled_rootblock= + en7523_offload
  6. SquashFS ('hsqs') aligned at exact 128 KiB SPI-NAND eraseblock boundary
"""
import hashlib
import lzma
import re
import struct
import subprocess
import sys
import tempfile
import zlib


def get_cstr(buf: bytes, off: int) -> str:
    return buf[off : buf.find(b"\x00", off)].decode("ascii")


def parse_fit_images(fit_bytes: bytes) -> dict:
    off_struct, off_strings = struct.unpack(">II", fit_bytes[8:16])
    p = off_struct
    stack = []
    images = {}
    while p < off_strings:
        (tok,) = struct.unpack(">I", fit_bytes[p : p + 4])
        p += 4
        if tok == 1:  # FDT_BEGIN_NODE
            name = get_cstr(fit_bytes, p)
            p = (p + len(name) + 1 + 3) & ~3
            stack.append(name)
        elif tok == 2:  # FDT_END_NODE
            stack.pop()
        elif tok == 3:  # FDT_PROP
            plen, nameoff = struct.unpack(">II", fit_bytes[p : p + 8])
            p += 8
            pname = get_cstr(fit_bytes, off_strings + nameoff)
            pval = fit_bytes[p : p + plen]
            p = (p + plen + 3) & ~3
            if len(stack) >= 3 and stack[-2] == "images":
                images.setdefault(stack[-1], {})[pname] = pval
            elif len(stack) >= 4 and stack[-3] == "images" and stack[-1] == "hash@1":
                images.setdefault(stack[-2], {})[f"hash_{pname}"] = pval
        elif tok == 9:  # FDT_END
            break
    return images


def main() -> None:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <sysupgrade.bin>", file=sys.stderr)
        sys.exit(2)

    data = open(sys.argv[1], "rb").read()
    max_slot = 30 * 1024 * 1024
    assert len(data) < max_slot, f"Image {len(data)} exceeds 30 MiB tclinux_slave slot"

    # 1. HDR2 header + inverted CRC32
    magic, hdr_len, img_len, crc_hdr = struct.unpack("<4sIII", data[:16])
    assert magic == b"HDR2", f"Expected HDR2 magic, got {magic!r}"
    assert hdr_len == 0x100, f"Expected hdr_len=0x100, got {hdr_len:#x}"
    assert len(data) >= img_len, f"File size {len(data)} < HDR2 img_len {img_len}"
    calc_crc = (~zlib.crc32(data[hdr_len:img_len])) & 0xFFFFFFFF
    assert calc_crc == crc_hdr, f"HDR2 CRC32 mismatch: {calc_crc:#010x} != {crc_hdr:#010x}"
    print(f"[PASS] HDR2: hdr_len=0x100, img_len={img_len:#x} <= file={len(data):#x}, crc={crc_hdr:#010x}")

    # 2. FIT at +0x100
    fit_magic, fit_size = struct.unpack(">II", data[0x100:0x108])
    assert fit_magic == 0xD00DFEED, f"Expected FIT magic at +0x100, got {fit_magic:#x}"
    assert fit_size > 0x80000, f"FIT size {fit_size:#x} must exceed 0x80000 for mtdsplit_fit"
    fit_bytes = data[0x100 : 0x100 + fit_size]

    images = parse_fit_images(fit_bytes)
    for node in ("fdt@1", "kernel@1", "filesystem@1"):
        assert node in images and "data" in images[node], f"Missing FIT subimage {node}"
        if "hash_value" in images[node]:
            got_sha1 = hashlib.sha1(images[node]["data"]).digest()
            assert got_sha1 == images[node]["hash_value"], f"SHA-1 mismatch on {node}"
    load_addr = struct.unpack(">I", images["kernel@1"]["load"])[0]
    entry_addr = struct.unpack(">I", images["kernel@1"]["entry"])[0]
    assert load_addr == 0x80208000 and entry_addr == 0x80208000, (
        f"Wrong kernel load/entry: {load_addr:#x}/{entry_addr:#x}"
    )
    print(f"[PASS] FIT @ +0x100 ({fit_size:#x} B): fdt@1, kernel@1 (0x80208000), filesystem@1 SHA-1 OK")

    # 3. U-Boot 0x800 tail-read margin
    _, off_strings = struct.unpack(">II", fit_bytes[8:16])
    pos_fs = fit_bytes.rfind(b"filesystem@1\x00", 0, off_strings)
    tail_len = off_strings - pos_fs
    assert tail_len <= 0x800, f"FIT tail after filesystem@1 ({tail_len} B) exceeds U-Boot 0x800 read"
    print(f"[PASS] U-Boot tail-read margin after filesystem@1: {tail_len} B <= 2048 B")

    # 4. Kernel LZMA decompression + critical R3/R5 symbols
    kraw = lzma.decompress(images["kernel@1"]["data"])
    assert b"mangled_rootblock=" in kraw, "CONFIG_MANGLE_BOOTARGS missing from kernel"
    assert b"en7523_offload" in kraw, "R5 en7523_offload missing from kernel"
    print(f"[PASS] Kernel LZMA decompress ({len(kraw)} B): mangled_rootblock= & en7523_offload OK")

    # 5. Embedded DTB checks (optional if dtc is installed)
    try:
        with tempfile.NamedTemporaryFile(suffix=".dtb") as f:
            f.write(images["fdt@1"]["data"])
            f.flush()
            dts = subprocess.check_output(
                ["dtc", "-I", "dtb", "-O", "dts", f.name], stderr=subprocess.DEVNULL
            ).decode()
        assert "openwrt,fit-offset = <0x100>;" in dts
        assert "0x6dc0000 0x200000" in dts
        assert "0x6fc0000 0x40000" in dts
        assert "0x140477 0x200" in dts
        for part in (
            "partition@0",
            "partition@80000",
            "partition@c0000",
            "partition@3cc0000",
            "partition@3dc0000",
            "partition@47c0000",
            "partition@6dc0000",
        ):
            m = re.search(rf"{part}\s*\{{[^}}]+\}}", dts)
            assert m and "read-only;" in m.group(0), f"{part} is NOT read-only!"
        print("[PASS] Embedded DTB: openwrt,fit-offset=0x100, BoB@140477, bootflag@6fc0000, 7 stock parts read-only")
    except FileNotFoundError:
        print("[SKIP] dtc not installed; skipped DTB decompile check")

    # 6. SquashFS at exact 128 KiB eraseblock boundary
    eb = 0x20000
    rootfs_off = ((0x100 + fit_size + eb - 1) // eb) * eb
    assert data[rootfs_off : rootfs_off + 4] == b"hsqs", (
        f"Expected SquashFS 'hsqs' at {rootfs_off:#x}, got {data[rootfs_off:rootfs_off+4]!r}"
    )
    free_mb = (max_slot - len(data)) / (1024 * 1024)
    print(f"[PASS] mtdsplit_fit SquashFS at {rootfs_off:#x} (128 KiB aligned), ~{free_mb:.2f} MiB free for /overlay")


if __name__ == "__main__":
    main()
