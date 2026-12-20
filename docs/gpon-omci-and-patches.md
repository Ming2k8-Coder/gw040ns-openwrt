# Stack GPON / OMCI, An toàn Quang, Chuỗi Patch (`950-01`..`950-39`) & Giải mã VLAN

Tài liệu này mô tả đầy đủ kiến trúc stack GPON/OMCI thuần OpenWrt (Linux 6.18.54) trên **VNPT iGate GW040-NS (V1 — EN7523 + EN7571)** ở bản phát hành chính thức **`v1.2.0-gw040ns`**.

---

## 1. Kiến trúc Stack GPON / OMCI Thuần OpenWrt

Bản build biên dịch đầy đủ 7 module kernel quang/xPON cùng dịch vụ userspace:

| Tầng | Thành phần | Chức năng |
|---|---|---|
| **BoB / Laser Frontend** | `optical_frontend.ko`, `airoha_lddla.ko` | Điều khiển EN7571 LDD/LA (I2C `0x70`), nạp calibration 512 B từ `reservearea + 0x140477`, cảm biến DDMI (`hwmon`), khóa TX fail-closed |
| **xPON Digital PHY** | `phy-airoha-xpon.ko` | Khởi tạo PMA/SCU/K-band EN7523, cổng runtime `en7523_allow_ext_preamble` (`0600`) cho thanh ghi `0x0408`, đếm BIP/BER, cổng TX tập trung |
| **xPON MAC / GTC / OMCI** | `xpon.ko`, `airoha-xpon.ko`, `xpon-oam.ko`, `omci.ko` | Máy trạng thái G.984 O1–O7, PLOAM, AES/OMCC, T-CONT/GEM, phân loại dịch vụ, giải mã OMCI Class 171/84 & OLT profile `generic` |
| **Ethernet / QDMA1 WAN** | `airoha_eth.ko` (`eth1` — GDM2) | Đường dữ liệu WAN GPON trên QDMA1, BQL 32 KiB, TX completion batching, RCU O(1) classifier, per-CPU counters, RX exact-len DMA sync |
| **Userspace** | `omci-agent`, `omcictl`, `luci-app-omci`, `gw040ns-gpon`, `gw040ns-gpon-guard`, `gw040ns-validate` | Quản lý cấu hình UCI `/etc/config/omci`, kích hoạt O5 an toàn lúc khởi động (`START=99`), giám sát LED & kiểm chứng phần cứng 1 lệnh |

---

## 2. Danh mục Đầy đủ Chuỗi Patch Kernel (`950-01`..`950-39`)

### 2.1. Nền tảng PHY / SCU / PMA EN7523 (`950-01`..`950-11`, `950-20`..`950-25`)
| Patch | Nội dung chính |
|---|---|
| `950-01` | Đồng bộ reset clock domain SCU cho EN7523 xPON |
| `950-02`..`950-03`, `950-08` | Chắn các thanh ghi PHY chưa giải mã trên EN7523 (`ext_preamble`, `fec_status`, `trans_status`/LOS) ở giai đoạn mang lên ban đầu |
| `950-04`..`950-07`, `950-10`..`950-11` | Hỗ trợ chẩn đoán khởi tạo, guard hủy `restart_work`, giám sát IRQ/GTC, gỡ hook kênh cũ trên `airoha_eth` |
| `950-09` | Hoàn thiện khởi tạo PMA/SCU K-band cho EN7523 xPON PHY |
| `950-20`..`950-21` | Khớp trình tự khởi tạo PMA EN7523 với hành vi phần cứng GW040-NS & loại bỏ log thừa |
| `950-22` | **Cổng runtime `en7523_allow_ext_preamble`** (mặc định `false`, quyền `0600`) cho thanh ghi GPON `0x0408` (cần cho bước ranging O3→O4 trên OLT Nokia/VNPT), có đồng bộ vòng đời PHY & log xác minh readback |
| `950-23`..`950-25` | Chẩn đoán SCU `CTRL0`/`CTRL1`, hàng đợi O3 Assign/Ranging, và chấp nhận giá trị thanh ghi `CTRL0` chưa hiện thực (`0xdeadbeef`) trên EN7523 để mở khóa đường ghi `0x0408` khi được bật chủ động |

