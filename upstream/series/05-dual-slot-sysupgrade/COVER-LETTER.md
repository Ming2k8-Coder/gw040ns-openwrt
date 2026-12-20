# Series 05 — Safe Dual-Slot Installation & Sysupgrade (`vnpt,gw040-ns`)

## Proposed Upstream Commit Title
`airoha: en7523: add HDR2-verified dual-slot sysupgrade for VNPT iGate GW040-NS`

## Scope
1. **Clean Board-Scoped `platform.sh` (`platform-gw040ns.sh`)**:
   - Upgrades OpenWrt exclusively inside **Slot B (`tclinux_slave`, 30 MiB)** — never touches Slot A (`tclinux`), `bootloader`, `romfile`, `config`, `userdata`, `safedata`, or `reservearea`.
   - `platform_check_image()` validates every incoming image before flashing:
     - File size `265 B .. 30 MiB`.
     - 4-byte `HDR2` magic at `+0x00`, `hdr_len == 256`, `img_len <= file_size`.
     - Big-endian FIT magic `0xd00dfeed` at `+0x100`.
     - Bitwise-inverted IEEE CRC32 over `[0x100 .. img_len)` computed using only BusyBox `tail`/`head`/`gzip`/`hexdump` (zero extra target dependencies).
   - **Upstream cleanup vs v1.2.0 overlay**:
     - Removes `econet,vgp-42x6v1` board entry (belongs in its own board PR) and removes persistent debug file logging to `/root/sysupgrade-wipe.log`.
     - Uses standard `default_do_upgrade` (`PART_NAME="tclinux_slave"`) compatible with `mtdsplit_fit` (`openwrt,fit-offset = <0x100>`).
2. **Optional Non-Destructive Preinit Overlay Guard (`81_gw040ns_overlay_guard`)**:
   - On raw SPI-NAND JFFS2 (`rootfs_data`), falls back to `ramoverlay` if mount fails after sudden power loss instead of wiping user configuration.
   - Proposed as an optional second commit (or superseded once EN7523 migrates Slot B `rootfs_data` to UBIFS).
3. **Optional `gw040ns-bootflag` Utility**:
   - Operates strictly on the isolated single 128 KiB `bootflag` eraseblock (`0x06fc0000`) with full 128 KiB read-modify-write + byte-for-byte `cmp` verify + offset/size/erasesize/byte-0 sanity guards + hard refusal in read-only/RAM-boot mode.
   - Recommend packaging as an optional target package rather than unconditionally shipping in subtarget `base-files`.

## Included Files
- `platform-gw040ns.sh` — Upstream-cleaned `target/linux/airoha/en7523/base-files/lib/upgrade/platform.sh` (validated by `tests/test_shell_scripts.sh`).

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
