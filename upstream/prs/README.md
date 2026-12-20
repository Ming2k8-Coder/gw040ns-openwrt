# Ready-to-Review Upstream Pull Request Packages

All Pull Request packages below are prepared with authentic DCO sign-off:
`Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

> [!IMPORTANT]
> **Phase 3 Status — Forks Created, PR #0 Pushed & Ready, Remaining PRs Held**
> - Forks exist on GitHub: [`gianguyen14/firmware-utils`](https://github.com/gianguyen14/firmware-utils) (`master` @ `ee373272424c`) and [`gianguyen14/openwrt`](https://github.com/gianguyen14/openwrt) (`main` @ `2d24f29baa2b`).
> - **PR #0 submitted**: [`openwrt/firmware-utils#104`](https://github.com/openwrt/firmware-utils/pull/104) from [`gianguyen14/firmware-utils:add-mkvnpt-hdr2`](https://github.com/gianguyen14/firmware-utils/tree/add-mkvnpt-hdr2) (`6bc6a39`).
> - **PR #1–#7 are NOT pushed or submitted in bulk.** Unrelated driver changes inside PR #3, #5, and #6 have been split into **15 independent commits** (`0001`..`0015`) in [`../openwrt-2d24f29-commits/`](../openwrt-2d24f29-commits/).
> - Do **not** add `Tested-by:` tags for hardware tests that have not been executed on the `openwrt@2d24f29baa2b` (Linux `6.18.68`) base-board build.

---

## Dependency Matrix & Split Commit Sequence (`0001`..`0015`)

| PR | Commit(s) | Target / Scope | Title | Hard Dependency | Hardware Test Status (`2d24f29baa2b`) |
|---|---|---|---|---|---|
| **0** | `6bc6a39` | `openwrt/firmware-utils` | `mkvnpt-hdr2: add tool for VNPT/EcoNet HDR2 firmware images` | None | Host CMake + CRC32 + negative tests passed |
| **1** | `0001` | `openwrt/openwrt` (boot) | `airoha: en7523: set ARM TEXT_OFFSET and FIT loadaddr to 0x80208000` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **2** | `0002` | `openwrt/openwrt` (PCIe) | `airoha: en7523: add PCIe root-complex bogus BAR0 quirk` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **3a** | `0003` | `openwrt/openwrt` (pinctrl) | `airoha: en7523: exclude TX_DISABLE pad from PON pin group` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **3b** | `0004` | `openwrt/openwrt` (clk/reset) | `airoha: en7523: add reset pulse operation to clk-en7523` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **3c** | `0005` | `openwrt/openwrt` (I2C) | `airoha: en7523: add i2c-mt7621 compatible and DTSI node` | None | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| **3d** | `0006` | `openwrt/openwrt` (Ethernet) | `airoha: en7523: add Frame Engine and QDMA support to airoha_eth` | None (request author Ack/SoB) | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| **3e** | `0007` | `openwrt/openwrt` (DSA) | `airoha: en7523: add MT7530 MMIO DSA switch support and DTSI node` | `0006` (`&gdm1`) | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| **3f** | `0008` | `openwrt/openwrt` (PHY LED) | `airoha: en7523: configure MT7530 internal GPHY LED registers` | `0007` (optional follow-up) | Review needed (SCU `0x0210` restore + debug log) |
| **4** | `0009` | `openwrt/openwrt` (thermal) | `airoha: en7523: add read-only thermal sensor driver and DTSI node` | None (`scu_reg` included; DTSI context) | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| **5a** | `0010` | `openwrt/openwrt` (QDMA RX) | `airoha: net: airoha: sync only received bytes on QDMA RX` | `0006` (`airoha_eth`) | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **5b** | `0011` | `openwrt/openwrt` (BQL TX) | `airoha: net: airoha: batch per-subqueue BQL TX completions` | `0006` (`airoha_eth`) | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **5c** | `0012` | `openwrt/openwrt` (trTCM) | `airoha: en7523: fix WAN egress trTCM token bucket shift` | `0006` (`airoha_eth`) | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| **6a** | `0013` | `openwrt/openwrt` (network) | `airoha: en7523: configure MT7530 DSA ports in 02_network` | `0007` (DSA `lan1..lan4`) | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| **6b** | `0014` | `openwrt/openwrt` (upgrade) | `airoha: en7523: add HDR2-verified dual-slot sysupgrade for GW040-NS` | PR #0 (HDR2 format) | Shell/CRC sandbox verified; **untested on `6.18.68`** |
| **7** | `0015` | `openwrt/openwrt` (board) | `airoha: en7523: add VNPT iGate GW040-NS board support` | PR #0, `0001`–`0007`, `0009`, `0013`, `0014` | Build-verified on `6.18.68`; **not yet flashed/booted** |

## PR Package Folders

- **PR #0**: [00-firmware-utils-mkvnpt-hdr2](00-firmware-utils-mkvnpt-hdr2/PR-DRAFT.md) — ready to submit
- **PR #1**: [01-en7523-text-offset-loadaddr](01-en7523-text-offset-loadaddr/PR-DRAFT.md) (`0001`)
- **PR #2**: [02-en7523-pcie-bar0-quirk](02-en7523-pcie-bar0-quirk/PR-DRAFT.md) (`0002`)
- **PR #3**: [03-en7523-ethernet-dsa-i2c-pinctrl](03-en7523-ethernet-dsa-i2c-pinctrl/PR-DRAFT.md) (split into `0003`..`0008`)
- **PR #4**: [04-en7523-thermal-sensor](04-en7523-thermal-sensor/PR-DRAFT.md) (`0009`, includes `scu_reg`)
- **PR #5**: [05-en7523-qdma-rx-sync-bql-trtcm](05-en7523-qdma-rx-sync-bql-trtcm/PR-DRAFT.md) (split into `0010`..`0012`)
- **PR #6**: [06-gw040ns-dual-slot-sysupgrade](06-gw040ns-dual-slot-sysupgrade/PR-DRAFT.md) (split into `0013`..`0014`)
- **PR #7**: [07-vnpt-gw040ns-board-support](07-vnpt-gw040ns-board-support/PR-DRAFT.md) (`0015`)

## Deduplication & Header Fixes Applied in Phase 3
- Removed **12 duplicate Kconfig lines** from `en7523/config-6.18` (zero symbol drift vs the `2d24f29baa2b` build-tested candidate).
- Scoped `scu_reg` to commit `0009` (thermal) so thermal has zero DTSI node dependency on Ethernet (`0006`).
- Replaced Vietnamese header in `100-ARM-airoha-set-TEXT_OFFSET-2MiB.patch` and missing header in `110-PCI-quirk-airoha-EN7523-root-complex.patch` with concise English headers + `Origin:` + authentic DCO.
- Removed placeholder authors (`From: econet-42x6 port <local>`, `From: EN7523 port <noreply@localhost>`, `Signed-off-by: EN7523 port <noreply@localhost>`) from `202-29`, `202-30`, and `930-02`, replacing them with `Origin:` + authentic DCO.
- Fixed file mode on `base-files/etc/board.d/02_network` (`0755`).

> Experimental out-of-tree GPON/OMCI/EN7571 drivers (`Series 08`) and EN7523 NPU/HW NAT research (`v1.3.0`) remain completely excluded.
