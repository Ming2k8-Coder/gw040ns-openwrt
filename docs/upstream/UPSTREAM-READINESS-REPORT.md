# OpenWrt Upstream Readiness Report — VNPT iGate GW040-NS (`v1.2.0-gw040ns`)

- **Audit Date**: 2026-12-20
- **Repository Baseline**: `gianguyen14/gw040ns-openwrt`, tag `v1.2.0-gw040ns` (commit `a97b29a`)
- **OpenWrt Validated Build Base**: `openwrt/openwrt` commit `9b95be917b2804cf877ca05c078175b37a3a95bf` (Linux `6.18.54`)
- **Latest Upstream Audited**: `openwrt/openwrt` `main` commit `2d24f29baa2b` (2026-12-20, Linux `6.18` target `airoha/en7523`)
- **Branch**: `feat/upstream-preparation` (isolated from `v1.2.0-gw040ns` release and independent from `v1.3.0` EN7523 NPU/HW NAT research)

---

## 1. Executive Summary

The `v1.2.0-gw040ns` firmware is **physically verified on real GW040-NS hardware** (`PASS=9, WARN=0, FAIL=0`), but **cannot be submitted as-is as a single pull request** to `openwrt/openwrt`. Our Phase 1 audit identified:

1. **Already-accepted upstream churn**: Since `9b95be9`, upstream OpenWrt `main` (`2d24f29baa2b`) merged EN7523 pinctrl (`202-27`), `clk-en7523` resets (`253-01..02`, `256-02`, `259-04..08`), `airoha_eth` `airoha_gdm_dev` refactor (`161-*`, `165-*`, `182`), `airoha_thermal` regmap/multi-zone (`260-*`, `262-*`, `402-09`), and `i2c-mt7621` reset updates (`267-*`).
2. **Board vs SoC separation**: `en7523-vnpt-gw040ns.dts` currently embeds SoC peripheral nodes (`ethernet@1fb50000`, `switch@1fb58000`, `i2c0@1fbf8000`, `thermal-sensor@1efbd000`, `system-controller@1fbf0200`) that belong in `en7523.dtsi`.
3. **Out-of-tree GPON/OMCI scope**: `drivers/net/optical`, `net/xpon`, `phy-airoha-xpon`, and `airoha_xpon` are large out-of-tree subsystems that must be kept strictly separate (Series 08) from base board support (Series 01–06).
4. **DCO / Licensing / Attribution gaps**: Several downstream patches carry synthetic placeholder emails (`noreply@localhost`, `gw040ns@openwrt.org`, `gw040ns@local`), top-level `LICENSE` is MIT while kernel/OpenWrt files are GPL-2.0, and 10 inherited `luci-app-omci` JS files lack SPDX headers.
5. **Packaging & image-tooling gaps**: `image/en7523.mk` uses inline `python3 -c` instead of a `firmware-utils` C tool (resolved in Series 04 with `mkvnpt-hdr2.c`); `platform.sh` wrote to `/root/sysupgrade-wipe.log` (resolved in Series 05 `platform-gw040ns.sh`); `99_gw040ns_defaults` hardcodes hostname/timezone; and 5 base EN7523 patches were previously missing from `overlay/` (fixed on this branch).

---

## 2. Comparison Against Upstream `openwrt/openwrt` (`2d24f29baa2b`)

### 2.1. Patches Already Accepted Upstream (Drop or Rebase)

| Downstream Patch (in `v1.2.0`) | Upstream OpenWrt `main` Equivalent | Action Required |
|---|---|---|
| `950-14` (RX ring growth portion) | `182-v7.4-net-airoha-grow-the-small-RX-rings.patch` | **Drop RX ring hunk** when rebasing onto `main`; keep OMCI `ONU2-G` padding in Series 08 |
| `610-42x6-clk-en7523-fix-uninitialized-val-in-reset-update.patch` | `256-02-v7.5-clk-en7523-add-support-for-dedicated-PCIe-PERSTOUT-r.patch` | **Verify & drop** if `256-02` already initializes `val` cleanly on `main` |
| Base EN7523 pinctrl & SNAND | `029-14/15` (SNAND), `202-27-v7.3` (EN7523 pinctrl), `253-01/02` (EN7523 reset), `886` (UART) | **Already upstream**; only `202-29` (exclude pin 28 TX-disable) and `202-30` (reset pulse) remain |
| `402-08-thermal-airoha-add-en7523-support.patch` | `260-02..06`, `262-01..03`, `402-09` (regmap thermal) | **Already compatible architecture**; add YAML DT binding + real DCO sign-off |
| `930-52` (`i2c-mt7621` EN7523) | `264`, `266`, `267-01..03-v7.5-i2c-mt7621-*` | **Rebase** onto `267-03` |
| `930-42`, `930-45`, `950-33..39` (`airoha_eth`) | `161-01..06`, `165-01..05` (`airoha_gdm_dev` refactor) | **Rebase** onto `airoha_gdm_dev` |

### 2.2. Upstream Gaps Still Missing in `openwrt/openwrt` `main`

