# Community Collaboration Drafts — Phase 4 (Owner Approval Required)

> [!NOTE]
> **Published Status (2026-12-21, Approved by Owner):** All four items below have been posted in order without duplicating prior comments:
> 1. `ResearcherPT/vnptmodemresearch#25` (Vietnamese supplemental follow-up): https://github.com/ResearcherPT/vnptmodemresearch/pull/25#issuecomment-7907916529
> 2. `Sirherobrine23/airoha_kernel` (RFC Issue): https://github.com/Sirherobrine23/airoha_kernel/issues/11
> 3. `idiazraz/gn630v-alphawrt` (Issue): https://github.com/idiazraz/gn630v-alphawrt/issues/25
> 4. `Kiwironic/openwrt-en7523#1` (Comment): https://github.com/Kiwironic/openwrt-en7523/issues/1#issuecomment-7907918059
> - English for international targets (`Sirherobrine23/airoha_kernel`, `idiazraz/gn630v-alphawrt`, `Kiwironic/openwrt-en7523#1`).
> - Vietnamese for Vietnamese target (`ResearcherPT/vnptmodemresearch#25`).
> - Preserves original authorship, licenses, and provenance — no bulk `From:` rewriting.
> - Zero personal/device identifiers (no GPON SN, MAC, IP, credentials, or private dumps).
> - Clearly labels **`[HW]`** (hardware-tested on GW040-NS V1, Linux `6.18.54`), **`[BUILD]`** (build/host-tested only), and **`[STOCK-RE]`** (reverse-engineering hypothesis / disassembly evidence).

---

## 1. `Sirherobrine23/airoha_kernel` — New RFC Issue (English)

- **Target:** `https://github.com/Sirherobrine23/airoha_kernel/issues/new`
- **Proposed Title:** `RFC: EN7523/EN7571 GPON fixes (Class 171 cross-GEM leak, trTCM bucket shift, BQL/TX batching, optical safety)`

