# PR #7 (`openwrt/openwrt`) — `airoha: en7523: add VNPT iGate GW040-NS board support`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Patch file**: [`0015-airoha-en7523-add-VNPT-iGate-GW040-NS-board-support.patch`](0015-airoha-en7523-add-VNPT-iGate-GW040-NS-board-support.patch) (depends on PR #0, `0001`–`0007`, `0009`, `0013`, `0014`)
- **DT Binding Schema**: [`upstream/bindings/arm/airoha,vnpt-gw040-ns.yaml`](../../bindings/arm/airoha,vnpt-gw040-ns.yaml)
- **Depends on**: PR #0 (`openwrt/firmware-utils` `mkvnpt-hdr2`), PR #1–#4, PR #6
- **Author / DCO**: `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
Add board-only Device Tree and image definition for the **VNPT iGate GW040-NS (V1)**
(Airoha EN7523, 512 MiB DDR3, 128 MiB SPI-NAND, MT7530 4x GbE DSA, MT7916 DBDC Wi-Fi 6),
and remove `FEATURES+=source-only` from `target/linux/airoha/en7523/target.mk`.

### Highlights
- Board-only DTS (`en7523-vnpt-gw040ns.dts`); enables SoC peripherals from `en7523.dtsi`.
- Keeps all 7 vendor SPI-NAND partitions strictly `read-only` (`bootloader`, `romfile`,
  `tclinux`, `config`, `userdata`, `safedata`, `reservearea`) and targets Slot B
  (`tclinux_slave`, 30 MiB, `compatible = "denx,fit"`, `openwrt,fit-offset = <0x100>`).
- Uses standard `nvmem-cells` (`eeprom_factory_4c000`) for MT7916 factory EEPROM (`+0x4c000`).
- Uses `mkvnpt-hdr2` (`firmware-utils`) to generate stock-compatible `HDR2`+FIT images.
- Excludes out-of-tree GPON/OMCI optical drivers and NPU/HW NAT research.

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Full clean image build succeeded on `openwrt@2d24f29baa2b`:
  - `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin`
  - Verified `mkvnpt-hdr2 verify`: `OK: HDR2 valid (hdr_len=256 img_len=8388612 crc=0x671f20e7)`
  - Verified FIT subimages (`fdt@1`, `kernel@1` @ `0x80208000`, `filesystem@1`, `conf@1`) and 7/7 RO vendor partitions in embedded DTB.
- Hardware layout (GPIO/LEDs/keys/MTD/MT7916 EEPROM offset) was previously verified on physical GW040-NS V1 hardware under `openwrt@9b95be9` (Linux `6.18.54`).

### Not Tested (MUST Be Verified Before Claiming Hardware Support)
- **Not yet flashed or booted on physical GW040-NS hardware** with `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- `nvmem-cells` loading of MT7916 factory EEPROM (`+0x4c000`) on `mt76` has **not** yet been runtime-verified on physical hardware (previous `6.18.54` builds used `mediatek,mtd-eeprom`).
- Replace the remaining inline `python3 -c` FIT recipe (`vnpt-gw040ns-fit`) with OpenWrt's native FIT tooling if required by maintainers during review.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