- `target/linux/airoha/en7523/target.mk` still declares `FEATURES+=source-only` (only `airoha_en7523-evb` exists).
- `target/linux/airoha/image/Makefile` still sets `loadaddr-$(CONFIG_TARGET_airoha_en7523) := 0x80200000` (missing `0x80208000` + `100-ARM-airoha-set-TEXT_OFFSET-2MiB.patch`).
- No EN7523 PCIe bogus BAR0 quirk (`110-PCI-quirk-airoha-EN7523-root-complex.patch`).
- No EN7523 `airoha_eth` / MT7530 MMIO DSA / PCS drivers (`930-42..51`).
- No `airoha,en7523-thermal` backend (`402-08`).
- No VNPT `HDR2` firmware utility (`mkvnpt-hdr2`) or `vnpt_gw040-ns` board support.

---

## 3. Component Audit (DTS, Bindings, Image, Wi-Fi, MTD, Sysupgrade)

| Area | Current State (`v1.2.0`) | Upstream Requirement & Resolution |
|---|---|---|
| **DTS Structure** | SoC nodes (`eth`, `switch`, `i2c0`, `thermal`, `pinctrl`, `scu_reg`) inside board DTS | Move SoC blocks to `en7523.dtsi` (`status = "disabled"`); keep board DTS minimal (Series 01 & 03) |
| **DTS Cleanliness** | `0x0040000` (7 hex digits), `earlycon` in bootargs, comments citing `mtd0.bin`/`mtd11.bin` | Fix to `0x00040000`, remove `earlycon` in production DTS, keep hardware-only comments |
| **DT Bindings** | Custom properties `airoha,scu`, `airoha,xpon-managed`, `airoha,en7523-thermal`, `airoha,en7523-switch` | Submit YAML schemas with Series 03, 06, and 08 |
| **Wi-Fi Calibration & MAC** | `mediatek,mtd-eeprom = <&reservearea 0x4c000>`; `ethaddr` parsed in `02_network` & `99_gw040ns_defaults` | Migrate to `nvmem-cells` (`eeprom@4c000`) in Series 02; derive LAN/WLAN MACs via standard `02_network` / hotplug without overriding hostname/timezone |
| **Image Generation** | Inline `python3 -c` in `image/en7523.mk` | Replaced with zero-dependency C tool [`mkvnpt-hdr2.c`](../../upstream/series/04-hdr2-fit-firmware-image/mkvnpt-hdr2.c) (Series 04, compiled `-Wall -Wextra -Werror` & verified byte-identical) |
| **MTD Partitions** | 7 stock partitions RO, Slot B `tclinux_slave` (`denx,fit`, `openwrt,fit-offset = <0x100>`), isolated 128 KiB `bootflag` | **Preserve intact**; verified by `tests/test_dts_compile.sh` and `verify-hdr2-fit.py` |
| **Sysupgrade (`platform.sh`)** | Mixed `econet,vgp-42x6v1` + `vnpt,gw040-ns`; wrote `/root/sysupgrade-wipe.log` | Cleaned board-scoped [`platform-gw040ns.sh`](../../upstream/series/05-dual-slot-sysupgrade/platform-gw040ns.sh) in Series 05 (HDR2+FIT+inverted-CRC32 check, zero `/root/` writes) |
| **Self-Contained Overlay** | 5 base EN7523 patches (`100`, `110`, `202-29`, `202-30`, `610-42x6`) were only in local `openwrt/` tree | **Fixed on `feat/upstream-preparation`**: synced into `overlay/target/linux/airoha/patches-6.18/` and added `chmod +x` for all scripts in `apply-overlay.sh` |

---

## 4. Licensing, Provenance & SPDX Audit

1. **Top-level `LICENSE` vs Kernel/OpenWrt Files**:
   - Top-level `LICENSE` is `MIT` (original repo scripts/docs only).
   - All kernel C/H files, kernel patches, `platform.sh`, `02_network`, `image/*.mk`, and `gw040ns-*` scripts are `GPL-2.0-only` or `GPL-2.0-or-later`; DTS files are `(GPL-2.0-only OR BSD-2-Clause)`.
   - Inherited files retain their original authors and GPL-2.0 licenses — never relicensed under MIT.
2. **SPDX Audit Results (`overlay/` — 92 source/script files scanned)**:
   - Added missing `SPDX-License-Identifier: GPL-2.0-only` to our 3 files: `02_network`, `image/Makefile`, `image/en7523.mk`.
   - Remaining 10 files without SPDX headers are all inherited JS files under `overlay/package/utils/airoha/luci-app-omci/htdocs/luci-static/resources/` (Series 08 — coordinate SPDX addition with upstream `realldz/econet-42x6-openwrt` / `omci-agent` authors).