### Draft Body
```markdown
Hi @Sirherobrine23 and @merbanan,

Thank you for maintaining `airoha_all` and for the recent EN7523 PPE/QDMA/LRO and xPON updates (especially `58c59825`, `09aa9003`, `b04cf6cb`, and `a73220ee`).

While validating Linux 6.18.54 on a VNPT iGate GW040-NS V1 (EN7523 + EN7571 BoB + MT7916), we hit five reproducible GPON/QDMA/optical issues that may still be relevant to `airoha_all` (and complementary to `58c59825` / `09aa9003`). I would like to check which of these are still open after your December xPON rewrite before preparing small, properly attributed GPL-2.0 PRs:

1. **Shared VEIP Class 171 cross-GEM VLAN leak (`[HW]` on Nokia ISAM HGU bridge)**
   - Patch: https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-30-net-xpon-omci-prevent-class171-cross-gem-vlan-leak.patch
   - Root cause: On multi-service HGU bridges with a single VEIP (e.g. `0x0a01`) and multiple WAN bridge ports, staging Class 84 (VLAN Tagging Filter) and Class 171 (Extended VLAN) in the same pass installs Class 171's rule across unrelated GEM ports, misrouting PPPoE frames onto the wrong GEM.
   - Fix: Two-pass staging in `omci_agent_stage_path_locked()` — prefer per-port Class 84 when present, fall back to Class 171 only when no Class 84 filter exists for that bridge path.
   - Note: Based on the earlier `omci/agent.c` tree; happy to check whether your rewritten `net/xpon/omci/` already separates Class 84 and Class 171.

2. **EN7523 WAN egress trTCM 1024-byte token bucket shift (`[STOCK-RE]` + `[HW]` default-on)**
   - Patch: https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-33-airoha-eth-en7523-gpon-trtcm-bucket-shift.patch
   - Rebased onto `airoha_gdm_dev`: https://github.com/gianguyen14/gw040ns-openwrt/blob/main/upstream/openwrt-2d24f29-commits/0012-airoha-en7523-fix-WAN-egress-trTCM-token-bucket-shif.patch (`[BUILD]`)
   - Root cause: On EN7523 `REG_EGRESS_TRTCM_CFG` byte mode, hardware encodes the bucket size as `1024 << shift` bytes rather than `1 << shift`. Using `__fls(bucket_size)` directly programs `shift=15` (32 MiB) instead of `shift=5` (32 KiB) for CBS and `shift=6` (64 KiB) for PBS.
   - Fix: 1024-byte ceiling-shift encoding specifically for EN7523 byte mode.

3. **EN7523 GPON WAN BQL starvation + OMCI `skip_bql` + per-subqueue TX completion batching (`[HW]`)**
   - Patches:
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-35-airoha-eth-en7523-xpon-wan-bql-minimum.patch
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-36-airoha-eth-per-subqueue-tx-completion-batching.patch
   - Rebased batching patch (`[BUILD]`): https://github.com/gianguyen14/gw040ns-openwrt/blob/main/upstream/openwrt-2d24f29-commits/0011-airoha-net-airoha-batch-per-subqueue-BQL-TX-completi.patch
   - Root cause:
     - Under Wi-Fi -> PPPoE -> GPON upload, Linux DQL converged `tx-7` `limit` to `3036` bytes (~2 MTU frames), capping Wi-Fi upload around 130 Mbps despite idle CPU and zero QDMA drops.
     - Internal OMCI OAM TX bypassed qdisc/`HARD_TX_LOCK` while still updating BQL accounting on the same subqueue.
     - Waking the classifier-selected QDMA ring did not always wake stopped Linux subqueue `tx-7`.
     - Single-packet `netdev_tx_completed_queue()` and `dev_kfree_skb_any()` ran inside `q->lock`.
   - Validation (`[HW]` on Linux 6.18.54): `min_limit=32 KiB` + `skip_bql` + 8-slot per-subqueue batching (freeing skbs with `napi_consume_skb()` outside `q->lock`) gave exact 1:1 enqueue/completion parity (`281,323 data + 399 OAM = 281,722 completions`, `0` drops, `0` DMA errors) and lifted Wi-Fi Internet upload from ~130 Mbps to >300 Mbps (one test reached 349 Mbps UL).

4. **EN7571 TX safety gate & R10 rogue-rearm accounting (`[HW]` safe operation, fault paths code-audited)**
   - Patches:
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-15-airoha-lddla-en7571-tx-safety-i2c-shutdown.patch
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-18-airoha-xpon-r10-gpon-safety-tx-gate-rogue-accounting.patch
   - Key items: keep DCL off during I2C probe until explicit `.tx_enable()` (gated on valid BoB cal + ready + no fault latch), check all I2C rd/wr errors, quiesce DCL on `shutdown()`/`remove()`, latch TX off on 2 consecutive high-power/high-bias alarms (independent of `tx_enabled`), and count only real hardware rogue latches toward the >=3 auto-rearm lockout.

5. **Question — EN7523 GPON S1 sleep window (`[STOCK-RE]`, unisolated A/B)**
   - Patch: https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-32-airoha-xpon-en7523-gpon-s1-sleep-window.patch
   - Stock `xpon.ko` writes `GPON_SLEEP_CNT (0x3a8) = 0xffffffff` and sets `BIT(30)` in `GPON_SLEEP_GLB_CFG (0x3a4)` during `prepare_gpon()`. Reference: Cris7015/xr500v-openwrt. We have not yet run an isolated A/B test to prove whether this matters on EN7523.

6. **Question — EN7523 IPv6 FOE stride (`64 B` vs `80 B`)**
   - In `b04cf6cb` (from Zyxel `hw_nat.ko`), EN7523 IPv6 entries are 20 words (80 B: `data@52`, `ib2@56`, `l2@60..79`, full SMAC). On VNPT GW040-NS stock `hw_nat.ko`, `TB_CFG BIT(3)` toggles `64 B` (`0`) vs `80 B` (`1`). Could you confirm whether `airoha_all` expects `TB_CFG BIT(3) = 1` (80 B) for EN7523 IPv6?

No changes touch private data; happy to rebase and split any subset you find useful onto `airoha_all` (GPL-2.0-only, preserving original authors and provenance).

Thanks!
```

---

## 2. `idiazraz/gn630v-alphawrt` — New Targeted Issue (English)

- **Target:** `https://github.com/idiazraz/gn630v-alphawrt/issues/new`
- **Proposed Title:** `GPON/QDMA: offer 4 targeted fixes not yet in kernel-patches/ (950-30, 950-33, 950-35, 950-36)`

