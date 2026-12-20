# OpenWrt Upstream Patch Series Plan — VNPT iGate GW040-NS (Airoha EN7523)

This directory splits the GW040-NS OpenWrt port (`v1.2.0-gw040ns`, commit `a97b29a`) into **8 small, independently reviewable patch series** suitable for staged upstream submission to `openwrt/openwrt` and Linux mainline.

> [!IMPORTANT]
> **DCO & Attribution Policy**:
> - **No fabricated `Signed-off-by:` or `Tested-by:` tags.** All submitting DCO sign-offs use the maintainer's authentic identity (`Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`). No `Tested-by:` tags are fabricated.
> - **Original authorship preserved.** Inherited community patches retain their original authors (e.g., Benjamin Larsson, Matheus Sampaio Queiroga, Christian Marangi, Lorenzo Bianconi, `realldz/econet-42x6-openwrt`, `idiazraz/alphawrt-gn630e`, `ResearcherPT/openwrt-gw040ns`, `Ming2k8-Coder/GW040-NS_openwrt`).
> - **Independent from `v1.3.0` NPU/HW NAT research.** None of these series touch EN7523 NPU firmware or hardware NAT flow offload.

---

## Upstream Dependency Graph

```mermaid
flowchart TD
    S4["Series 04: HDR2/FIT Image Tool (mkvnpt-hdr2)<br/>+ ARM TEXT_OFFSET 0x208000"]
    S3["Series 03: EN7523 Ethernet (airoha_eth)<br/>+ MT7530 MMIO DSA + PCS"]
    S6["Series 06: EN7523 Read-Only Thermal Sensor<br/>(airoha_thermal.c)"]
    S1["Series 01: VNPT iGate GW040-NS<br/>Base Board Support (DTS + Device)"]
    S2["Series 02: MT7916 Wi-Fi Calibration (nvmem)<br/>+ Factory MAC Handling"]
    S5["Series 05: Safe Dual-Slot Sysupgrade<br/>(platform.sh HDR2 check + tclinux_slave)"]
    S7["Series 07: Reusable EN7523 QDMA<br/>(trTCM, BQL min, Batching, RX Sync)"]
    S8["Series 08: Out-of-Tree GPON / OMCI / EN7571<br/>(Separate Long-Term Experimental Series)"]

    S4 --> S1
    S3 --> S1
    S1 --> S2
    S1 --> S5
    S4 --> S5
    S3 --> S7
    S6 -.optional.-> S1
    S1 -.separate track.-> S8
    S3 -.separate track.-> S8
    S7 -.enhances.-> S8
```

### Dependency Order (Recommended Submission Sequence)

| Order | Series | Scope | Target Tree | Prerequisites | Readiness |
|---|---|---|---|---|---|
| 1 | [03-mt7530-dsa-and-ethernet](series/03-mt7530-dsa-and-ethernet/COVER-LETTER.md) | SoC reusable: EN7523 `airoha_eth`, MT7530 MMIO DSA, PCS | Linux netdev + OpenWrt `target/linux/airoha` | Rebase onto OpenWrt `main` `airoha_gdm_dev` (`161-*`/`165-*`) | Needs rebase & author DCO |
| 2 | [06-en7523-thermal-sensor](series/06-en7523-thermal-sensor/COVER-LETTER.md) | SoC reusable: `airoha,en7523-thermal` read-only driver + DT binding | Linux thermal + OpenWrt `target/linux/airoha` | Rebase onto `260-*`/`262-*`/`402-09` regmap thermal | Nearly ready (clean isolated patch) |
| 3 | [04-hdr2-fit-firmware-image](series/04-hdr2-fit-firmware-image/COVER-LETTER.md) | Reusable: `mkvnpt-hdr2.c` (`firmware-utils`), `loadaddr=0x80208000`, `TEXT_OFFSET=0x208000` | OpenWrt `firmware-utils` + `target/linux/airoha` | None | Ready for review (C tool built & tested) |
| 4 | [01-vnpt-gw040ns-board-support](series/01-vnpt-gw040ns-board-support/COVER-LETTER.md) | Board-specific: `vnpt_gw040-ns` DTS (split SoC/board), LEDs/keys, NAND partitions, `en7523.mk` | OpenWrt `target/linux/airoha` | Series 03 + Series 04 | Ready after Series 03/04 |
| 5 | [02-mt7916-wifi-cal-and-mac](series/02-mt7916-wifi-cal-and-mac/COVER-LETTER.md) | Board-specific: MT7916 `nvmem-cells` EEPROM (`+0x4c000`), `110-PCI-quirk`, MAC derivation | OpenWrt `target/linux/airoha` | Series 01 | Ready after Series 01 |
| 6 | [05-dual-slot-sysupgrade](series/05-dual-slot-sysupgrade/COVER-LETTER.md) | Board-specific: clean `platform.sh` (HDR2+CRC32 check, `tclinux_slave` write), optional overlay guard | OpenWrt `target/linux/airoha` | Series 01 + Series 04 | Ready after Series 01/04 |
| 7 | [07-en7523-qdma-improvements](series/07-en7523-qdma-improvements/COVER-LETTER.md) | SoC reusable: trTCM bucket shift, WAN BQL `min_limit`, per-subqueue TX batching, RX exact-len DMA sync | Linux netdev + OpenWrt `target/linux/airoha` | Series 03 | Ready after Series 03 rebase |
| 8 | [08-gpon-omci-stack](series/08-gpon-omci-stack/COVER-LETTER.md) | Out-of-tree experimental: `optical_frontend`, `airoha_lddla` (EN7571), `phy-airoha-xpon`, `xpon`/`omci`, R10 safety | Separate long-term subsystem RFC / feed | Series 01–07 + upstream subsystem review | Experimental — separate track |

