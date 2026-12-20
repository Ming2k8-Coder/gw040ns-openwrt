# Community Collaboration Drafts (For Owner Review Before Publishing)

> [!IMPORTANT]
> **DO NOT SUBMIT AUTOMATICALLY.** Every draft below is prepared for review and manual submission by **Gia Nguyen** (`truongphamgianguyen@chilanggialai.edu.vn`). All drafts recognize prior community work, avoid competitive framing, stick strictly to physically verified facts (clearly separating `v1.2.0`/Linux `6.18.54` hardware results from `2d24f29baa2b`/Linux `6.18.68` build-only results), and contain zero personal/device identifiers.

---

## 1. Draft for `Ming2k8-Coder/GW040-NS_openwrt`

- **Target**: Comment on existing open Issues (`#3`, `#4`, `#5`, `#6`, `#8`) or a single consolidated hardware-verification Issue referencing `#3`–`#8`.
- **Proposed Title**: `hw: live GW040-NS V1 verification findings (EN7571 BoB, MTD dual-slot, GPIO/LEDs, MT7916 EEPROM, sysupgrade)`

### Draft Body
```markdown
Hi @Ming2k8-Coder,

Thank you for your detailed hardware documentation and reverse-engineering work on the VNPT iGate GW040-NS — your `/proc/mtd`, PCIe BDF, and `led.conf` findings were a huge help when bringing up Linux 6.18 on real GW040-NS V1 hardware.

I wanted to share several live hardware-verified findings from a GW040-NS V1 unit in case they help close or refine open issues #3, #4, #5, #6, and #8:

1. **Optical Frontend Identification (relates to #8)**:
   - On the tested GW040-NS V1 unit, the BoB optical transceiver on SIF I2C `0x1fbf8000` address `0x70` probes as an **Airoha EN7571** (rev 2, KT1, DDMI1) rather than MT7570, with a 512-byte little-endian BoB calibration blob at `reservearea + 0x140477` (`magic 0x07050701` at `+0x94`).
   - Note: Different GW040-NS hardware revisions may vary, so noting EN7571 on V1 (with revision caveat) could help users checking DDMI/calibration.

2. **GPIO LEDs, Keys & TX-Disable (relates to #3)**:
   - Verified on live GW040-NS V1 boot:
     - LEDs (all `GPIO_ACTIVE_LOW`): Power = GPIO 27, Internet = GPIO 1, LOS (red) = GPIO 6, PON = GPIO 10; Wi-Fi 2.4G/5G LEDs are driven directly by MT7916 (`mt76-phy0`/`mt76-phy1`).
     - Buttons (all `GPIO_ACTIVE_LOW`): Reset = GPIO 0, WPS = GPIO 11, Wi-Fi = GPIO 26 (`KEY_RFKILL`).
     - Optical TX-disable = GPIO 16 (`GPIO_ACTIVE_HIGH`). Excluding pin 28 (GPIO 16) from the EN7523 `pon` pinctrl group prevents `-EINVAL` pinmux collision with the xPON PHY driver.

3. **MT7916 Calibration & PCIe Quirk (relates to #4)**:
   - Confirmed factory 4096-byte MT7916 EEPROM at `reservearea + 0x4c000` (`chip_id = 0x7916` LE) loads cleanly with `mt7915e` (`pcie1/pci@1,0/wifi@0,0`, `14c3:7906`; HIF2 `14c3:790a` on `pcie0`) once the EN7523 PCIe RC bogus BAR0 quirk is applied. Measured 387/430 Mbps local Wi-Fi 6 iPerf3 and >300 Mbps Internet upload.

4. **Dual-Slot SPI-NAND & `HDR2`+FIT Sysupgrade (relates to #5 & #6)**:
   - Stock U-Boot (`G040E500000003`) skips 256-byte `HDR2` (`+0x100`), expects FIT subimages `fdt@1`, `kernel@1` (`0x80208000`), `filesystem@1`, `conf@1`, and decompresses strictly below `loadaddr = 0x81800000` (`< 21.97 MiB` decompressed kernel).
   - Keeping `tclinux` (Slot A) and `reservearea` (`0x06dc0000`, `2.00 MiB`) strictly `read-only`, isolating the 1-byte `bootflag` into its own 128 KiB eraseblock (`0x06fc0000`), and targeting Slot B (`tclinux_slave`, `0x01ec0000`, `30 MiB`, `openwrt,fit-offset = <0x100>`) allows safe OpenWrt-to-OpenWrt `sysupgrade` and 1-command rollback to stock without touching calibration.
   - Note: Stock U-Boot appends `root=/dev/mtdblock6` on Slot B (`bootflag=1`), so `CONFIG_CMDLINE_EXTEND=y` with `CONFIG_CMDLINE="root= rootfstype=squashfs,jffs2"` prevents a Slot B rootfs panic while preserving `ethaddr=`.
   - OpenWrt Failsafe was verified working on **LAN 1** (`192.168.1.2/24`).

Happy to share clean patches or test notes for any of these items if helpful. Thanks again for your work on GW040-NS!
```