### Draft Body
```markdown
Hi @idiazraz,

Thanks for AlphaWRT and for documenting `patches/0022-mt76-no-NPU-RX-for-the-MT7916-on-the-EN7523.patch` — that Wi-Fi RX throughput finding (25-28 Mbit/s with `CONFIG_MT7915_NPU` vs 384/488 Mbit/s on host) is very helpful for other EN7523 + MT7916 boards.

I checked your current `kernel-patches/0001..0029` list and noticed four GPON/QDMA fixes we use on EN7523 (VNPT GW040-NS V1, Linux 6.18.54) that aren't currently in your series (leaving your EPON work in #10 completely untouched):

1. **Class 171 cross-GEM VLAN leak (`950-30`, `[HW]` on Nokia ISAM HGU bridge)**
   - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-30-net-xpon-omci-prevent-class171-cross-gem-vlan-leak.patch
   - Problem: With one shared VEIP (e.g. `0x0a01`) and multiple WAN bridge ports, staging Class 84 and Class 171 in one pass leaks Class 171 VLAN rules onto unrelated GEM ports.
   - Fix: Two-pass staging — install per-port Class 84 when present, fall back to Class 171 only when no Class 84 exists on that path.

2. **EN7523 WAN egress trTCM 1024-byte bucket shift (`950-33`, `[STOCK-RE]` + `[HW]` default-on)**
   - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-33-airoha-eth-en7523-gpon-trtcm-bucket-shift.patch
   - Problem: Byte-mode CBS/PBS buckets on EN7523 `REG_EGRESS_TRTCM_CFG` scale as `1024 << shift` (not `1 << shift`). Raw `__fls(bytes)` programs 32 MiB instead of 32 KiB / 64 KiB.
   - Fix: Use 1024-byte ceiling-shift encoding for EN7523 byte mode.

3. **WAN BQL `min_limit=32 KiB` + OMCI `skip_bql` + shared-ring wake (`950-35`, `[HW]`)**
   - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-35-airoha-eth-en7523-xpon-wan-bql-minimum.patch
   - Problem: On GW040-NS Wi-Fi -> PPPoE -> GPON upload, DQL clamped `tx-7` to `3036` bytes (~130 Mbps UL cap with zero QDMA drops), unlocked OMCI OAM updated the same BQL state, and waking the classifier-chosen QDMA ring didn't always wake `tx-7`.
   - Fix: `netdev_queue_set_dql_min_limit()` to 32 KiB for EN7523 GPON-managed WAN queues, per-descriptor `skip_bql` for OMCI OAM, proper `netif_tx_wake_queue()` on stopped subqueues, and `dma_wmb()` before doorbell.

4. **Per-subqueue BQL TX completion batching (`950-36`, `[HW]`)**
   - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-36-airoha-eth-per-subqueue-tx-completion-batching.patch
   - Fix: 8-slot per-subqueue batch table calling `netdev_tx_completed_queue()` once per subqueue per NAPI poll (with exact 1:1 overflow flush), moving `napi_consume_skb()` outside `q->lock`.
   - Measured (`[HW]` Linux 6.18.54): exact 1:1 completion parity (`281,323 data + 399 OAM = 281,722`), `0` QDMA drops, `0` DMA errors, Wi-Fi upload >300 Mbps (one test reached 349 Mbps UL; note this is CPU/SW offload with `950-35`+`950-36` together).

Note: `950-35` and `950-36` have **not** yet been tested on your `airoha_all` / `6.18.64` rebase (`950-36` is rebased & `[BUILD]`-only on `airoha_gdm_dev` `6.18.68`). Would you be interested in small GPL-2.0 PRs for any of these against `main`?

Thanks again!
```

---

## 3. `Kiwironic/openwrt-en7523#1` — Technical Comment Reply (English)

- **Target:** `https://github.com/Kiwironic/openwrt-en7523/issues/1`
- **Issue:** `Wireless forwarding consumes a significant amount of CPU.`

