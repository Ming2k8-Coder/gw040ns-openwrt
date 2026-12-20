# OpenWrt for VNPT iGate GW040-NS (V1 — Airoha/EcoNet EN7523)

**Language:** **English** | [Tiếng Việt](README.md)

[![Latest Release](https://img.shields.io/github/v/release/gianguyen14/gw040ns-openwrt?label=Latest%20Stable)](https://github.com/gianguyen14/gw040ns-openwrt/releases/latest)
[![Kernel](https://img.shields.io/badge/Linux-6.18.54-blue)](https://github.com/gianguyen14/gw040ns-openwrt)
[![Platform](https://img.shields.io/badge/SoC-Airoha%20EN7523-informational)](docs/hardware-and-flash.md)

OpenWrt (**Linux 6.18.54**) board support, dual-slot safe firmware, and native GPON/OMCI stack for the **VNPT iGate GW040-NS (V1)** GPON Wi-Fi 6 ONT (Airoha/EcoNet EN7523 dual-core ARMv7, MT7916 AX3000 DBDC Wi-Fi 6, MT7530 4× GbE DSA switch, EN7571 BoB optical transceiver).

> [!IMPORTANT]
> **Latest Official Stable Release: [`v1.2.0-gw040ns`](https://github.com/gianguyen14/gw040ns-openwrt/releases/tag/v1.2.0-gw040ns) (commit `a97b29a`)**
> - **Physically Validated on GW040-NS (`gw040ns-validate`: `PASS=9, WARN=0, FAIL=0`)**: GPON O5 operational, OMCI `generic` profile operational, zero optical alarms, exact 1:1 QDMA TX enqueue/completion parity, zero QDMA/DMA drops, 8/8 WAN TX BQL subqueues (`limit_min=32768`), SMP IRQ affinity active on CPU1, healthy available RAM, and intact dual-slot MTD layout.
> - **Safe Dual-Slot A/B Layout**: Keeps stock U-Boot (`mtd0`), `romfile`, factory Wi-Fi/optical calibration (`reservearea`), and Stock VNPT firmware in **Slot A (`tclinux`)** strictly `read-only`. OpenWrt writes exclusively to **Slot B (`tclinux_slave`, 30 MiB)** using stock-compatible `HDR2`+FIT images, with one-command rollback (`gw040ns-bootflag stock`).
> - **Upstream Status**: Base board/SoC support is being staged into 8 independently reviewable patch series under [`upstream/`](upstream/README.md). Native GPON/OMCI optical drivers remain experimental out-of-tree subsystems and are **not** claimed to be universally OLT-compatible beyond the tested VNPT Nokia ISAM (`ALCL`) OLT.

---

## 1. Latest Stable Downloads (`v1.2.0-gw040ns`)

| Artifact | Purpose | SHA-256 |
|---|---|---|
| **[openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin)** | Main firmware (~14.75 MiB, `HDR2`+FIT) for Slot B first-install & LuCI/SSH `sysupgrade` | `fe10e4dc611a739e649856250340f99f4f61a268afac1674c9e7939b498f97d2` |
| [gw040ns-v1.2.0-patches-6.18.tar.gz](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-v1.2.0-patches-6.18.tar.gz) | Complete Linux `6.18.54` kernel patch series (`950-01`..`950-39`) | `09a01034b87da437b83bd9e8d30a3abb43d2ae67450074d26fd044bba388e103` |
| [v1.2.0-optimization-report.md](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/v1.2.0-optimization-report.md) | Hardware acceleration audit & optimization report | `e819f6c034c6e0b0f849b8ed7936c3bb1bbb7b29e91fbf82efc634f817f74431` |
| [gw040ns-validate-v1.2.0.sh](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-validate-v1.2.0.sh) | One-shot hardware validator (pre-installed at `/usr/sbin/gw040ns-validate`) | `89811323b5801f687d4faa304d2b6675e1ea4bb82806262256b43a01289c271d` |
| [SHA256SUMS](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/SHA256SUMS) | Release checksum manifest | — |

---

## 2. Hardware Support Matrix

| Subsystem | Hardware | Implementation Status | Validation Level |
|---|---|---|---|
| **SoC** | Airoha / EcoNet EN7523 (Dual Cortex-A53 in ARMv7 32-bit) | Implemented | **Physically validated** |
| **RAM** | 512 MiB DDR3 (~480 MiB usable, 2 MiB ATF/PSCI reserved) | Implemented | **Physically validated** |
| **Flash** | 128 MiB Winbond SPI-NAND (On-Die ECC, Dual-Slot A/B) | Implemented (7 stock partitions RO) | **Physically validated** |
| **Thermal Sensor** | EN7523 read-only TADC diode (`airoha,en7523-thermal`) | Implemented (`402-08`, read-only) | **Boots and registers `thermal_zone0` on v1.2.0; accuracy not independently calibrated** |
| **LAN Switch** | MediaTek MT7530 MMIO DSA (`lan1..lan4`, `eth0` conduit) | Implemented (HW L2 bridge switch) | **Physically validated** |
| **Wi-Fi 6** | MediaTek MT7916 DBDC AX3000 (`14c3:7906` + `14c3:790a`) | Implemented (`mt7915e`, factory EEPROM `+0x4c000`) | **Physically validated** (430 Mbps local UL, >300 Mbps Internet UL) |
| **Optical Frontend** | Airoha **EN7571** BoB (I2C `0x70`, cal `+0x140477`, GPIO 16 TX-disable) | Implemented + R10 fail-closed safety | **Physically validated** (0 BOSA alarms, DDMI verified) |
| **GPON / OMCI** | EN7523 xPON MAC/PHY + Kernel OMCI (`generic` profile) | Experimental out-of-tree stack | **Physically validated on VNPT Nokia ISAM (`ALCL`) OLT**; other OLTs untested |
| **LEDs & Buttons** | 4 GPIO LEDs + 2 MT7916 Wi-Fi LEDs + 3 keys (`Reset`, `WPS`, `Wi-Fi`) | Implemented (`gw040ns-gpon-guard`, `mt76`) | **Observed working by the owner on v1.2.0; no formal test log** |
| **WAN Dataplane** | 32 KiB BQL (`950-35`), TX batching (`950-36`), RCU O(1) (`950-37`), Per-CPU (`950-38`), RX sync (`950-39`) | Implemented + SW flow offload | **Physically validated** (`v1.1.3-exp1` >300 Mbps UL; `v1.2.0` `PASS=9, WARN=0, FAIL=0`) |
| **Hardware NAT / PPE & WED** | EN7523 PPE / NPU | Intentionally disabled on GPON WAN (`950-31`) | Audited (stock relies on proprietary NPU; `v1.3.0` researched separately) |
| **Long-term multi-day soak** | Sustained load stability | — | **Not yet formally benchmarked** |
| **Upstream-based candidate image** (OpenWrt `2d24f29baa2b`, Linux `6.18.68`, base board only, no GPON) | See [docs/upstream/SANITIZED-VALIDATION-LOGS.md](docs/upstream/SANITIZED-VALIDATION-LOGS.md) | Built + structurally verified | **Not flashed / untested on hardware** |

---

## 3. Quick Installation, Validation & Recovery

1. **First-time install from Stock VNPT**: Back up all 12 MTD partitions first, write `squashfs-sysupgrade.bin` to Slot B (`tclinux_slave`) using decimal offsets with `/userfs/bin/mtd`, verify byte-for-byte, and flip `bootflag` (`0 -> 1`). Full step-by-step instructions: [docs/installation-and-rollback.md](docs/installation-and-rollback.md).
2. **Upgrade from OpenWrt `v1.0.x`/`v1.1.x`**: Verify SHA-256 and run `sysupgrade /tmp/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` (or via LuCI).
3. **Configure GPON Serial & PPPoE**:
   ```sh
   uci set omci.main.serial='VNPTxxxxxxxx'          # Printed on your device bottom label
   uci set omci.main.vendor_id='VNPT'
   uci set omci.main.olt_profile='generic'
   uci set omci.main.olt_profile_force='unspecified'
   uci set omci.main.hardware_version='GW040-NS'
   uci set omci.main.software_version_0='G040E5VN0T0203'
   uci set omci.main.software_version_1='G040E5VN0T0203'
   uci set omci.main.equipment_id='GW040-NS'
   uci commit omci && omcictl apply && /etc/init.d/gw040ns-gpon restart

   # Verify bring-up (~45s after boot):
   gw040ns-validate
   ```
   On tested VNPT Nokia ISAM OLTs, OMCI Class 171 maps Internet to **`eth1.226`** (GEM 257), yielding `MTU 1492` on `pppoe-wan`.
4. **Recovery & Rollback**:
   - **One-command return to Stock VNPT (Slot A)**: `gw040ns-bootflag stock && reboot`.
   - **OpenWrt Failsafe (physically verified)**: Connect Ethernet to **LAN 1 only** (`192.168.1.2/24` static IP), power on, tap **Reset** when LED blinks, `ssh root@192.168.1.1`.
   - **Power-loss overlay protection**: `/lib/preinit/81_gw040ns_overlay_guard` falls back to `ramoverlay` without erasing `/overlay` if JFFS2 mount fails.

---

## 4. Known Limitations

- **No EN7523 Hardware NAT / PPE or Wi-Fi WED on GPON WAN**: Uses Linux software flow offloading (`flow_offloading=1`, `flow_offloading_hw=0`), already validated >300 Mbps symmetric on a 300 Mbps line.
- **OLT Interoperability**: Verified on VNPT Nokia ISAM (`ALCL`) with `generic` profile; Huawei, ZTE, and FiberHome OLTs have not been physically tested on GW040-NS.
- **Raw SPI-NAND JFFS2 Overlay**: Protected non-destructively by `81_gw040ns_overlay_guard`; UBIFS migration is a future milestone.
- **Stock U-Boot Recovery**: Stock U-Boot (`G040E500000003`) has no HTTP recovery and no button polling; UART (3.3V USB-TTL) is strongly recommended before modifying `bootflag` on a primary router.

---

## 5. Documentation & Upstream Preparation Index

| Document | Contents |
|---|---|
| [upstream/README.md](upstream/README.md) | 8-series upstream split plan, dependency graph & DCO policy |
| [docs/upstream/UPSTREAM-READINESS-REPORT.md](docs/upstream/UPSTREAM-READINESS-REPORT.md) | Full Phase 1 audit vs OpenWrt `main` (`2d24f29baa2b`), provenance, licensing & remaining blockers |
| [docs/upstream/OPENWRT-TOH-SUBMISSION.md](docs/upstream/OPENWRT-TOH-SUBMISSION.md) | OpenWrt Table of Hardware submission draft & hardware matrix |
| [docs/upstream/OPENWRT-PR-DRAFT.md](docs/upstream/OPENWRT-PR-DRAFT.md) | Official OpenWrt device support PR draft (for maintainer review) |
| [docs/upstream/COMMUNITY-CONTRIBUTIONS.md](docs/upstream/COMMUNITY-CONTRIBUTIONS.md) | Evidence-based collaboration drafts for 4 community repositories |
| [docs/upstream/SANITIZED-VALIDATION-LOGS.md](docs/upstream/SANITIZED-VALIDATION-LOGS.md) | Sanitized physical hardware validation & GPON O5/OMCI logs |
| [docs/v1.2.0-optimization-report.md](docs/v1.2.0-optimization-report.md) | Technical optimization report & hardware acceleration audit |
| [docs/R10-INDEPENDENT-AUDIT.md](docs/R10-INDEPENDENT-AUDIT.md) | Independent R10 optical & boot safety audit |
| [docs/hardware-and-flash.md](docs/hardware-and-flash.md) | SPI-NAND map, `reservearea` offsets, GPIO/LEDs & MT7530 switch (VI) |
| [docs/bootloader-and-recovery.md](docs/bootloader-and-recovery.md) | Stock U-Boot, `HDR2`+FIT, 21.97 MiB RAM limit & Failsafe recovery (VI) |
| [docs/installation-and-rollback.md](docs/installation-and-rollback.md) | Backup, Slot B install, `sysupgrade` & rollback guide (VI) |
| [docs/gpon-omci-and-patches.md](docs/gpon-omci-and-patches.md) | GPON/OMCI stack, patches `950-01`..`950-39`, Class 171 & LEDs (VI) |

---

## 6. Reproducible Build & Offline Regression Suite

```bash
# Run offline regression suite (C BQL/RCU tests, mkvnpt-hdr2, DTS compile, zero-fuzz patches, GPON safety, shell sandbox, secret scan):
bash tests/test_secret_scan.sh
bash tests/test_gpon_safety.sh
bash tests/test_dts_compile.sh
bash tests/test_patch_series.sh
bash tests/test_shell_scripts.sh
python3 tests/test_hdr2_fit.py
gcc -O2 -Wall -Wextra -Werror tests/test_bql_rcu_accounting.c -o /tmp/t && /tmp/t && rm -f /tmp/t

# Full reproducible OpenWrt build (pinned to OpenWrt commit 9b95be917b28):
./scripts/apply-overlay.sh
./scripts/build.sh
```

---

## 7. Community Attribution & Licensing

- **Not affiliated with VNPT Technology, Airoha/EcoNet, or MediaTek.** OpenWrt is a registered trademark of Software in the Public Interest, Inc.
- **Licensing**: Linux kernel patches, Device Trees (`GPL-2.0-only OR BSD-2-Clause`), and OpenWrt target/package scripts are licensed under **`GPL-2.0-only` / `GPL-2.0-or-later`** per each file's SPDX identifier. Inherited community code retains its original authors and GPL-2.0 licenses.
- **Acknowledgements**:
  - [realldz/econet-42x6-openwrt](https://github.com/realldz/econet-42x6-openwrt) — EN7523 Linux 6.18 base, xPON/OMCI stack, `omci-agent`, `luci-app-omci`, PCIe/TEXT_OFFSET/pinctrl fixes.
  - **Benjamin Larsson** & **Matheus Sampaio Queiroga** ([Sirherobrine23/airoha_kernel](https://github.com/Sirherobrine23/airoha_kernel)) — EN7523 `airoha_eth`, MT7530 MMIO DSA, PCS, and SIF I2C patches.
  - [idiazraz/alphawrt-gn630e](https://github.com/idiazraz/alphawrt-gn630e) & [idiazraz/gn630v-alphawrt](https://github.com/idiazraz/gn630v-alphawrt) — Fail-closed O7 optical safety, O3–O5 timing, EN7571 latch-off avoidance, OMCC crypto & RX ring ideas.
  - [ResearcherPT/openwrt-gw040ns](https://github.com/ResearcherPT/openwrt-gw040ns) & [Ming2k8-Coder/GW040-NS_openwrt](https://github.com/Ming2k8-Coder/GW040-NS_openwrt) — GW040-NS hardware research, `reservearea` offsets, and community documentation.
  - [Cris7015/xr500v-openwrt](https://github.com/Cris7015/xr500v-openwrt) — EcoNet GPON S1 sleep window reference.