---

## 2. Draft for `realldz/econet-42x6-openwrt`

- **Target**: Issue or Pull Request discussion on `realldz/econet-42x6-openwrt`.
- **Proposed Title**: `EN7523 QDMA/BQL upload throughput fixes, RCU GPON classifier, RX DMA sync & EN7523 GPON O3->O5 notes`

### Draft Body
```markdown
Hi @realldz,

First, huge thanks for `econet-42x6-openwrt` — your EN7523 Linux 6.18 base, `TEXT_OFFSET`/`PCIe` fixes, xPON/OMCI stack, and `omci-agent` made it possible to bring up native GPON O5 + Wi-Fi 6 on the VNPT iGate GW040-NS (also EN7523 + MT7916 + EN7571).

While validating high-rate Wi-Fi -> PPPoE -> GPON traffic on EN7523 hardware, we found and fixed several reusable EN7523 `airoha_eth` / QDMA / xPON issues that should directly benefit `vGP-42X6V1` and other EN7523 boards too:

1. **Wi-Fi -> GPON Upload Capped at ~130 Mbps (Linux BQL Starvation on Shared QDMA1)**:
   - `airoha_qdma_tx_napi_poll()` calls `netdev_tx_completed_queue(txq, 1, skb->len)` per packet inside `q->lock` with `TX_IRQ_THR=1`. Under Wi-Fi A-MPDU + GPON DBA jitter, DQL converged to `limit = 3036` bytes (`2 x 1518 B`), starving `eth1/tx-7`.
   - Setting `netdev_queue_set_dql_min_limit(txq, 32768)` on EN7523 GPON WAN queues, isolating unlocked OMCI OAM (`airoha_eth_xmit_xpon_oam()` on `q_tx[7]`) via per-descriptor `bool skip_bql`, fixing `airoha_qdma_wake_netdev_txqs()` so it only clears `DRV_XOFF` (never bypassing BQL `STACK_XOFF`), and batching `netdev_tx_completed_queue()` per subqueue per NAPI poll (moving `napi_consume_skb()` outside `q->lock`) raised Wi-Fi Internet upload from ~130 Mbps to **>300 Mbps** (line rate) with exact 1:1 enqueue/completion parity (`281,323 data + 399 OAM = 281,722 completions`, 0 drops, 0 DMA errors).
2. **Additional Reusable EN7523 Dataplane Fixes**:
   - **QDMA RX exact-length DMA sync**: Validate descriptor `len` and pass `len` to `dma_sync_single_for_cpu()` instead of syncing the full ~1728 B buffer on non-coherent ARMv7.
   - **EN7523 WAN egress trTCM bucket shift**: `1024 << shift` (`CBS=5`, `PBS=6`) matching hardware units.
   - **GPON S1 sleep window**: Initializing `0x43a8 = 0xffffffff` and `0x43a4 |= BIT(30)` (cross-checked with `xr500v-openwrt` and EN7523 stock driver).
   - **EN7523 hardware BIP/BER**: Enabling `has_gpon_bip = true` on `airoha_en7523_xpon_phy_data` (`0x1faf0234`/`0x1faf024c`).
   - **RCU O(1) `vid_map[0..4095]` GPON service lookup** & **per-CPU `u64_stats_sync` xPON counters** (removing per-packet `spin_lock_bh` + 256-slot linear scan and 32-bit ARM `atomic64_t` bus contention).
   - **Prevent `nft` D-state deadlock on `eth1`**: Returning `-EOPNOTSUPP` for `TC_SETUP_BLOCK`/`TC_SETUP_FT` on xPON-managed GDM2.
   - **OMCI Class 171 cross-GEM VLAN leak fix** & **QDMA1 HW GRO default-off** on EN7523 (`-EBUSY` on `airoha_dev_open()`).
3. **EN7523 Read-Only Thermal Sensor**:
   - Added read-only `airoha,en7523-thermal` backend in `airoha_thermal.c` (reading BL2 `PTPSPARE0/2` eFuse + Chip-SCU `0x2f0` `DOUT_TADC` 4/6 trimmed mean, never touching AVS or PTP shutdown).

All patches preserve original attribution and are cleanly separated in `gianguyen14/gw040ns-openwrt` (`upstream/prs/` and `upstream/series/`). Note: throughput and `PASS=9, WARN=0, FAIL=0` results are from physical GW040-NS hardware on Linux `6.18.54` (`v1.1.3-exp1` / `v1.2.0-gw040ns`); the rebased Linux `6.18.68` (`airoha_gdm_dev`) series is **compile/CI-verified only** and has not yet been booted on hardware. Happy to open targeted PRs for whichever pieces fit `econet-42x6-openwrt`!
```