### Draft Body
```markdown
Sharing a few concrete EN7523 + MT7916 data points that may help narrow down the Wi-Fi CPU load here:

1. **Why EN7523 NPU doesn't give full Ethernet+Wi-Fi HWNAT out of the box (`[STOCK-RE]`)**
   - Consistent with `econet-npu.c` in this repo, stock EN7523 `npu_rv32.bin` only handles MT79xx Wi-Fi RX/BA-reorder offload — it has no Ethernet PPE/HWNAT mailbox path. On EN7523, PPE flow entries are programmed directly by the host CPU (`hw_nat.ko` model).

2. **Watch out for MT7916 NPU-RX regression (`[EXT]`)**
   - On `idiazraz/gn630v-alphawrt` (AN7529CT/EN7523 + MT7916), enabling `CONFIG_MT7915_NPU=y` caused Wi-Fi RX to stall around ~2,300 fps (25-28 Mbit/s mesh link, 46% UDP loss). Keeping RX on the host restored 384/488 Mbit/s while keeping WED on for LAN -> Wi-Fi:
     https://github.com/idiazraz/gn630v-alphawrt/blob/main/patches/0022-mt76-no-NPU-RX-for-the-MT7916-on-the-EN7523.patch
   - Note: your reporter is on EN7562CT + GPY211 2.5G, so verify whether their board exposes WED/WDMA before turning it on.

3. **CPU-side mitigations that helped on EN7523 + MT7916 (`[HW]` on GW040-NS Linux 6.18.54)**
   - **IRQ separation:** `mt7915e` MSI tends to sit on CPU0; pinning `airoha_eth` QDMA IRQs dynamically to CPU1 reduces single-core saturation.
   - **QDMA RX exact-length DMA cache sync:** `Sirherobrine23/airoha_kernel` commit `2071918b43` (Benjamin Larsson) avoids invalidating unused tail bytes on non-coherent ARMv7.
   - **QDMA TX back-pressure & CPU-port shaper:** `Sirherobrine23/airoha_kernel` commits `58c59825` and `09aa9003` (Benjamin Larsson) prevent silent PSE/switch drops.
   - **BQL / TX completion batching (when forwarding over GPON WAN):**
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-35-airoha-eth-en7523-xpon-wan-bql-minimum.patch
     - https://github.com/gianguyen14/gw040ns-openwrt/blob/v1.2.0-gw040ns/overlay/target/linux/airoha/patches-6.18/950-36-airoha-eth-per-subqueue-tx-completion-batching.patch
   - Note: these reduce CPU/lock overhead and starvation, not pure Wi-Fi packet-per-second forwarding cost like hardware WED/PPE would.

4. **Dead link heads-up:** `thienanh95/EN7523_gpon` cited in the README currently returns 404 on GitHub (not public/removed).
```

---

## 4. `ResearcherPT/vnptmodemresearch#25` — Technical Review (Vietnamese)

- **Target:** `https://github.com/ResearcherPT/vnptmodemresearch/pull/25`
- **PR Author:** `@Ming2k8-Coder` (`feat(gw040-ns): add OpenWrt board support (airoha/en7523), DTS, and GPON/MT7570 RE docs`)