---

## Baseline Comparison & Phase 2 Verified Upstream Series

- **Hardware-Validated Full GPON Build Baseline (`v1.2.0-gw040ns`)**: `openwrt/openwrt` commit `9b95be917b2804cf877ca05c078175b37a3a95bf` (Linux `6.18.54`).
- **Phase 2 Upstream Base-Board Build Baseline (Verified Clean Build)**: `openwrt/openwrt` `main` commit `2d24f29baa2b547fe03f7d55e6374b34758cefb6` (Linux `6.18.68`, `airoha_gdm_dev` architecture).
  - **Ready-to-Review Split PR Packages (1 `firmware-utils` + 7 `openwrt/openwrt`)**: [`prs/`](prs/README.md).
  - **Actual Git Commit Series (`git format-patch`, verified `git apply --check` on `2d24f29baa2b`)**: [`openwrt-2d24f29-commits/`](openwrt-2d24f29-commits/) (`0001`..`0015`, split into independent commits by subsystem with deduplicated `config-6.18`).
  - **Rebased Linux `6.18.68` Kernel Patches (`--fuzz=0` verified)**: [`openwrt-2d24f29-patches/`](openwrt-2d24f29-patches/) (`402-08`, `930-03`..`930-06`, `950-01`..`950-03`).
  - **`openwrt/firmware-utils` CMake Patch (CMake-built & HDR2-verified)**: [`series/04-hdr2-fit-firmware-image/0001-firmware-utils-add-mkvnpt-hdr2.patch`](series/04-hdr2-fit-firmware-image/0001-firmware-utils-add-mkvnpt-hdr2.patch).
  - **Devicetree Binding YAML Schemas (`4/4` validated)**: [`bindings/`](bindings/).
  - **Authentic Provenance & Licensing Audit**: [`PROVENANCE.md`](PROVENANCE.md).
  - **Upstream Base-Board Firmware Candidate (Build-Verified, Pending Physical Hardware Boot)**:
    - `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` (`8,388,885 B`, SHA-256 `230d24f9d932e5b3f1d6b01c16538b3af20e3bc41f580bc8388636a28df89e46`)
    - Verified: `HDR2 CRC=0x671f20e7`, `FIT SHA-1 OK`, decompressed kernel `12.55 MiB` (`+9.42 MiB` margin below `0x81800000`), SquashFS aligned `0x3a0000`, `7/7` vendor NAND partitions `read-only`, `nvmem-cells` MT7916 EEPROM (`+0x4c000`).
    - *Note: Built cleanly from `openwrt@2d24f29baa2b` without experimental GPON/OMCI or NPU code; physical hardware boot test on GW040-NS is still pending (`v1.2.0-gw040ns` remains the physically validated stable release).*
- See [UPSTREAM-READINESS-REPORT.md](../docs/upstream/UPSTREAM-READINESS-REPORT.md) for the complete readiness audit and remaining human-action blockers.
