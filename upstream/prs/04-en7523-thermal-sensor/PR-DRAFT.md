# PR #4 (`openwrt/openwrt`) — `airoha: en7523: add read-only thermal sensor driver and DTSI node`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Patch file**: [`0009-airoha-en7523-add-read-only-thermal-sensor-driver-an.patch`](0009-airoha-en7523-add-read-only-thermal-sensor-driver-an.patch) (includes `scu_reg`, deduplicated `CONFIG_THERMAL*`)
- **DT Binding Schema**: [`upstream/bindings/thermal/airoha,en7523-thermal.yaml`](../../bindings/thermal/airoha,en7523-thermal.yaml)
- **Depends on**: PR #3 (`scu_reg` syscon in `en7523.dtsi`)
- **Author / DCO**: `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
Add a strictly read-only thermal diode backend (`"airoha,en7523-thermal"`)
to `drivers/thermal/airoha_thermal.c`, rebased onto OpenWrt's regmap/multi-zone
driver (Linux `6.18.68`):

- Reads BL2-populated factory eFuse calibration (`PTPSPARE0`/`PTPSPARE2`),
  `Chip-SCU 0x254` package type, and `NP-SCU 0x5c` `PDIDR`.
- Samples `Chip-SCU 0x2f0` (`DOUT_TADC[15:0]`) using a 6-sample trimmed mean (4 middle samples).
- Performs one-time TADC diode-mode initialization (`0xf0`) only if not already set by bootloader, restoring `PLLRG_PROTECT` afterwards.
- Never writes AVS DAC registers or hardware PTP trip/shutdown registers.
- Adds disabled `thermal-sensor@1efbd000` node to `en7523.dtsi`.

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Cleanly compiled `airoha_thermal.o` and DTB on `openwrt@2d24f29baa2b`.
- Equivalent driver previously validated on GW040-NS hardware under `openwrt@9b95be9` (Linux `6.18.54`).
- DT binding YAML schema passed PyYAML structural validation (full kernel `make dt_binding_check` pending).

### Not Tested
- Runtime thermal zone verification on `openwrt@2d24f29baa2b` (Linux `6.18.68`) has **not** yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
