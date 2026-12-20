# OpenWrt Official Pull Request Draft — VNPT iGate GW040-NS

> [!IMPORTANT]
> **FOR OWNER REVIEW ONLY — DO NOT SUBMIT AUTOMATICALLY.**
> Authentic DCO is populated (`Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`). Split, independently reviewable PR packages (1 for `openwrt/firmware-utils` + 7 for `openwrt/openwrt`) are ready under [`upstream/prs/`](../../upstream/prs/README.md). Do **not** submit PR #7 until prerequisite PRs #0–#4 and #6 are merged or stacked in the same review sequence.

---

## PR Title
`airoha: en7523: add support for VNPT iGate GW040-NS`

## PR Description (OpenWrt Format)

### Hardware Specifications
- **SoC**: Airoha / EcoNet EN7523 (Dual-Core Cortex-A53 running 32-bit ARMv7)
- **RAM**: 512 MiB DDR3 (2 MiB reserved at `0x80000000` for ATF/PSCI)
- **Flash**: 128 MiB SPI-NAND (Winbond, On-Die ECC, 128 KiB eraseblock, 2048 B page)
- **Switch**: Integrated MediaTek MT7530 4× GbE DSA switch (`lan1`–`lan4`, MMIO)
- **Wi-Fi**: MediaTek MT7916 DBDC AX3000 (`14c3:7906` on `pcie1` + `14c3:790a` on `pcie0`, factory RF EEPROM at `reservearea + 0x4c000`)
- **Optical Frontend**: Airoha EN7571 BoB (I2C `0x70`, factory calibration at `reservearea + 0x140477`, TX-disable on GPIO 16 active-high) — *out-of-tree GPON/OMCI stack intentionally excluded from this base board PR*
- **LEDs**: Power (green, GPIO 27), WAN/Internet (green, GPIO 1), LOS (red, GPIO 6), PON (green, GPIO 10), all active-low + 2 MT7916-driven Wi-Fi LEDs
- **Buttons**: Reset (GPIO 0), WPS (GPIO 11), Wi-Fi (GPIO 26), all active-low
- **UART**: 115200 8N1 (3.3V TTL)
- **Bootloader**: Stock U-Boot (`G040E500000003`) loading `HDR2`-wrapped FIT (`fdt@1`, `kernel@1` at `0x80208000`, `filesystem@1`, `conf@1`) from Slot A (`tclinux`) or Slot B (`tclinux_slave`) based on 1-byte `bootflag` at `0x06fc0000`.

### Dual-Slot Flash Safety
- Keeps all 7 stock partitions strictly `read-only` (`bootloader`, `romfile`, `tclinux`, `config`, `userdata`, `safedata`, `reservearea`).
- Installs and upgrades OpenWrt exclusively inside Slot B (`tclinux_slave`, `0x01ec0000`, `30 MiB`) using `compatible = "denx,fit"` and `openwrt,fit-offset = <0x100>`.
- `platform_check_image()` verifies `HDR2` magic, `hdr_len == 256`, `img_len <= 30 MiB`, FIT magic `0xd00dfeed` at `+0x100`, and bitwise-inverted IEEE CRC32 before writing to flash.
- OpenWrt Failsafe is verified functional on **LAN 1**.

### Scope & Prerequisites
This PR covers **base board support only** (Ethernet DSA, MT7916 Wi-Fi with factory EEPROM, SPI-NAND dual-slot sysupgrade, LEDs, buttons, UART). It intentionally omits the out-of-tree GPON/OMCI/EN7571 subsystem (tracked separately in Series 08).

Depends on:
1. `firmware-utils`: `mkvnpt-hdr2` (Series 04)
2. `airoha: en7523`: `TEXT_OFFSET=0x208000` & `loadaddr=0x80208000` (Series 04)
3. `airoha: en7523`: `airoha_eth`, MT7530 MMIO DSA & `en7523.dtsi` SoC nodes (Series 03)
4. `airoha: en7523`: PCIe RC bogus BAR0 quirk (Series 02)

### Installation (from Stock VNPT SSH)
1. Back up all 12 stock MTD partitions (`/dev/mtd0`..`/dev/mtd11`).
2. Copy `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` to `/tmp/openwrt.bin`.
3. Write to Slot B (`tclinux_slave`) using decimal length/offset with stock `/userfs/bin/mtd` and verify byte-for-byte:
   ```sh
   SZ=$(wc -c < /tmp/openwrt.bin)
   /userfs/bin/mtd writeflash /tmp/openwrt.bin "$SZ" 0 tclinux_slave
   /userfs/bin/mtd readflash /tmp/verify.bin "$SZ" 0 tclinux_slave
   cmp /tmp/openwrt.bin /tmp/verify.bin
   ```
4. Flip `bootflag` (`0 -> 1`) at decimal offset `2097152` (`0x200000`) in `reservearea` and reboot.

### Testing
- **Physically verified on GW040-NS V1 under `openwrt@9b95be9` (Linux `6.18.54`, `v1.2.0-gw040ns`)**:
  - Dual-slot Slot B boot from stock U-Boot `G040E500000003`
  - `sysupgrade` validation & upgrade on `tclinux_slave`
  - MT7530 4× GbE DSA ports (`lan1..lan4`) & OpenWrt Failsafe on `lan1`
  - MT7916 DBDC Wi-Fi 6 (2.4 GHz + 5 GHz) reading factory EEPROM at `reservearea + 0x4c000` (via `mediatek,mtd-eeprom`)
  - All 4 GPIO LEDs, 2 MT7916 LEDs, and hardware buttons
- **Build-verified ONLY on `openwrt@2d24f29baa2b` (Linux `6.18.68`, not yet booted on hardware)**:
  - Clean image build, `mkvnpt-hdr2 verify`, FIT SHA-1, and 7/7 RO vendor partitions in embedded DTB.
  - Runtime boot and `nvmem-cells` MT7916 EEPROM loading on Linux `6.18.68` have **not** yet been tested on physical hardware.

### Commit Message Template
```text
airoha: en7523: add support for VNPT iGate GW040-NS

Add board support for the VNPT iGate GW040-NS (V1) GPON Wi-Fi 6 router
based on the Airoha/EcoNet EN7523 SoC.

Hardware:
- SoC: Airoha EN7523 (Dual-Core Cortex-A53 ARMv7)
- RAM: 512 MiB DDR3
- Flash: 128 MiB SPI-NAND (dual-slot A/B; Slot B tclinux_slave 30 MiB)
- Switch: MediaTek MT7530 4x GbE MMIO DSA (lan1..lan4)
- Wi-Fi: MediaTek MT7916 DBDC AX3000 (factory EEPROM @ reservearea+0x4c000)
- LEDs: Power, WAN-Online, LOS, PON (GPIO) + 2x MT7916 Wi-Fi LEDs
- Buttons: Reset, WPS, Wi-Fi

Flash layout preserves all 7 vendor partitions read-only (including Slot A
stock firmware and factory calibration in reservearea) and uses HDR2+FIT
images verified in platform_check_image().

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