### 2.2. An toàn Quang học R2 / R10 & Tương thích OLT (`950-12`..`950-19`, `950-26`..`950-28`)
| Patch | Nội dung chính |
|---|---|
| `950-12` | **Fail-closed O7 & cổng calibration BoB (R2)**: Giữ O7/ngắt laser vô thời hạn nếu chưa có GPON Serial hợp lệ hoặc `calibrated != 1`; chống spam OLT khi bị `Deactivate_ONU-ID` lặp lại |
| `950-13` | **Tương thích O3→O5 & chống latch-off EN7571**: Nạp sớm ONU-ID, chấp nhận `Request_Password` ở O4/O5, gửi 3× ACK trước `Assign_Alloc-ID`, giữ trạng thái arming EN7571 đúng giữa O2↔O5, watchdog lùi mũ `120s..960s` |
| `950-14` | Tăng QDMA RX ring (`Ring 0: 512→1024`, `Ring 4: 16→128`), đệm 20 byte `ONU2-G Equipment ID`, bật đủ `OMCI_ONU2G_CONNECTIVITY_CAPABILITY = 0x007f` |
| `950-15`..`950-19` | **Bộ bảo vệ quang R10** (xem [R10-INDEPENDENT-AUDIT.md](R10-INDEPENDENT-AUDIT.md)): kiểm tra lỗi I2C & shutdown EN7571, cổng TX tập trung tại PHY, không bao giờ giả lập thành công OMCI cho ME không hỗ trợ, hạch toán & khóa rogue-ONU, sửa DDMI/O7/EqD/GEM |
| `950-26`..`950-28` | Sửa lỗi `ENOSPC` giới hạn số dịch vụ OMCI, miễn trừ kiểm tra dịch vụ cho kênh OMCC, hỗ trợ mã hóa OMCC, khóa đồng bộ PLOAM TX và **bật đếm BIP/BER phần cứng trên EN7523** (`0x1faf0234`/`0x1faf024c`) cho báo cáo REI |

### 2.3. Data Plane Ethernet, Giải mã Class 171 & Chống Deadlock (`950-29`..`950-31`)
| Patch | Nội dung chính |
|---|---|
| `950-29` | Tắt HW GRO (LRO) mặc định trên QDMA1 EN7523 (tránh `-EBUSY` khi mở `eth1`), bổ sung thống kê dataplane xPON vào `ethtool -S eth1`, giải mã quy tắc **OMCI Class 171** (Extended VLAN Tagging Operation) |
| `950-30` | Ngăn rò rỉ ánh xạ VLAN giữa các GEM port khác nhau khi xử lý quy tắc Class 171 |
| `950-31` | Từ chối `TC_SETUP_BLOCK` / `TC_SETUP_FT` (`-EOPNOTSUPP`) trên `eth1` (GPON WAN) để chặn triệt để deadlock `nft` ở trạng thái D-state khi bật hardware flowtable, đồng thời giảm log trùng trên đường cài dịch vụ |

