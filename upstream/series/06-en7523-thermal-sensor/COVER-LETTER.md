# Series 06 — Airoha EN7523 Read-Only Thermal Sensor Support

## Proposed Upstream Commit Titles
1. `dt-bindings: thermal: airoha: document EN7523 thermal sensor`
2. `thermal/drivers/airoha: add read-only support for EN7523 SoC`

## Scope (Reusable SoC Driver)
Adds a strictly read-only thermal diode backend (`airoha,en7523-thermal`) to `drivers/thermal/airoha_thermal.c`:
- Reads BL2-populated factory eFuse calibration from `PTPSPARE0` (`0x1efbdf20`) and `PTPSPARE2` (`0x1efbdf28`) and package/silicon ID from `Chip-SCU 0x254` & `NP-SCU 0x5c` (`PDIDR`).
- Reads `Chip-SCU 0x2f0` (`DOUT_TADC[15:0]`) using a 6-sample trimmed mean (dropping min and max).
- Performs one-time TADC diode-mode initialization (`0xf0`) only if not already configured by bootloader, restoring `PLLRG_PROTECT` (`0x264`) afterwards.
- Never touches AVS DAC registers or hardware PTP trip/IRQ shutdown registers.
- Declares a `hot` trip at `95°C` (`hysteresis = 5°C`), intentionally omitting `critical` poweroff (matching stock hardware behavior where no fan or SoC throttling exists).

## Upstream Alignment Notes (OpenWrt `main` `2d24f29baa2b`)
- Upstream `openwrt/openwrt` already includes Linux v7.3/v7.4 `airoha_thermal.c` refactor (`260-02..06`, `262-01..03`, `402-09`) converting the driver to `regmap`, generalized `get_thermal_ADC()`, and per-sensor zones.
- `402-08-thermal-airoha-add-en7523-support.patch` was already written against this `regmap` + `airoha_thermal_soc_data` architecture (`num_sensors = 1`, `regmap_field`, `mutex_lock(&priv->lock)`), making it the **closest-to-ready** SoC driver patch for Linux mainline & OpenWrt `main`.
- **Required before upstream submission**:
  1. Add YAML schema entry for `"airoha,en7523-thermal"` + `"airoha,scu"` phandle to `Documentation/devicetree/bindings/thermal/airoha,en7581-thermal.yaml`.
  2. Replace synthetic header `From: OpenWrt GW040-NS <gw040ns@openwrt.org>` with submitter's authentic DCO `Signed-off-by:`.
  3. Move `thermal-sensor@1efbd000` node into `en7523.dtsi`.

## Canonical Patch
See `SERIES.txt` (`overlay/target/linux/airoha/patches-6.18/402-08-thermal-airoha-add-en7523-support.patch`).

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