3. **Patch Provenance & DCO Audit (70 patches total in `overlay/target/linux/airoha/patches-6.18/`)**:
   - **16 patches** (Series 03): Originated from Benjamin Larsson, Matheus Sampaio Queiroga (`Sirherobrine23/airoha_kernel`), and `realldz/econet-42x6-openwrt`. Placeholder `<noreply@localhost>` emails must be replaced with real commit metadata from upstream git history before Linux/OpenWrt submission.
   - **2 patches** (Series 02 & 04): `100-ARM-airoha-set-TEXT_OFFSET-2MiB.patch` and `110-PCI-quirk-airoha-EN7523-root-complex.patch` from `realldz/econet-42x6-openwrt`.
   - **1 patch** (Series 06): `402-08-thermal-airoha-add-en7523-support.patch` (`gw040ns-openwrt`, needs real submitter DCO + YAML binding).
   - **5 patches** (Series 07): `950-33..36`, `950-39` (`gw040ns-openwrt`, needs real submitter DCO + rebase onto `airoha_gdm_dev`).
   - **46 patches** (Series 08): Out-of-tree GPON/OMCI/EN7571 stack + R2/R5/R10 safety (joint provenance: `realldz/econet-42x6-openwrt`, `idiazraz/alphawrt-gn630e`, `gw040ns-openwrt`).

---

## 5. Phase 2 Resolution Status & Remaining Human-Action Blockers

### Technical Blockers Resolved in Phase 2 (`feat/upstream-preparation`)
- **Authentic original authorship recovered** from `Sirherobrine23/airoha_kernel` (`Benjamin Larsson <banan@ludd.ltu.se>`, `Matheus Sampaio Queiroga <srherobrine20@gmail.com>`) and `realldz/econet-42x6-openwrt` (`Long Ngo Tien <realldz@users.noreply.github.com>`) — documented in [`upstream/PROVENANCE.md`](../../upstream/PROVENANCE.md).
- **Redundant patches dropped**: `610-42x6` (fixed upstream in `256-02-v7.5`/`259-04-v7.5`) and `950-14` RX ring hunk (merged upstream in `182-v7.4`).
- **EN7523 Ethernet, QDMA, I2C, and Thermal rebased onto `openwrt@2d24f29baa2b` (Linux `6.18.68`, `airoha_gdm_dev`)** with `--fuzz=0` verification.
- **SoC/board DTS cleanly separated**: SoC peripherals moved to `en7523.dtsi` (`status = "disabled"`); board-only `en7523-vnpt-gw040ns.dts` enables only board peripherals and uses `nvmem-cells` for MT7916 EEPROM (`+0x4c000`).
- **4 Devicetree binding YAML schemas** authored under `upstream/bindings/` and validated by `tests/test_dt_bindings.py`.
- **`mkvnpt-hdr2.c` integrated into `openwrt/firmware-utils` (`CMakeLists.txt`)**, built via CMake, verified against real `v1.2.0` and new `2d24f29baa2b` images, and exported as `0001-firmware-utils-add-mkvnpt-hdr2.patch`.
- **EN7523 `FEATURES+=source-only` resolved** in Commit 7 (`0007-airoha-en7523-add-VNPT-iGate-GW040-NS-board-support.patch`).
- **Real 7-commit Git series exported & cleanly built** against `openwrt@2d24f29baa2b` (`openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin`, `8,388,885 B`, SHA-256 `230d24f9d932e5b3f1d6b01c16538b3af20e3bc41f580bc8388636a28df89e46`, `HDR2 CRC=0x671f20e7`, `FIT SHA-1 OK`, SquashFS `0x3a0000`, `7/7` vendor partitions RO).

### Remaining Human-Action Blockers Before Opening Official Upstream PRs

| Priority | Blocker | Affected Series | Required Action |
|---|---|---|---|
| **Done** | Real-name DCO `Signed-off-by:` populated | `0001`..`0007` + `firmware-utils` | Set to `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`; inherited patches retain original upstream author attribution (confirm upstream author Ack/SOB before mailing/PR) |
| **P1** | Physical hardware boot test of the new `openwrt@2d24f29baa2b` (Linux `6.18.68`) base-board candidate (including `nvmem-cells` MT7916 EEPROM load) | `0001`..`0007` | Flash/RAM-boot candidate on GW040-NS and verify `eth0`/`lan1..lan4`, `mt7915e` EEPROM, and `thermal_zone0` before adding `Tested-by:` |
| **P1** | Submit `0001-firmware-utils-add-mkvnpt-hdr2.patch` PR to `openwrt/firmware-utils` | Series 04 | Owner submits PR and updates `tools/firmware-utils/Makefile` bump in OpenWrt PR |
| **Done** | Split unrelated drivers into 15 atomic commits | `upstream/openwrt-2d24f29-commits/` & `upstream/prs/` | Clean 15-commit series (`0001`..`0015`) with deduplicated `config-6.18`, English patch headers, and verified `git apply --check` on `openwrt@2d24f29baa2b` |
| **P2** | Run `make dt_binding_check` with full Linux `dt-schema` suite | Series 01, 03, 06 | Verify YAML bindings against upstream kernel meta-schemas |
| **P2** | Separate GPON/OMCI/EN7571 subsystem RFCs & Slot B UBIFS evaluation | Series 05, 08 | Keep out of base board PR; pursue via dedicated Linux/OpenWrt xPON RFC |