### 2.4. Tối ưu Hiệu năng Upload & Dataplane (`950-32`..`950-39` — `v1.1.2` → `v1.2.0`)
| Patch | Nội dung chính |
|---|---|
| `950-32` | Khởi tạo **GPON S1 Sleep Window** (`0x3a8 = 0xffffffff`, `0x3a4 |= BIT(30)`) khớp firmware gốc |
| `950-33` | Sửa đơn vị bucket shift của **EN7523 WAN egress trTCM** (`1024 << shift`: `CBS=5`, `PBS=6`) |
| `950-34` | Xuất chỉ-đọc 6 thanh ghi QDMA congestion & PSE buffer (`0x10a0..0x10ac`, `0x1028`, `0x10d0`) qua `ethtool -S eth1` |
| `950-35` | **WAN BQL Minimum 32 KiB**: Cấp `limit_min = 32768` trên toàn bộ 8 TX subqueues của GPON WAN (khắc phục hiện tượng DQL hội tụ về `3036 B` làm nghẽn upload Wi-Fi ở ~130 Mbps); thêm cờ `skip_bql` trên descriptor để cô lập hoàn toàn OMCI OAM khỏi BQL; sửa `airoha_qdma_wake_netdev_txqs()` chỉ mở `DRV_XOFF` (không bypass `STACK_XOFF`); thêm `dma_wmb()` trước doorbell và 11 counters an toàn trên ARMv7 32-bit |
| `950-36` | **Per-Subqueue TX Completion Batching**: Gom `netdev_tx_completed_queue()` một lần cho mỗi Linux TX subqueue trong mỗi lượt NAPI poll (bảng 8 slot có flush 1:1 khi tràn) và đưa `napi_consume_skb()` ra ngoài `q->lock` |
| `950-37` | **RCU O(1) GPON Service Classifier**: Thay `spin_lock_bh(&xpon_service_lock)` + quét tuyến tính 256 slot mỗi gói TX bằng bảng RCU bất biến tra trực tiếp `vid_map[0..4095]` + compact active slow-path + fallback có khóa khi OOM |
| `950-38` | **Per-CPU Lockless xPON Stats**: Chuyển 25 bộ đếm TX đơn điệu sang `devm_netdev_alloc_pcpu_stats()` (`u64_stats_sync`), loại bỏ tranh chấp `atomic64_t` (`ldrexd`/`strexd`) trên ARMv7 32-bit; chỉ ghi `tx_last_gem/tcont/queue` khi thay đổi |
| `950-39` | **Exact-Length QDMA RX DMA Sync**: Kiểm tra độ dài `len` hợp lệ trước khi gọi `dma_sync_single_for_cpu(dev, addr, len, dir)` thay vì invalidate trọn bộ đệm RX (~1728 B), giảm ~90% thao tác cache không cần thiết trên gói nhỏ/TCP ACK |

Chi tiết ma trận khả năng phần cứng (PPE, TX CSUM/SG/TSO, WED, DSA, SQM) xem tại [v1.2.0-optimization-report.md](v1.2.0-optimization-report.md).

---

## 3. Kích hoạt O5 An toàn lúc Khởi động (`gw040ns-gpon` & `gw040ns-gpon-guard`)

Để đảm bảo modem **không bao giờ rơi vào vòng lặp treo boot** nếu đường quang hoặc thanh ghi PHY gặp bất thường:

1. **Mặc định trong kernel**: `en7523_allow_ext_preamble = N` (quyền `0600` chỉ `root`), nên khi kernel boot lên, LAN, Wi-Fi, DHCP, SSH và LuCI luôn lên trước hoàn toàn độc lập.
2. **Dịch vụ trễ (`START=99`)**: `/etc/init.d/gw040ns-gpon` khởi chạy `/usr/sbin/gw040ns-gpon-guard` sau khi hệ thống đã sẵn sàng.
3. **Chuỗi kiểm tra trước khi bật `0x0408`**:
   - Nếu đang chạy trên RAM overlay tạm (`/tmp/.gw040ns-overlay-fallback`), hoặc có cờ thủ công `/etc/gw040ns-gpon-safe-mode`, hoặc còn tồn tại tệp **crash-sentinel** `/etc/gw040ns-gpon-pending` từ lần boot bị treo trước → **vào GPON Safe Mode**, giữ `0x0408` tắt.
   - Đợi tối đa 20 giây để EN7571 báo `ready: 1` và `tx_fault=0` tại `/sys/kernel/debug/0-0070/diag`.
   - Kiểm tra đã có GPON Serial hợp lệ (khác rỗng và khác `000000000000`).
   - Ghi `/etc/gw040ns-gpon-pending` + `sync`, bật `en7523_allow_ext_preamble=1`, đợi 15 giây ổn định rồi mới xóa sentinel. Nếu dừng dịch vụ sạch (`stop_service`), sentinel cũng được dọn sạch để tránh báo động giả.
4. **Cân bằng IRQ động (SMP)**: `gw040ns-gpon-guard` tự tra số IRQ thực tế của `airoha_eth.0` và `airoha_eth.4` từ `/proc/interrupts` và gán sang **CPU1** (`smp_affinity = 2`), tách khỏi Wi-Fi `mt7915e` trên **CPU0**.

