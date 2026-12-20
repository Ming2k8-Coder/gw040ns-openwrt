# Series 01 — VNPT iGate GW040-NS Board Support

## Proposed Upstream Commit Title
`airoha: en7523: add VNPT iGate GW040-NS support`

## Scope (Board-Specific Only)
This series introduces **only** board-specific support for the VNPT iGate GW040-NS V1 (without GPON/OMCI out-of-tree drivers, without vendor-specific hostname/timezone overrides, and without inline Python recipes):

1. `target/linux/airoha/dts/en7523-vnpt-gw040ns.dts`:
   - Compatible: `"vnpt,gw040-ns", "airoha,en7523"`.
   - 512 MiB DDR3 (`memory@80000000`) + `/memreserve/ 0x80000000 0x200000` (ATF/PSCI) + `linux,usable-memory-range = <0x80200000 0x1fe00000>`.
   - 4 GPIO LEDs (`green:power` GPIO 27, `green:wan-online` GPIO 1, `red:los` GPIO 6, `green:pon` GPIO 10, all `GPIO_ACTIVE_LOW`).
   - 3 GPIO keys (`reset` GPIO 0, `wps` GPIO 11, `wifi` GPIO 26, `GPIO_ACTIVE_LOW`, `gpio-keys-polled`).
   - 128 MiB SPI-NAND dual-slot fixed partition table keeping 7 stock partitions strictly `read-only` (`bootloader`, `romfile`, `tclinux`, `config`, `userdata`, `safedata`, `reservearea`) and exposing Slot B `tclinux_slave` (`0x01ec0000`, `30 MiB`, `compatible = "denx,fit"`, `openwrt,fit-offset = <0x100>`).
   - **Upstream cleanup vs v1.2.0 overlay**:
     - Moves SoC-level blocks (`ethernet@1fb50000`, `switch@1fb58000`, `i2c0@1fbf8000`, `thermal-sensor@1efbd000`, `system-controller@1fbf0200`, `scu_reg`) into `en7523.dtsi` (Series 03 & 06) and enables them in the board DTS via `&node { status = "okay"; };`.
     - Fixes cosmetic hex padding (`0x0040000` -> `0x00040000` on `romfile`).
     - Drops `earlycon` from production `chosen/bootargs`.
     - Drops board-specific hostname (`GW040-NS`) and timezone (`Asia/Ho Chi Minh`) from `uci-defaults` to follow OpenWrt upstream conventions.
2. `target/linux/airoha/en7523/base-files/etc/board.d/02_network`:
   - Configures `br-lan` over DSA user ports `lan1 lan2 lan3 lan4` (excluding `eth0` conduit).
3. `target/linux/airoha/image/en7523.mk`:
   - Adds `Device/vnpt_gw040-ns` using Series 04 `mkvnpt-hdr2` + `fit` image recipe.

## Prerequisites
- Series 03 (`airoha_eth` + MT7530 MMIO DSA on EN7523)
- Series 04 (`mkvnpt-hdr2` + `loadaddr=0x80208000` + `TEXT_OFFSET=0x208000`)

## Files Referenced (Current Validated Tree)
- `overlay/target/linux/airoha/dts/en7523-vnpt-gw040ns.dts`
- `overlay/target/linux/airoha/dts/en7523.dtsi`
- `overlay/target/linux/airoha/en7523/base-files/etc/board.d/02_network`
- `overlay/target/linux/airoha/image/en7523.mk`

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
