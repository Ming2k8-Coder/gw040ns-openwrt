# Series 08 — Native GPON / OMCI & EN7571 Optical Frontend Stack (Separate Long-Term Track)

> [!WARNING]
> **Experimental / Out-of-Tree Subsystem Notice**:
> This series introduces major out-of-tree kernel subsystems (`drivers/net/optical`, `net/xpon`, `drivers/phy/airoha/phy-airoha-xpon.c`, `drivers/net/ethernet/airoha/airoha_xpon.c`) plus userspace `omci-agent` and `luci-app-omci`. It **MUST NOT** be bundled with base board support (Series 01–06) and is NOT claimed to be universally OLT-interoperable or Linux-mainline-ready without dedicated subsystem review.

## Scope
1. **Optical Frontend Subsystem & EN7571 LDD/LA Driver** (`drivers/net/optical/`):
   - Core optical frontend abstraction + hwmon DDMI telemetry (`optical_frontend.ko`).
   - Airoha EN7571 BoB I2C (`0x70`) driver (`airoha_lddla.ko`) reading 512-byte factory calibration from `reservearea + 0x140477`.
   - R10 laser/optical safety hardening (`950-15`, `950-16`, `950-18`, `950-19`): fail-closed TX dark until calibrated & valid serial, I2C error checking, rogue-ONU lockout, clean shutdown TX-disable.
2. **EN7523 xPON Digital PHY** (`drivers/phy/airoha/phy-airoha-xpon.c`):
   - PMA/SCU K-band init (`950-09`, `950-21`), hardware BIP/BER counter (`950-28`), and runtime-gated `0x0408` extended preamble parameter (`en7523_allow_ext_preamble=false` default, `0600` permissions, `950-22`, `950-25`).
3. **xPON MAC / GTC / PLOAM / Kernel OMCI** (`net/xpon/`, `airoha_xpon.c`, `airoha_ploam.c`, `airoha_gpon_omci.c`):
   - O1–O7 FSM, O3→O5 timing, encrypted OMCC, PLOAM TX lock, S1 sleep window (`950-32`), Class 171/84 VLAN translation (`950-29`, `950-30`), hardware flowtable deadlock protection (`950-31`), RCU O(1) service lookup (`950-37`), and per-CPU lockless dataplane counters (`950-38`).
4. **Userspace OMCI & Safe Activation**:
   - `package/utils/airoha/omci-agent` (`omcictl`, `ubus` service, UAPI v14).
   - `package/utils/airoha/luci-app-omci`.
   - `gw040ns-gpon` (`START=99`) + `gw040ns-gpon-guard` (15-second crash-sentinel, LED state monitor, dynamic SMP IRQ affinity).

## Original Authorship & Attribution
- Core `optical_frontend`, `airoha_lddla`, `phy-airoha-xpon`, `xpon`/`omci`, `omci-agent`, and `luci-app-omci`: inherited from **`realldz/econet-42x6-openwrt`** and upstream community Airoha xPON contributors (`GPL-2.0-only`).
- R2/R5 optical fail-closed & OLT interoperability ideas: ported with credit from **`idiazraz/alphawrt-gn630e`** / **`idiazraz/gn630v-alphawrt`**.
- S1 sleep window reference: cross-referenced with **`Cris7015/xr500v-openwrt`** and verified against EN7523 hardware.
- R10 optical safety, `0x0408` runtime gating, Class 171 cross-GEM isolation, `950-31` flowtable guard, `950-37` RCU classifier, `950-38` per-CPU counters: `gw040ns-openwrt` project.

## Upstream Path & Blockers
1. Linux `netdev` / `phy` / `hwmon` subsystem RFCs required for `drivers/net/optical` and `net/xpon` UAPI stability (UAPI v14 is currently evolving).
2. Add missing SPDX headers to inherited `luci-app-omci` JS files in coordination with upstream `omci-agent` maintainers.
3. Clean up bring-up diagnostic patches (`950-02..950-08`, `950-10`, `950-20`, `950-23`, `950-24`, `950-27`) by squashing/dropping temporary debug breadcrumbs before any upstream RFC.
4. Interoperability is physically verified on **VNPT Nokia ISAM (`ALCL`) OLT** with `generic` profile; Huawei/ZTE/FiberHome OLT interoperability remains untested on GW040-NS.

## Canonical Patch List
See `SERIES.txt`.

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