---

## 3. Draft for `ResearcherPT/openwrt-gw040ns`

- **Target**: Issue or Discussion on `ResearcherPT/openwrt-gw040ns`.
- **Proposed Title**: `Sharing verified GW040-NS V1 findings: safe dual-slot HDR2+FIT layout, EN7523 thermal, GPON O5 & QDMA/BQL fixes`

### Draft Body
```markdown
Hi @ResearcherPT,

Thank you for your early research on the VNPT iGate GW040-NS and `vnptmodemresearch` — your documentation on `reservearea` and the GW040-NS platform was an important reference for our work.

Sharing a summary of physically verified GW040-NS V1 results from our Linux 6.18.54 port in case any parts are useful for your `universal-build` branch:

- **Safe Dual-Slot A/B Flash Map**: Keeping all 7 stock partitions (`bootloader`, `romfile`, `tclinux`, `config`, `userdata`, `safedata`, `reservearea`) strictly `read-only` and isolating `bootflag` (`0x06fc0000`, 128 KiB) allows flashing OpenWrt solely into Slot B (`tclinux_slave`, 30 MiB) with 1-command rollback to stock VNPT.
- **Stock U-Boot `HDR2` + FIT & RAM Bounds**: Stock U-Boot (`G040E500000003`) requires `fdt@1`, `kernel@1` (`0x80208000`), `filesystem@1`, `conf@1`, inverted CRC32 in `HDR2`, and decompressed kernel `< 21.97 MiB` (`< 0x81800000`). We also wrote a zero-dependency C tool (`mkvnpt-hdr2.c`, host CMake/CRC-verified; U-Boot TFTP path on the `6.18.68` candidate not yet hardware-tested) to replace inline Python header scripts.
- **Hardware Findings**: Verified EN7571 BoB (`0x70`, cal `reservearea + 0x140477`), MT7916 factory EEPROM (`+0x4c000`), read-only EN7523 thermal sensor (`airoha,en7523-thermal`), OpenWrt Failsafe on **LAN 1**, and non-destructive `ramoverlay` preinit fallback when raw SPI-NAND JFFS2 fails to mount after power loss.
- **GPON O5 & Performance**: Achieved GPON O5 + OMCI `generic` + PPPoE (`eth1.226`) on VNPT Nokia ISAM OLT with full R10 fail-closed optical safety, and fixed the EN7523 BQL upload bottleneck (`limit_min = 32768` + per-subqueue TX completion batching -> >300 Mbps Wi-Fi upload, 0 drops).

Let us know if you'd like clean cherry-pickable patches or DTS snippets for `openwrt-gw040ns`!
```

