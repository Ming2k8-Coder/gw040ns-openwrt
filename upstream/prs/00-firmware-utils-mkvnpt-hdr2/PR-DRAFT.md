# PR #0 (`openwrt/firmware-utils`) — `add mkvnpt-hdr2 image header generator and verifier`

- **Target repo**: `openwrt/firmware-utils` (`main`, tested against `ee373272424c`)
- **Prepared branch**: `add-mkvnpt-hdr2` (commit `3c9a294` in local scratch checkout)
- **Patch file**: [`0001-add-mkvnpt-hdr2-image-header-generator-and-verifier.patch`](0001-add-mkvnpt-hdr2-image-header-generator-and-verifier.patch)
- **License**: `GPL-2.0-only`
- **Author / DCO**: `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

---

## PR Title
`add mkvnpt-hdr2 image header generator and verifier`

## PR Description (Ready to Paste)
```markdown
Add `mkvnpt-hdr2`, a standalone zero-dependency ANSI C utility to wrap,
finalize, and verify 256-byte VNPT/EcoNet `HDR2` firmware headers used
by the VNPT iGate GW040-NS (Airoha EN7523) stock U-Boot bootloader.

### Header Layout (256 bytes, little-endian u32 fields)
- `0x00..0x03`: Magic `"HDR2"`
- `0x04..0x07`: Header length (`0x00000100` = 256)
- `0x08..0x0b`: Total image length (header + payload)
- `0x0c..0x0f`: Bitwise-inverted IEEE 802.3 CRC32 over `[0x100 .. img_len)`
- `0x10..0x2f`: Software version string (zero-padded, default `"G040E5VN0T0203\n"`)
- `0x30..0x4f`: Hardware/build tag string (zero-padded, default `"000_010_000_000\n"`)
- `0x50..0xff`: Reserved (zero-filled)

### Commands
- `mkvnpt-hdr2 wrap <in.bin> <out.bin> [version] [tag]`
- `mkvnpt-hdr2 finalize <prefixed.bin> [version] [tag]`
- `mkvnpt-hdr2 verify <hdr2.bin>`

### Motivation
Replaces inline `python3 -c` image build recipes when packaging FIT+SquashFS
images for VNPT EN7523 devices in OpenWrt `target/linux/airoha/image/en7523.mk`.

### Testing Performed
- Compiled cleanly inside `openwrt/firmware-utils` (`ee373272424c`) via CMake with `-O2 -Wall -Wextra -Werror`.
- Verified `git apply --check` cleanly against `openwrt/firmware-utils@ee373272424c`.
- Unit-tested `wrap`, `finalize`, `verify` (byte-identical output, IEEE inverted CRC32 cross-check) and negative 1-bit payload corruption rejection.
- Verified against two real GW040-NS `sysupgrade.bin` images:
  - `v1.2.0-gw040ns`: `OK: HDR2 valid (hdr_len=256 img_len=15466500 crc=0x29a15172)` (previously booted on real GW040-NS hardware)
  - `openwrt@2d24f29baa2b` base-board candidate: `OK: HDR2 valid (hdr_len=256 img_len=8388612 crc=0x671f20e7)` (host-verified only; not yet flashed to hardware)

### Not Tested
- Stock U-Boot TFTP recovery path using `mkvnpt-hdr2`-generated headers on the `openwrt@2d24f29baa2b` candidate image has not yet been tested on physical hardware.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
