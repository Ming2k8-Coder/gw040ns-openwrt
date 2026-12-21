# OpenWrt cho VNPT iGate GW040-NS (V1 — Airoha/EcoNet EN7523)

**Ngôn ngữ:** **Tiếng Việt** | [English](README.en.md)

[![Latest Release](https://img.shields.io/github/v/release/gianguyen14/gw040ns-openwrt?label=Latest%20Stable)](https://github.com/gianguyen14/gw040ns-openwrt/releases/latest)
[![Kernel](https://img.shields.io/badge/Linux-6.18.54-blue)](https://github.com/gianguyen14/gw040ns-openwrt)
[![Platform](https://img.shields.io/badge/SoC-Airoha%20EN7523-informational)](docs/hardware-and-flash.md)

Firmware **OpenWrt (Linux 6.18.54)** hoàn chỉnh, tối ưu hiệu năng và kiểm chứng trên phần cứng thật cho GPON ONT Wi-Fi 6 **VNPT iGate GW040-NS (V1)** (SoC Airoha/EcoNet EN7523, MT7916 AX3000 DBDC Wi-Fi 6, MT7530 4× GbE DSA, EN7571 BoB quang tích hợp).

> [!IMPORTANT]
> **Bản phát hành chính thức mới nhất: [`v1.2.0-gw040ns`](https://github.com/gianguyen14/gw040ns-openwrt/releases/tag/v1.2.0-gw040ns) (Latest Stable — commit `a97b29a`)**
> - **Đã xác minh trên phần cứng thật GW040-NS (`gw040ns-validate`: `PASS=9, WARN=0, FAIL=0`)**: GPON O5 ổn định, OMCI `generic` hoạt động, 0 cảnh báo quang học (BOSA alarms = 0), khớp 1:1 QDMA TX enqueue/completion, 0 QDMA/DMA drops, đủ 8 WAN TX BQL subqueues (`limit_min = 32768`), SMP IRQ affinity hoạt động, RAM khả dụng khỏe, và toàn bộ bảng phân vùng dual-slot MTD gốc nguyên vẹn.
> - **`v1.3.0-exp3-gw040ns` (prerelease thử nghiệm, thay `exp2`)**: tăng tốc phần cứng PPE do host lập trình, **chỉ chiều LAN→GPON** (patch `950-40`). **Chưa kiểm chứng trên phần cứng**, luôn **TẮT sau mỗi lần khởi động** (bật tay bằng `gw040ns-accel enable`). `exp3` dựa trên reverse-engineering `hw_nat.ko` gốc từ MTD dump (xác nhận entry 64 byte, `TB_CFG` BIT(3)=0, 512 SRAM entry, không áp dụng b04cf6cb). Cổng fail-closed được gia cố: lần khởi động engine đầu tiên cũng phải qua bước xoá + đọc lại, đọc lại lần hai sau 20 ms, tự kiểm tra cổng SRAM; nếu không kiểm chứng được thì khoá engine ở trạng thái TẮT (như `v1.2.0`). Thêm đặc tả và test vector cho QEMU digital twin. Xem [docs/en7523-hw-acceleration.md](docs/en7523-hw-acceleration.md), [docs/en7523-hw-nat-re.md](docs/en7523-hw-nat-re.md), [docs/en7523-ppe-twin-spec.md](docs/en7523-ppe-twin-spec.md).
> - **Kiến trúc Dual-Slot A/B an toàn**: Giữ nguyên 100% U-Boot gốc (`mtd0`), `romfile`, dữ liệu hiệu chuẩn Wi-Fi/quang (`reservearea`) và Firmware gốc VNPT tại **Slot A (`tclinux`)** ở chế độ `read-only`. OpenWrt chỉ ghi vào **Slot B (`tclinux_slave`, 30 MiB)** theo định dạng **`HDR2` + FIT** chuẩn U-Boot gốc và quay về FW gốc bằng 1 lệnh (`gw040ns-bootflag stock`).

---

## 1. Tải Firmware Mới Nhất (`v1.2.0-gw040ns`)

| Tệp | Mô tả | SHA-256 |
|---|---|---|
| **[openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin)** | Ảnh chính (~14.75 MiB, định dạng `HDR2`+FIT) cài vào **Slot B** và dùng cho `sysupgrade` qua LuCI/SSH | `fe10e4dc611a739e649856250340f99f4f61a268afac1674c9e7939b498f97d2` |
| [gw040ns-v1.2.0-patches-6.18.tar.gz](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-v1.2.0-patches-6.18.tar.gz) | Toàn bộ chuỗi patch kernel `6.18.54` (`950-01`..`950-39`) | `09a01034b87da437b83bd9e8d30a3abb43d2ae67450074d26fd044bba388e103` |
| [v1.2.0-optimization-report.md](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/v1.2.0-optimization-report.md) | Báo cáo kỹ thuật & ma trận khả năng phần cứng `v1.2.0` | `e819f6c034c6e0b0f849b8ed7936c3bb1bbb7b29e91fbf82efc634f817f74431` |
| [gw040ns-validate-v1.2.0.sh](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-validate-v1.2.0.sh) | Script kiểm chứng phần cứng 1 lệnh (cũng đã cài sẵn tại `/usr/sbin/gw040ns-validate`) | `89811323b5801f687d4faa304d2b6675e1ea4bb82806262256b43a01289c271d` |
| [SHA256SUMS](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/SHA256SUMS) | Danh sách mã kiểm tra toàn bộ artifacts | — |

Tất cả các bản phát hành trước và ảnh chẩn đoán RAM-boot (`initramfs-kernel.bin`) có tại trang **[GitHub Releases](https://github.com/gianguyen14/gw040ns-openwrt/releases)**.

---

## 2. Thông số Phần cứng & Tính năng Hỗ trợ

| Thành phần | Phần cứng GW040-NS | Trạng thái trong OpenWrt `v1.2.0` |
|---|---|---|
| **SoC** | Airoha / EcoNet **EN7523** (Dual-Core Cortex-A53 chạy ARMv7 32-bit) | Hoạt động đầy đủ + cảm biến nhiệt chỉ-đọc (`thermal_zone0`) |
| **RAM** | **512 MiB** DDR3 (~480 MiB khả dụng) | Tối ưu sysctl (`nf_conntrack_max=32768`, `4 MiB` buffers) |
| **Flash** | **128 MiB** SPI-NAND (On-Die ECC, DMA tốc độ đầy đủ) | Dual-Slot A/B: 7 phân vùng gốc `read-only`, Slot B `30 MiB` (~15.25 MiB `/overlay`) |
| **Switch LAN** | MediaTek **MT7530** (MMIO DSA, `lan1..lan4` GbE) | Chuyển mạch LAN-to-LAN bằng phần cứng (FDB/VLAN/MDB offload) |
| **Wi-Fi 6** | MediaTek **MT7916** DBDC AX3000 (2.4 GHz + 5 GHz, PCIe) | Driver `mt7915e` (`mt76`), đọc đúng RF EEPROM nhà máy (`+0x4c000`) |
| **Quang GPON** | **EN7571** BoB (I2C `0x70`, calibration `+0x140477`) + xPON MAC/PHY | **O5 + OMCI `generic` + PPPoE IPv4/IPv6** + đầy đủ bảo vệ quang R10/rogue-ONU |
| **Đèn LED & Nút** | 4 GPIO LEDs (`Power`, `PON`, `LOS`, `Internet`) + 2 MT7916 Wi-Fi LEDs + 3 nút (`Reset`, `WPS`, `Wi-Fi`) | Hoạt động đầy đủ qua `gw040ns-gpon-guard` & `mt76-phy0`/`mt76-phy1` |
| **Gói tích hợp** | `luci-ssl`, `omci-agent`, `luci-app-omci`, `wpad-openssl` (PPSK), `prplmesh`, `usteer`, `mwan3`, `bridger`, `ethtool`, `iperf3`, `tcpdump-mini`, `i2c-tools` | Sẵn sàng sử dụng ngay sau khi flash |

---

## 3. Điểm Nổi bật Kỹ thuật (`v1.0.x` → `v1.2.0`)

### 3.1. An toàn Quang học, Boot & Dữ liệu (Bắt buộc)
- **Bảo vệ phân vùng gốc & Dual-Slot**: 7 phân vùng gốc (`bootloader`, `romfile`, `tclinux`, `config`, `userdata`, `safedata`, `reservearea`) bị khóa `read-only` cứng trong DTB; `bootflag` tách thành đúng **1 eraseblock 128 KiB cô lập (`0x06fc0000`)**.
- **An toàn quang học R9/R10 fail-closed**: Giữ laser tắt (TX dark) khi chưa có calibration EN7571 hợp lệ hoặc chưa cấu hình GPON Serial; kiểm tra lỗi I2C, giới hạn rogue clear, tự khóa TX khi cảnh báo công suất/dòng bias cao, tắt laser sạch khi shutdown/reboot.
- **Kích hoạt O5 an toàn lúc khởi động (`START=99`)**: Tham số kernel `en7523_allow_ext_preamble` mặc định là `0` (quyền `0600`); dịch vụ `/etc/init.d/gw040ns-gpon` chỉ mở sau khi LAN/SSH/LuCI đã lên, EN7571 báo `ready=1 tx_fault=0`, có Serial hợp lệ và được bảo vệ bằng **crash-sentinel 15 giây**.
- **Bảo vệ cấu hình khi mất điện đột ngột (`81_gw040ns_overlay_guard`)**: Nếu JFFS2 gặp lỗi I/O sau mất điện đột ngột, tự động chuyển sang `ramoverlay` tạm để bạn vẫn truy cập được SSH/LuCI cứu hộ — **tuyệt đối không tự ý xóa `/overlay` hay cấu hình người dùng**.
- **Chống deadlock Hardware Flowtable (`950-31`)**: Từ chối `TC_SETUP_BLOCK`/`TC_SETUP_FT` (`-EOPNOTSUPP`) trên `eth1` (GPON WAN), giữ mặc định `flow_offloading=1` + `flow_offloading_hw=0`.

### 3.2. Tối ưu Hiệu năng Dataplane (`v1.1.2` → `v1.2.0`)
| Patch | Chức năng | Mức độ xác minh |
|---|---|---|
| `950-32` | Khởi tạo GPON S1 Sleep Window (`GPON_SLEEP_CNT=0xffffffff`, `GPON_SLEEP_GLB_CFG BIT(30)`) khớp firmware gốc | Xác minh phần cứng |
| `950-33` | Sửa đơn vị token bucket shift của EN7523 WAN egress trTCM (`1024 << shift`: `CBS=5`, `PBS=6`) | Xác minh phần cứng |
| `950-34` | Xuất chỉ-đọc 6 thanh ghi QDMA congestion & PSE buffer (`0x10a0..0x10ac`, `0x1028`, `0x10d0`) qua `ethtool -S eth1` | Xác minh phần cứng |
| `950-35` | Đặt BQL `min_limit=32768` trên toàn bộ TX subqueues của GPON WAN, cô lập OMCI `skip_bql`, sửa `airoha_qdma_wake_netdev_txqs()` (không bypass `STACK_XOFF`), thêm `dma_wmb()` và 11 diagnostic counters ARMv7-safe | Xác minh phần cứng (`v1.1.3-exp1`, `v1.2.0`) |
| `950-36` | Gom `netdev_tx_completed_queue()` theo từng Linux TX subqueue mỗi NAPI poll + đưa `napi_consume_skb()` ra ngoài `q->lock` | Xác minh phần cứng + C unit test |
| `950-37` | Bộ phân loại dịch vụ GPON **RCU O(1) indexed** (`vid_map[0..4095]` + compact slow-path + locked OOM fallback), bỏ `spin_lock_bh` + quét tuyến tính 256 slot mỗi gói TX | C equivalence test + phần cứng (`v1.2.0`) |
| `950-38` | Chuyển 25 hot-path TX counters sang **per-CPU `u64_stats_sync`** (loại bỏ contention `atomic64_t` trên ARMv7 32-bit) | Static audit + phần cứng (`v1.2.0`) |
| `950-39` | `dma_sync_single_for_cpu(..., len, dir)` đúng độ dài gói thực nhận trên QDMA RX (giảm ~90% cache invalidation thừa cho TCP ACK/gói nhỏ) | Source audit + phần cứng (`v1.2.0`) |
| SMP/Sysctl | Gán động IRQ `airoha_eth.0`/`airoha_eth.4` → CPU1 (tách khỏi Wi-Fi `mt7915e` trên CPU0) + `99-gw040ns-net.conf` | Xác minh phần cứng (`v1.2.0`) |

---

## 4. Thiết lập Nhanh Sau khi Cài OpenWrt (GPON + PPPoE VNPT)

1. **Đặt GPON Serial Number** của chính modem (in trên tem mặt đáy, định dạng `VNPTxxxxxxxx`) và giữ OLT profile là `generic`:
   ```sh
   uci set omci.main.serial='VNPTxxxxxxxx'
   uci set omci.main.vendor_id='VNPT'
   uci set omci.main.olt_profile='generic'
   uci set omci.main.olt_profile_force='unspecified'
   uci set omci.main.hardware_version='GW040-NS'
   uci set omci.main.software_version_0='G040E5VN0T0203'
   uci set omci.main.software_version_1='G040E5VN0T0203'
   uci set omci.main.equipment_id='GW040-NS'
   uci commit omci
   omcictl apply
   /etc/init.d/gw040ns-gpon restart
   ```
2. **Kiểm tra trạng thái GPON O5 & VLAN do OLT cấp phát**:
   ```sh
   omcictl status | grep -E 'state|agent-operational|olt-profile|bosa-alarms'
   dmesg | grep -E 'OMCI Class 171|GEM port' | tail -n 20
   ```
   *(Trên OLT VNPT Nokia ISAM đã kiểm chứng, Class 171 ánh xạ Internet `VLAN 11 → PON VLAN 226 (GEM 257)` nên thiết bị WAN của OpenWrt là **`eth1.226`**; nếu OLT khu vực bạn cấp PON VLAN khác, thay số `226` tương ứng).*
3. **Cấu hình PPPoE WAN trên `eth1.226`** (MTU `1500` trên VLAN → `pppoe-wan` tự đạt `MTU 1492`):
   ```sh
   uci set network.wan=interface
   uci set network.wan.proto='pppoe'
   uci set network.wan.device='eth1.226'
   uci set network.wan.username='YOUR_PPPOE_USER'
   uci set network.wan.password='YOUR_PPPOE_PASS'
   uci set network.wan.ipv6='auto'
   uci commit network
   /etc/init.d/network reload
   ```
4. **Chạy kiểm chứng toàn diện 1 lệnh**:
   ```sh
   gw040ns-validate
   ```
   Kết quả chuẩn sẽ báo `PASS=9, WARN=0, FAIL=0`.

---

## 5. Tài liệu Kỹ thuật Chi tiết

| Tài liệu | Nội dung |
|---|---|
| [docs/hardware-and-flash.md](docs/hardware-and-flash.md) | Sơ đồ phần cứng EN7523/EN7571/MT7916, bảng phân vùng 128 MiB SPI-NAND, offset calibration, bảng GPIO/LED & switch MT7530 |
| [docs/bootloader-and-recovery.md](docs/bootloader-and-recovery.md) | U-Boot gốc (`G040E500000003`), định dạng `HDR2`+FIT, giới hạn RAM `21.97 MiB`, cứu hộ OpenWrt Failsafe (**LAN 1**) & `81_gw040ns_overlay_guard` |
| [docs/installation-and-rollback.md](docs/installation-and-rollback.md) | Hướng dẫn sao lưu 12 MTD, cài đặt lần đầu vào Slot B, `sysupgrade`, quay về FW gốc bằng `gw040ns-bootflag stock` & phục hồi Failsafe |
| [docs/gpon-omci-and-patches.md](docs/gpon-omci-and-patches.md) | Toàn bộ kiến trúc stack GPON/OMCI, danh mục chuỗi patch `950-01`..`950-39`, giải mã VLAN Class 171 và trạng thái đèn LED |
| [docs/v1.2.0-optimization-report.md](docs/v1.2.0-optimization-report.md) | Báo cáo tối ưu hóa `v1.2.0`, ma trận khả năng tăng tốc phần cứng (PPE, TX CSUM/SG/TSO, BQL, RCU, Per-CPU, WED, DSA) & hướng dẫn SQM tùy chọn |
| [docs/en7523-hw-acceleration.md](docs/en7523-hw-acceleration.md) | `v1.3.0`: dịch ngược kiến trúc NPU/PPE/WED của EN7523 từ firmware gốc, bố cục entry FOE + metadata GEM/T-CONT, ma trận khả năng, `gw040ns-accel` (bật/tắt/kiểm chứng), LuCI và cách quay lui |
| [docs/mesh-multiwan-ppsk.md](docs/mesh-multiwan-ppsk.md) | Cấu hình EasyMesh (`prplmesh`), Roaming (`usteer`), PPSK (`wpad-openssl`), Multi-WAN (`gw040ns-wanport` + `mwan3`) và `bridger` |
| [docs/R10-INDEPENDENT-AUDIT.md](docs/R10-INDEPENDENT-AUDIT.md) | Báo cáo kiểm toán độc lập an toàn quang học & boot R10 |

---

## 6. Tự Biên dịch từ Mã nguồn (Reproducible Build)

Yêu cầu máy Linux (Debian/Ubuntu) đã cài bộ công cụ biên dịch OpenWrt (`build-essential`, `git`, `python3`, `device-tree-compiler`, `swig`, `unzip`, `zstd`, `libncurses-dev`, `gawk`, `file`, `rsync`).

```bash
git clone https://github.com/gianguyen14/gw040ns-openwrt.git
cd gw040ns-openwrt

# 1. Clone OpenWrt đúng commit gốc, cập nhật feeds và áp toàn bộ overlay + config
./scripts/apply-overlay.sh

# 2. Biên dịch sạch và tự động kiểm định ảnh HDR2+FIT
./scripts/build.sh
```

Kiểm định offline bất kỳ ảnh `sysupgrade.bin` nào trước khi flash:
```bash
python3 ./scripts/verify-hdr2-fit.py releases/gw040-ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin
```

---

## 7. Ghi nhận & Tham khảo Cộng đồng

Dự án kế thừa và tổng hợp nghiên cứu từ cộng đồng OpenWrt Airoha/EN7523:
- [realldz/econet-42x6-openwrt](https://github.com/realldz/econet-42x6-openwrt) — Nền tảng EN7523 kernel 6.18, xPON/OMCI stack, `omci-agent` & `luci-app-omci`.
- [Sirherobrine23/airoha_kernel](https://github.com/Sirherobrine23/airoha_kernel) & [Cris7015/xr500v-openwrt](https://github.com/Cris7015/xr500v-openwrt) — Tham chiếu thanh ghi GPON/QDMA/S1 sleep trên họ SoC EcoNet/Airoha.
- [ResearcherPT/openwrt-gw040ns](https://github.com/ResearcherPT/openwrt-gw040ns) & [ResearcherPT/vnptmodemresearch](https://github.com/ResearcherPT/vnptmodemresearch) — Nghiên cứu phần cứng, `reservearea` và nền tảng GW040-NS.
- [idiazraz/alphawrt-gn630e](https://github.com/idiazraz/alphawrt-gn630e) & [idiazraz/gn630v-alphawrt](https://github.com/idiazraz/gn630v-alphawrt) — Các bản vá an toàn quang EN7571, O3–O5, OMCC encryption & RX ring.
- [Ming2k8-Coder/GW040-NS_openwrt](https://github.com/Ming2k8-Coder/GW040-NS_openwrt) — Nghiên cứu cộng đồng GW040-NS.
