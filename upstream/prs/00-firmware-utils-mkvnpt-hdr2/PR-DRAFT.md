# PR #0 (`openwrt/firmware-utils`) — `mkvnpt-hdr2: add tool for VNPT/EcoNet HDR2 firmware images`

- **Target repo**: `openwrt/firmware-utils` (`master`, latest HEAD `ee373272424c`)
- **Fork & pushed branch**: [`gianguyen14/firmware-utils:add-mkvnpt-hdr2`](https://github.com/gianguyen14/firmware-utils/tree/add-mkvnpt-hdr2) (commit `6bc6a39`)
- **Compare URL**: `https://github.com/openwrt/firmware-utils/compare/master...gianguyen14:firmware-utils:add-mkvnpt-hdr2`
- **Patch file**: [`0001-mkvnpt-hdr2-add-tool-for-VNPT-EcoNet-HDR2-firmware-i.patch`](0001-mkvnpt-hdr2-add-tool-for-VNPT-EcoNet-HDR2-firmware-i.patch)
- **License**: `GPL-2.0-only`
- **Author / Committer / DCO**: `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`
- **Submission status**: **OPEN** — [openwrt/firmware-utils#104](https://github.com/openwrt/firmware-utils/pull/104) (`MERGEABLE`)

---

## PR Title
`mkvnpt-hdr2: add tool for VNPT/EcoNet HDR2 firmware images`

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
- `0x10..0x2f`: Software version string (zero-padded, max 31 bytes, default `"G040E5VN0T0203\n"`)
- `0x30..0x4f`: Hardware/build tag string (zero-padded, max 31 bytes, default `"000_010_000_000\n"`)
- `0x50..0xff`: Reserved (zero-filled)

### Commands
- `mkvnpt-hdr2 wrap <in.bin> <out.bin> [version] [tag]`
- `mkvnpt-hdr2 finalize <prefixed.bin> [version] [tag]`
- `mkvnpt-hdr2 verify <hdr2.bin>`

### Motivation
Replaces inline `python3 -c` image build recipes when packaging FIT+SquashFS
images for VNPT EN7523 devices in OpenWrt `target/linux/airoha/image/en7523.mk`.

### Style, Safety & Licensing Review
- `SPDX-License-Identifier: GPL-2.0-only` with explicit copyright line.
- Host-endian-independent `put_le32()` / `get_le32()` helpers (no `<endian.h>` dependency).
- Shared `build_hdr()` helper with explicit bounds checks (rejects version/tag > 31 bytes).
- Bounded `read_entire_file()` (`<= 30 MiB`), explicit `stderr` diagnostics, and checked `fclose()` on write paths.
- All lines `<= 80` columns; passes `git apply --check --whitespace=error` on `ee373272424c`.

### Testing Performed
- Compiled cleanly inside `openwrt/firmware-utils` (`ee373272424c`) via CMake with `-O2 -Wall -Wextra -Werror`.
- Verified `wrap`, `finalize`, `verify` (byte-identical output, IEEE inverted CRC32 cross-check).
- Negative unit tests passed: corrupted 1-bit payload CRC rejection, >31-byte version rejection, >31-byte tag rejection, and empty payload rejection.
- Verified against two real GW040-NS `sysupgrade.bin` images:
  - `v1.2.0-gw040ns`: `OK: HDR2 valid (hdr_len=256 img_len=15466500 crc=0x29a15172)` (previously booted on real GW040-NS hardware)
  - `openwrt@2d24f29baa2b` base-board candidate: `OK: HDR2 valid (hdr_len=256 img_len=8388612 crc=0x671f20e7)` (host-verified only; not yet flashed to hardware)

### Not Tested
- Stock U-Boot TFTP recovery path using `mkvnpt-hdr2`-generated headers on the `openwrt@2d24f29baa2b` candidate image has not yet been tested on physical hardware.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```

## Owner Submission Command (When Ready)
```bash
gh pr create \
  --repo openwrt/firmware-utils \
  --base master \
  --head gianguyen14:add-mkvnpt-hdr2 \
  --title "mkvnpt-hdr2: add tool for VNPT/EcoNet HDR2 firmware images" \
  --body-file /path/to/pr0-body.md
```
