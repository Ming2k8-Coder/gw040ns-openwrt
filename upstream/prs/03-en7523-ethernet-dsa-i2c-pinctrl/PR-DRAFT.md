# PR #3 (`openwrt/openwrt`) — `airoha: en7523: add Ethernet, MT7530 DSA, I2C, pinctrl and SoC DTSI nodes`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Split Patch Files** (independent commits by subsystem):
  - [`0003-airoha-en7523-exclude-TX_DISABLE-pad-from-PON-pin-gr.patch`](0003-airoha-en7523-exclude-TX_DISABLE-pad-from-PON-pin-gr.patch) (PR #3a: pinctrl — independent)
  - [`0004-airoha-en7523-add-reset-pulse-operation-to-clk-en752.patch`](0004-airoha-en7523-add-reset-pulse-operation-to-clk-en752.patch) (PR #3b: clk/reset — independent)
  - [`0005-airoha-en7523-add-i2c-mt7621-compatible-and-DTSI-nod.patch`](0005-airoha-en7523-add-i2c-mt7621-compatible-and-DTSI-nod.patch) (PR #3c: I2C — independent)
  - [`0006-airoha-en7523-add-Frame-Engine-and-QDMA-support-to-a.patch`](0006-airoha-en7523-add-Frame-Engine-and-QDMA-support-to-a.patch) (PR #3d: `airoha_eth` — independent)
  - [`0007-airoha-en7523-add-MT7530-MMIO-DSA-switch-support-and.patch`](0007-airoha-en7523-add-MT7530-MMIO-DSA-switch-support-and.patch) (PR #3e: MT7530 DSA — depends on `0006` for `&gdm1`)
  - [`0008-airoha-en7523-configure-MT7530-internal-GPHY-LED-reg.patch`](0008-airoha-en7523-configure-MT7530-internal-GPHY-LED-reg.patch) (PR #3f: GPHY LED config — optional follow-up to `0007`)
- **DT Binding Schemas**: [`upstream/bindings/net/airoha,en7523-eth.yaml`](../../bindings/net/airoha,en7523-eth.yaml), [`upstream/bindings/net/dsa/airoha,en7523-switch.yaml`](../../bindings/net/dsa/airoha,en7523-switch.yaml)
- **Depends on**: None (rebased directly onto upstream `airoha_gdm_dev` on `2d24f29baa2b`)
- **Origin / Attribution**:
  - `Benjamin Larsson <banan@ludd.ltu.se>` & `Matheus Sampaio Queiroga <srherobrine20@gmail.com>` (`Sirherobrine23/airoha_kernel`)
  - `Long Ngo Tien <realldz@users.noreply.github.com>` (`realldz/econet-42x6-openwrt`)
- **DCO**: `Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
Enable reusable Airoha EN7523 SoC networking and peripheral support
rebased cleanly onto upstream OpenWrt `airoha_gdm_dev` (Linux `6.18.68`),
with the `airoha_gdm_dev` compile fixes squashed directly into this commit:

- `airoha_eth`: EN7523 Frame Engine, QDMA0/QDMA1, GDMP, and PPE register support
  plus allocating GDM ports before QDMA HW init (prevents `-EPROBE_DEFER` livelock).
- `net: dsa: mt7530`: EN7523 integrated MMIO 4x GbE switch and LED mode support.
- `i2c: mt7621`: add `"airoha,en7523-i2c"` compatible (reuses `i2c_an7581_data`).
- `pinctrl-airoha`: exclude pin 28 (`gpio16`, optical TX-disable) from `pon` group.
- `clk-en7523`: add reset pulse operation (note: `610-42x6` is intentionally omitted
  because upstream `256-02-v7.5`/`259-04-v7.5` already fixed the uninitialized `val`).
- `en7523.dtsi`: add SoC peripheral nodes (`eth`, `switch`, `i2c0`, `en7523_pinctrl`,
  `scu_reg`) with `status = "disabled"` by default so boards opt in explicitly.

### Attribution & DCO Note
Based on upstream community work by Benjamin Larsson (`banan@ludd.ltu.se`),
Matheus Sampaio Queiroga (`srherobrine20@gmail.com`), and Long Ngo Tien
(`realldz@users.noreply.github.com`). Upstream author confirmation (`Acked-by:`
or `Signed-off-by:`) is requested for the rebased `airoha_eth` patches before merge.

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Cleanly compiled `airoha_eth.o`, `mt7530-mmio.o`, `i2c-mt7621.o`, and DTBs with zero errors/warnings treated as errors on `openwrt@2d24f29baa2b`.
- Draft DT binding YAML schemas passed structural PyYAML validation (full kernel `make dt_binding_check` not yet run).

### Not Tested
- Physical hardware boot and runtime Ethernet/DSA/I2C verification on the rebased `openwrt@2d24f29baa2b` (`airoha_gdm_dev`, Linux `6.18.68`) image have **not** yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