### Draft Body
```markdown
Cảm ơn @Ming2k8-Coder và @ResearcherPT đã chia sẻ bộ tài liệu dịch ngược và khung DTS cho VNPT iGate GW040-NS. Mình đang test thực tế trên một máy **GW040-NS V1** chạy Linux `6.18.54` (`v1.2.0-gw040ns`) và đối chiếu thấy có một số điểm khác biệt phần cứng rất đáng lưu ý giữa PR #25 và máy V1 thực tế (có thể do **khác revision phần cứng** hoặc thông tin suy luận từ `led.conf`/cmdline chưa verify runtime):

### 1. Sơ đồ phân vùng SPI-NAND & bảo vệ dual-slot (`[HW]` trên máy V1 128 MiB)
- Trong `openwrt-gw040-ns/openwrt-target/dts/en7523-vnpt-gw040ns.dts` của PR #25 đang gộp thành **4 phân vùng** (`bootloader`, `romfile`, `firmware` `0x000c0000..0x07dc0000`, `reservearea` tại `0x07dc0000` 2.25 MiB).
- Trên máy GW040-NS V1 mình kiểm tra (`Winbond 128 MiB, block 128 KiB, page 2048, OOB 96`), layout dual-slot gốc thực tế gồm **Slot A (`tclinux`)**, **Slot B (`tclinux_slave` 30 MiB)**, `reservearea` (`0x06dc0000`, 2 MiB, **phải để `read-only`** để giữ EEPROM MT7916 và calibration quang), và byte **`bootflag` nằm trong eraseblock 128 KiB riêng tại `0x06fc0000`** (16 MiB cuối `0x07000000..0x08000000` là vùng BMT pool gốc của EcoNet — **không nên ghi đè!**).
- Lưu ý quan trọng khi boot từ Slot B (`bootflag=1`): U-Boot gốc tự chèn `root=/dev/mtdblock6` vào `bootargs`. Nếu không dùng `CONFIG_CMDLINE_EXTEND=y` với `CONFIG_CMDLINE="root= rootfstype=squashfs,jffs2"` thì kernel có thể panic vì mount sai rootfs.
- Gợi ý: nên đối chiếu `/proc/mtd` thực tế của từng revision trước khi cho phép `sysupgrade` ghi vào vùng `firmware` gộp, tránh vô tình ghi đè `reservearea`, `bootflag` hoặc BMT pool.

### 2. GPIO `TX_DISABLE`, nút bấm & LED (`[HW]` trên máy V1 vs PR #25)
- PR #25 đang khai báo:
  - `gpon-tx-disable` = `gpio1[6]` (GPIO 38) dùng `gpio-hog` `output-high`.
  - `wps` = `gpio0` pin `9`; `led_los` = `gpio0` pin `3`; `led_lan` = `gpio0` pin `12`.
- Trên máy GW040-NS V1 mình đã verify trực tiếp lúc boot:
  - **Optical `TX_DISABLE` = GPIO 16** (`GPIO_ACTIVE_HIGH`). Nếu dùng `pinctrl` nhóm `pon`, cần loại pin 28 (GPIO 16) khỏi `pon_pins` để tránh xung đột `-EINVAL` khi driver xPON PHY gọi `devm_gpiod_get("tx-disable")` (`202-29-pinctrl-airoha-exclude-TX-disable-pad-from-EN7523-pon-group.patch`). Nếu giữ `gpio-hog` trên chân `TX_DISABLE` thì driver quang sẽ không điều khiển được chân đó.
  - **LED (`GPIO_ACTIVE_LOW`):** Power = GPIO `27`, Internet = GPIO `1`, LOS (đỏ) = GPIO `6`, PON = GPIO `10`; Wi-Fi 2.4G/5G điều khiển bởi `mt76`.
  - **Nút bấm (`GPIO_ACTIVE_LOW`):** Reset = GPIO `0`, WPS = GPIO `11`, Wi-Fi = GPIO `26` (`KEY_RFKILL`).
- **Khác biệt có thể do revision bo mạch:** rất đáng ghi chú rõ `"chưa xác nhận trên mọi revision"` hoặc tách theo revision (V1/V2...) sau khi kiểm tra log UART + `gpio` thực tế.

### 3. Optical frontend: **EN7571** thay vì MT7570 (`[HW]` trên máy V1)
- PR #25 đặt tên tài liệu `MT7570`, nhưng trên máy GW040-NS V1 mình probe trên SIF I2C (`0x1fbf8000`, địa chỉ `0x70`) thì chip trả về **Airoha EN7571** (`rev 2, KT1, DDMI1`), với blob calibration BoB 512 byte little-endian tại `reservearea + 0x140477` (`magic 0x07050701`).
- Không khẳng định mọi lô GW040-NS đều giống nhau, nhưng nếu ghi rõ `EN7571` đã quan sát trên V1 (và kiểm tra ID I2C `0x70` trước khi nạp init sequence) sẽ an toàn hơn về mặt quang học.

### 4. MT7916 EEPROM & `nvmem-cells`
- Cách đọc MT7916 EEPROM từ `reservearea + 0x4c000` (4096 byte) trong `11-mt76-caldata` khớp hoàn toàn với máy V1 của mình `[HW]`.
- Trên OpenWrt mới hơn (`6.18.68`), có thể khai báo qua `nvmem-cells` (`[BUILD]`-only, **chưa test runtime trên `6.18.68`**) thay vì script hotplug `caldata_extract`.

### 5. Về `image/gw040ns.mk` và rủi ro mất cấu hình NAND
- Hiện `image/gw040ns.mk` trong PR chưa đóng gói header `HDR2` (256 byte, inverted IEEE CRC32) bắt buộc cho U-Boot gốc. Công cụ C độc lập `mkvnpt-hdr2` đang được gửi lên upstream tại https://github.com/openwrt/firmware-utils/pull/104 (host-verified; đường TFTP recovery bằng ảnh tạo bởi `mkvnpt-hdr2` chưa test phần cứng).
- Một lưu ý thêm về độ tin cậy trên Winbond SPI-NAND: khi mất điện đột ngột, JFFS2 trên `mtd6` có thể gặp lỗi `error -74` (`-EBADMSG` trên OOB). Nên kiểm tra backport bản vá `029-13` (`spi: airoha: buffer must be 0xff-ed before writing`) trên kernel `6.18` và cân nhắc cơ chế fallback `ramoverlay` không xóa dữ liệu người dùng.

Rất sẵn lòng đối chiếu thêm nếu bạn có log `/proc/mtd`, `dmesg` của revision khác! (Mình đã phân tách rõ phần nào `[HW]` trên Linux `6.18.54`, phần nào `[BUILD]` trên `6.18.68`, và không đính kèm serial/MAC cá nhân.)
```
