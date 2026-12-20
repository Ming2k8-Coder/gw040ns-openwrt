#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""
Offline unit & integration tests for:
  1. upstream/series/04-hdr2-fit-firmware-image/mkvnpt-hdr2.c (compile, wrap, finalize, verify, corrupt-CRC reject)
  2. scripts/verify-hdr2-fit.py (optional real firmware check if present)
"""
import os
import pathlib
import struct
import subprocess
import sys
import tempfile
import zlib

REPO = pathlib.Path(__file__).resolve().parent.parent
MKHDR2_SRC = REPO / "upstream/series/04-hdr2-fit-firmware-image/mkvnpt-hdr2.c"
VERIFY_PY = REPO / "scripts/verify-hdr2-fit.py"


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gw040ns-hdr2-test-") as td:
        td_path = pathlib.Path(td)
        mkhdr2_bin = td_path / "mkvnpt-hdr2"

        # 1. Compile mkvnpt-hdr2.c strictly with -Wall -Wextra -Werror
        subprocess.check_call([
            "gcc", "-O2", "-Wall", "-Wextra", "-Werror",
            str(MKHDR2_SRC), "-o", str(mkhdr2_bin),
        ])
        print("[PASS] Compiled mkvnpt-hdr2.c with -Wall -Wextra -Werror")

        # 2. Test wrap + verify + Python CRC cross-check
        payload = b"\xd0\x0d\xfe\xed" + os.urandom(4096)
        raw_in = td_path / "payload.bin"
        wrapped = td_path / "wrapped.bin"
        raw_in.write_bytes(payload)

        subprocess.check_call([str(mkhdr2_bin), "wrap", str(raw_in), str(wrapped)])
        subprocess.check_call([str(mkhdr2_bin), "verify", str(wrapped)])

        data = wrapped.read_bytes()
        magic, hdr_len, img_len, crc_hdr = struct.unpack("<4sIII", data[:16])
        assert magic == b"HDR2"
        assert hdr_len == 256
        assert img_len == 256 + len(payload)
        assert crc_hdr == ((~zlib.crc32(payload)) & 0xFFFFFFFF)
        assert data[0x10:0x1f] == b"G040E5VN0T0203\n"
        assert data[0x30:0x40] == b"000_010_000_000\n"
        print("[PASS] mkvnpt-hdr2 wrap/verify matches IEEE inverted CRC32 and header layout")

        # 3. Test finalize workflow (prefix + finalize)
        prefixed = td_path / "prefixed.bin"
        prefixed.write_bytes(b"HDR2" + b"\x00" * 252 + payload)
        subprocess.check_call([str(mkhdr2_bin), "finalize", str(prefixed)])
        assert prefixed.read_bytes() == data
        print("[PASS] mkvnpt-hdr2 finalize produces byte-identical output to wrap")

        # 4. Negative test: 1-bit flip in payload MUST fail verify
        corrupted = td_path / "corrupted.bin"
        bad = bytearray(data)
        bad[300] ^= 0x01
        corrupted.write_bytes(bad)
        rc = subprocess.call([str(mkhdr2_bin), "verify", str(corrupted)],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        assert rc != 0, "mkvnpt-hdr2 verify MUST reject corrupted payload!"
        print("[PASS] mkvnpt-hdr2 verify rejects corrupted CRC32")

        # 5. Optional real v1.2.0 firmware verification if present locally
        real_fw = REPO.parent / "releases/gw040-ns-v1.2.0/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin"
        if real_fw.is_file():
            subprocess.check_call([str(mkhdr2_bin), "verify", str(real_fw)])
            subprocess.check_call([sys.executable, str(VERIFY_PY), str(real_fw)])
            print(f"[PASS] Verified real release artifact with both mkvnpt-hdr2 and verify-hdr2-fit.py")
        else:
            print("[INFO] Local v1.2.0 firmware artifact not present; skipped real-image cross-check")


if __name__ == "__main__":
    main()
