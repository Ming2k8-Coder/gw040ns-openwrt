# Stack GPON / OMCI, An toàn Quang Fail-Closed (R2) & Tối ưu Hiệu năng (R5)

## 1. Tổng quan Kiến trúc Stack GPON Thuần OpenWrt (Linux 6.18)

Bản build biên dịch đầy đủ 7 module kernel quang/xPON cùng userspace OMCI:
- `optical_frontend.ko` + `airoha_lddla.ko` (driver EN7571 LDD/LA + đọc calibration 512 B từ `reservearea + 0x140477` + cảm biến hwmon DDMI).
- `phy-airoha-xpon.ko` (PHY quang EN7523 + PMA/SCU K-band).
- `xpon.ko`, `airoha-xpon.ko` (MAC GPON/GTC/PLOAM/GEM/T-CONT), `xpon-oam.ko`, `omci.ko`.
- Userspace: `omci-agent` (`ubus` service + `ucode` `omci.so` UAPI v14) và giao diện web `luci-app-omci`.

---

## 2. Chi tiết Các Bản Vá R2 & R5

### `950-12-airoha-xpon-r2-fail-closed-o7-and-optical-cal-gate.patch` (R2 — An toàn Quang)
Nâng cấp ý tưởng patch `0005` của AlphaWRT lên chế độ **fail-closed tuyệt đối**:
1. **Bỏ lỗ hổng tự thoát O7 sau 60 giây**: Nếu chưa nạp GPON Serial Number hợp lệ hoặc chưa có dữ liệu calibration BoB hợp lệ, ONU **giữ trạng thái O7 (Emergency Stop) và ngắt laser vô thời hạn**, không bao giờ tự phát sáng lên đường quang nhà mạng.
2. **Cổng kiểm tra calibration từ `airoha_lddla`**: Xuất cờ `OPTICAL_FRONTEND_STATE_F_CALIBRATED` và thuộc tính sysfs `calibrated` từ `lddla->bob_valid`. Mặc định tham số module `xpon_allow_uncalibrated=0` chặn mọi phiên đăng ký nếu BoB chưa được hiệu chuẩn.
3. **Chống spam OLT khi bị đá khỏi O5**: Nếu OLT gửi `Deactivate_ONU-ID` 2 lần liên tiếp trong vòng 60 giây sau khi vào O5, tự giữ O7 trong 60 giây để tránh gây nhiễu nhánh PON.

### `950-13-airoha-xpon-r2-o3-o5-timing-recovery-omcc-crypto.patch` (R2 — Tương thích OLT)
Port các bản vá đã được chứng minh trên thực tế từ AlphaWRT (`0016`, `0017`, `0021`, `0024`):
1. **Tối ưu timing O3→O4→O5 (`0016`)**: Nạp `ONU-ID` sớm trước khi chuyển O4, chấp nhận `Request_Password` ở cả O4 và O5, gửi 3× ACK trước `Assign_Alloc-ID`, hạ mức log trên đường dữ liệu nóng.
2. **Chống EN7571 latch-off (`0017`)**: Xóa `gpon_bit_delay_enable` khi `bit_delay == 0`; trên EN7523 giữ trạng thái arming của BoB + TX_DISABLE khi chuyển giữa `O2 ↔ O3/O4/O5` (dựa vào burst-gating của MAC/PHY trong O2) và tắt hẳn cả hai ở `O1`/`O7`.
3. **Watchdog tự phục hồi (`0021`)**: Nếu quá trình đăng ký bị treo giữa chừng, tự khởi động lại theo chu kỳ lùi mũ `120s → 240s → 480s → 960s` (không bao giờ chạy khi đang fail-closed ở O7).
4. **Mã hóa kênh OMCC (`0024`)**: Tuân thủ cờ mã hóa OMCC do OLT Huawei/ZTE công bố, đồng thời luôn giữ GEM 0 ở chế độ rõ theo chuẩn G.984/G.988.

### `950-14-airoha-en7523-r5-rx-rings-ppe-offload-mask-omci-pad.patch` (R5 — Hiệu năng & OMCI)
Port các bản vá AlphaWRT (`0002`, `0004`, `0006`):
1. **Tăng kích thước QDMA RX ring (`0002`)**: Ring 0 từ `512 → 1024`, Ring 4 từ `16 → 128` để giảm rớt gói khi tải cao.
2. **Tham số runtime `airoha_eth.en7523_offload` (`0004`)**: Cho phép kiểm soát bitmask PPE hardware offload trực tiếp (mặc định `BIT(0)` = IPv4 TCP).
3. **Chuẩn hóa OMCI (`0006` + `0x007f`)**: Đệm đủ 20 byte dấu cách cho `ONU2-G Equipment ID` và bật đủ `OMCI_ONU2G_CONNECTIVITY_CAPABILITY = 0x007f` (hỗ trợ cả 7 mô hình kết nối Ethernet).

---

## 3. Quy trình Kiểm tra & Kích hoạt Quang An toàn (R4)

> **Cảnh báo**: Luôn rút dây nhảy quang trước khi kiểm tra lần đầu!

1. Kiểm tra calibration BoB đã được đọc hợp lệ từ `reservearea + 0x140477`:
   ```sh
   cat /sys/class/optical_frontend/*/calibrated
   # Phải trả về 1; kiểm tra dmesg | grep -iE 'lddla|en7571|bob|xpon'
   ```
2. Kiểm tra cảm biến quang (DDMI, chế độ chỉ đọc):
   ```sh
   sensors 2>/dev/null || cat /sys/class/hwmon/hwmon*/temp1_input
   ```
3. Cấu hình đúng **GPON Serial Number** của chính modem bạn (ví dụ dạng `VNPTxxxxxxxx`) và mật khẩu PLOAM (nếu có) trong LuCI (`Services → OMCI` hoặc `/etc/config/omci`), **sau đó** mới cắm dây quang và bật dịch vụ `omci-agent`.
4. Theo dõi trạng thái O1→O5:
   ```sh
   ubus call omci.agent status
   dmesg | grep -iE 'xpon|gpon|omci'
   ```
