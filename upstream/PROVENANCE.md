# Authentic Authorship, Provenance & Licensing Audit

Every inherited patch and source file in `gw040ns-openwrt` is traced below to its verified upstream or community origin. **No `Signed-off-by:` or `Tested-by:` tags have been fabricated.**

---

## 1. Recovered Upstream & Community Maintainer Identities

Verified directly from public Git commit histories on 2026-12-20:

| Contributor / Project | Verified Git Identity | Upstream Repository | Contributions Inherited / Referenced |
|---|---|---|---|
| **Benjamin Larsson** | `Benjamin Larsson <banan@ludd.ltu.se>` | `Sirherobrine23/airoha_kernel` (`airoha_all`) | EN7523 `airoha_eth` GDM allocation, EN7523 SoC support, PON/USB/PCIe PCS SerDes, RX exact-len DMA sync (`2071918b43`), RX ring coalescing |
| **Matheus Sampaio Queiroga** | `Matheus Sampaio Queiroga <srherobrine20@gmail.com>` | `Sirherobrine23/airoha_kernel` (`airoha_all`) | EN7523 `airoha_eth` / PCS bring-up, GDM2 split, xPON/BoB subsystem architecture |
| **Long Ngo Tien** | `Long Ngo Tien <realldz@users.noreply.github.com>` | `realldz/econet-42x6-openwrt` (`main`) | EN7523 Linux 6.18 OpenWrt target base, `100-ARM-TEXT_OFFSET`, `110-PCI-quirk`, `202-29` pinctrl TX-disable exclusion, `202-30` reset pulse, `02_network` DSA conduit fix, `platform.sh` base, `omci-agent` & `luci-app-omci` packaging |
| **Christian Marangi** | `Christian Marangi <ansuelsmth@gmail.com>` | `openwrt/openwrt` (`main`) | Upstream Airoha target maintenance, `airoha_thermal` regmap & `i2c-mt7621` backports |
| **John Crispin** | `John Crispin <john@phrozen.org>` | `openwrt/openwrt` (`main`) | Upstream Airoha subtarget architecture (`an7581`/`an7583`/`an7589`/`en7523`) |
| **idiazraz** | `idiazraz` (`idiazraz/alphawrt-gn630e`) | `idiazraz/alphawrt-gn630e` (`main`) | Fail-closed O7 optical safety design, O3–O5 timing & EN7571 latch-off avoidance ideas, OMCC encryption & `ONU2-G` padding ideas (`950-12`..`950-14`) |
| **ResearcherPT** | `ResearcherPT` (`ResearcherPT/openwrt-gw040ns`) | `ResearcherPT/openwrt-gw040ns` (`universal-build`) | Early GW040-NS hardware & `reservearea` layout research |
| **Ming2k8-Coder** | `Ming2k8-Coder` (`Ming2k8-Coder/GW040-NS_openwrt`) | `Ming2k8-Coder/GW040-NS_openwrt` (`master`) | GW040-NS `/proc/mtd`, PCIe BDF, `led.conf` and hardware documentation |
| **Cris7015** | `Cris7015` (`Cris7015/xr500v-openwrt`) | `Cris7015/xr500v-openwrt` | EcoNet GPON S1 sleep window register reference (`950-32`) |

---

## 2. Licensing Boundaries (Strict Preservation)

| Path / Artifact | License | SPDX Identifier | Notes |
|---|---|---|---|
| Kernel C/H drivers & patches (`overlay/target/linux/airoha/**`, `upstream/series/**`) | GNU GPL v2 only | `GPL-2.0-only` | Must **never** be relicensed under top-level MIT `LICENSE` |
| Device Trees & DT Binding YAML schemas (`*.dts`, `*.dtsi`, `upstream/bindings/**/*.yaml`) | Dual GPL-2.0 / BSD-2-Clause | `(GPL-2.0-only OR BSD-2-Clause)` | Standard Linux Device Tree dual license |
| OpenWrt `firmware-utils` (`mkvnpt-hdr2.c`), `platform.sh`, `02_network`, `image/*.mk`, `tests/*` | GNU GPL v2 only | `GPL-2.0-only` | Matches `openwrt/openwrt` and `openwrt/firmware-utils` |
| GW040-NS OpenWrt userspace helpers (`gw040ns-gpon`, `gw040ns-gpon-guard`, `81_gw040ns_overlay_guard`, `99_gw040ns_defaults`) | GNU GPL v2 or later | `GPL-2.0-or-later` | Preserves OpenWrt base-files compatibility |
| Inherited `luci-app-omci` JS resources (10 files, Series 08) | Inherited `GPL-2.0-only` (package `Makefile`) | Missing inline SPDX headers | Coordinate inline SPDX addition with `realldz/econet-42x6-openwrt` upstream before any Series 08 RFC |
| Original repository documentation & standalone helper scripts | MIT (`LICENSE`) | `MIT` (or `GPL-2.0-only` where explicitly tagged) | Top-level `LICENSE` applies only to original project files not carrying a GPL/dual SPDX header |

---

## 3. Redundant Downstream Patches Dropped for Upstream `2d24f29baa2b`

| Old Patch (`9b95be9` base) | Status on Upstream `openwrt@2d24f29baa2b` (Linux `6.18.68`) | Action |
|---|---|---|
| `610-42x6-clk-en7523-fix-uninitialized-val-in-reset-update.patch` | **Fixed upstream** in `256-02-v7.5-clk-en7523-add-support-for-dedicated-PCIe-PERSTOUT-r.patch` (`val = readl(addr);` + `guard(spinlock_irqsave)` in `259-04-v7.5`) | **Dropped** |
| `950-14` (QDMA RX ring growth hunk) | **Merged upstream** in `182-v7.4-net-airoha-grow-the-small-RX-rings.patch` | **Dropped** from upstream QDMA series |
| `950-39` (QDMA RX exact-len DMA sync) | **Present in `Sirherobrine23/airoha_kernel`** (`2071918b43`, Benjamin Larsson `<banan@ludd.ltu.se>`) | **Attributed to Benjamin Larsson**; rebased cleanly for `airoha_gdm_dev` |
| `202-27` (EN7523 pinctrl base) | **Merged upstream** (`202-27-v7.3-pinctrl-airoha-add-support-of-en7523-SoC.patch`); still lists pin 28 in `pon_pins` | **Kept only `202-29`** (exclude pin 28 TX-disable from `pon_pins`) |