### Giải thích Trạng thái Đèn LED (`gw040ns-gpon-guard`)

| Đèn LED | Sysfs / GPIO | Trạng thái & Ý nghĩa |
|---|---|---|
| **Power** (Xanh) | `green:power` (GPIO 27) | **Sáng tĩnh**: Bình thường. **Nhấp nháy chậm (`500ms`)**: Đang ở GPON Safe Mode (chưa có Serial, lỗi EN7571, còn crash-sentinel, hoặc chạy RAM overlay). |
| **PON** (Xanh) | `green:pon` (GPIO 10) | **Tắt**: O1/O2/O7. **Nhấp nháy (`250ms`)**: Đang ranging O3/O4 hoặc O5 chưa xong OMCI. **Sáng tĩnh**: **O5 + OMCI operational**. |
| **LOS** (Đỏ) | `red:los` (GPIO 6) | **Tắt**: Tín hiệu quang tốt. **Sáng tĩnh**: Mất tín hiệu quang (`bosa-rx-power-nw < 1000` nW). **Nhấp nháy nhanh (`150ms`)**: `tx_fault=1` hoặc GPON Safe Mode. |
| **Internet** (Xanh) | `green:wan-online` (GPIO 1) | **Sáng tĩnh**: `pppoe-wan` đã nhận IPv4 hoặc IPv6 `scope global`. **Tắt**: Chưa có IP WAN. |
| **Wi-Fi 2.4G / 5G** | `mt76-phy0`, `mt76-phy1` | Điều khiển trực tiếp bởi driver `mt7915e` (sáng khi radio bật, chớp theo lưu lượng). |

---

## 4. Giải mã VLAN OMCI Class 171 & Cấu hình VNPT

### Tại sao dùng `eth1.226` (không phải `eth1.11`) trên OLT VNPT Nokia ISAM?
- Firmware gốc VNPT chạy bridge nội bộ nhận VLAN khách hàng `11` rồi dịch sang **PON VLAN `226`** theo quy tắc **OMCI ME Class 171** (`Extended VLAN tagging operation configuration data`, entity `0x0e01`) trước khi đẩy vào **GEM 257 / T-CONT 0x8000**.
- Trong OpenWrt, `eth1` giao tiếp trực tiếp với lớp phân loại dịch vụ GEM/PON VLAN của `airoha-xpon`: OLT cài đặt dịch vụ trên `VLAN=226, GEM=257` (cùng các VLAN phụ như TR-069/IPTV nếu nhà mạng cấp).
- Do đó, trên OpenWrt bạn khai báo trực tiếp giao diện **`eth1.226`** (MTU `1500` → `pppoe-wan` đạt chuẩn `MTU 1492`).

### Quy trình Kiểm tra & Cấu hình Chuẩn
1. **Kiểm tra calibration & cảm biến quang** (luôn kiểm tra trước khi cắm dây quang lần đầu):
   ```sh
   cat /sys/class/optical_frontend/*/calibrated   # PHẢI trả về 1
   cat /sys/kernel/debug/0-0070/diag
   ```
2. **Thiết lập danh tính OMCI** (dùng đúng GPON Serial in dưới đáy modem của bạn và giữ `olt_profile='generic'`):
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
3. **Xem VLAN/GEM do OLT cấp phát & kiểm chứng hệ thống**:
   ```sh
   dmesg | grep -E 'OMCI Class 171|OMCI service installed|GEM port' | tail -n 20
   gw040ns-validate
   ```
4. **Kiểm tra bộ đếm dataplane QDMA / xPON chi tiết**:
   ```sh
   ethtool -S eth1 | grep -E 'xpon_tx_|hw_rx_ok_pkts|hw_tx_ok_pkts|qdma_cngst'
   ```
   - Khi hoạt động khỏe mạnh: `xpon_tx_qdma_drop = 0`, `xpon_tx_dma_err = 0`, `xpon_tx_busy = 0`, và `xpon_tx_qdma_enq + xpon_tx_oam_enq == xpon_tx_qdma_done` (khớp 1:1).