---

## 4. Draft for `idiazraz/alphawrt-gn630e`

- **Target**: Issue or Discussion on `idiazraz/alphawrt-gn630e`.
- **Proposed Title**: `Thank you + EN7523/EN7571 optical safety & QDMA/BQL findings from GW040-NS`

### Draft Body
```markdown
Hi @idiazraz,

Thank you for your excellent work on `alphawrt-gn630e` / `gn630v-alphawrt` — your fail-closed O7 optical safety design, EN7571 latch-off avoidance, O3–O5 timing fixes, and clear attribution/SPDX discipline were directly credited and built upon in our VNPT iGate GW040-NS (EN7523 + EN7571) OpenWrt port.

Wanted to share a few EN7523/EN7571 findings from physical GW040-NS testing that may also be useful on Skyworth GN630E/GN630V:

1. **R10 Optical Safety Hardening (EN7571 + xPON PHY)**:
   - Added strict I2C error propagation & clean shutdown TX-disable in `airoha_lddla`, centralized PHY TX gating, rogue-ONU clear rate-limiting/accounting, and eliminated fake-success OMCI responses for unsupported MEs.
   - Kept EN7523 `0x0408` extended-preamble writes disabled by default (`en7523_allow_ext_preamble=false`, `0600`) and gated activation behind a `START=99` boot-safe service with a 15-second crash-sentinel and EN7571 `ready=1 tx_fault=0` check.
2. **OMCI & OLT Interoperability (Nokia ISAM `ALCL`)**:
   - Observed `-ENOSPC (-28)` on service table limits and cross-GEM VLAN leakage when VEIP Class 171 rules were shared across GEM ports; isolating Class 171 per-GEM rules and restoring encrypted non-zero OMCC + PLOAM TX FIFO locking + EN7523 hardware BIP (`0x1faf0234`/`0x1faf024c`) resolved O5 stability on VNPT Nokia ISAM with `generic` profile.
3. **QDMA1 BQL Upload Bottleneck & OMCI `skip_bql` Race Fix**:
   - Discovered that `airoha_eth_xmit_xpon_oam()` on `q_tx[7]` shared Linux `tx-7` BQL accounting without holding `txq->_xmit_lock`, and per-packet `netdev_tx_completed_queue(txq, 1, len)` collapsed BQL to `3036 B` under Wi-Fi + GPON DBA jitter.
   - Adding per-descriptor `bool skip_bql` for OAM, `limit_min = 32768` on GPON WAN TX queues, `DRV_XOFF`-only shared-ring wake (preserving BQL `STACK_XOFF`), and per-subqueue TX completion batching raised Wi-Fi upload from ~130 Mbps to >300 Mbps with exact 1:1 completion parity and 0 drops.

Full diffs and offline regression tests are available in `gianguyen14/gw040ns-openwrt` (`upstream/prs/` & `upstream/series/07-en7523-qdma-improvements/`, `08-gpon-omci-stack/`). Note: physical GW040-NS validation applies to Linux `6.18.54` (`v1.1.3-exp1` / `v1.2.0-gw040ns`); the rebased Linux `6.18.68` base-board series is build-verified only and awaits hardware testing. Happy to share clean standalone patches if any of these apply to GN630E!
```
