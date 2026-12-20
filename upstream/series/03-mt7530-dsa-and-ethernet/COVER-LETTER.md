# Series 03 — EN7523 Ethernet (`airoha_eth`), MT7530 MMIO DSA & PCS

## Proposed Upstream Commit Titles
1. `clk: en7523: add reset pulse operation` (reusable EN7523 reset controller)
2. `pinctrl: airoha: exclude TX_DISABLE pad (pin 28) from EN7523 pon group` (reusable EN7523 pinctrl)
3. `net: dsa: mt7530: add Airoha EN7523 MMIO switch support`
4. `net: airoha: add EN7523 SoC support to airoha_eth`
5. `net: pcs: airoha: add EN7523 PCS driver`
6. `i2c: mt7621: add Airoha EN7523 SIF controller support`
7. `ARM: dts: airoha: en7523: add ethernet, switch, i2c, and pinctrl SoC nodes`

## Scope (Reusable SoC Support)
This series covers the **SoC-wide EN7523 networking and peripheral enablers** shared by all EN7523 boards (GW040-NS, Econet vGP-42X6V1, Skyworth GN630E/V, etc.).

### Original Authorship & Attribution
These patches originate from upstream/community Airoha EN7523 work — **original attribution MUST be preserved**:
- **Benjamin Larsson** & **Matheus Sampaio Queiroga** (`Sirherobrine23/airoha_kernel` — `930-42`..`930-52`).
- **`realldz/econet-42x6-openwrt`** (`202-29`, `202-30`, `610-42x6`, `940-03`, `940-06`).

## Canonical Patch List (Validated on OpenWrt `9b95be9`, Linux `6.18.54`)
See `SERIES.txt` in this directory for the exact ordered patch list.

## Rebase Notes Against Upstream OpenWrt `main` (`2d24f29baa2b`)
1. **Already upstreamed in OpenWrt `main`**:
   - `202-27-v7.3-pinctrl-airoha-add-support-of-en7523-SoC.patch` (EN7523 pinctrl base is now upstream; `202-29` applies on top).
   - `256-02-v7.5-clk-en7523-add-support-for-dedicated-PCIe-PERSTOUT-r.patch` (replaces the old `609-02` patch where `610-42x6` fixed uninitialized `val` — verify if `610-42x6` is now obsolete on `main`).
   - `182-v7.4-net-airoha-grow-the-small-RX-rings.patch` (RX ring growth already landed upstream).
   - `267-01..03-v7.5-i2c-mt7621-*` (i2c-mt7621 updated with reset line + AN7589; `930-52` needs rebase onto `267-03`).
2. **Major rebase required**:
   - Upstream `openwrt/openwrt` merged `161-01..06` and `165-01..05` (`airoha_gdm_dev` refactor + multiple netdevs per GDM). `930-42` and `930-45` must be rebased onto the new `airoha_gdm_dev` structure rather than submitted against `9b95be9`.
3. **DCO blocker**:
   - `930-42`..`930-51` carry placeholder `<noreply@localhost>` emails from downstream cherry-picks; authentic author emails/DCO sign-offs must be obtained from upstream commit history before submitting to Linux netdev / OpenWrt.

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
