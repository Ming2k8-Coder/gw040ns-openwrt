# Bản đồ Phần cứng & Phân vùng SPI-NAND — VNPT iGate GW040-NS (V1)

## 1. Sơ đồ Phân vùng 128 MiB SPI-NAND (Dual-Slot A/B An toàn)

Flash SPI-NAND 128 MiB (`erasesize = 0x20000` = 128 KiB, page 2048 B). Vùng 16 MiB cuối (`0x07000000..0x08000000`) được bootloader/SoC dành riêng cho **Airoha BMT (Bad Block Management Table)** — tuyệt đối không map vào phân vùng Linux.

| Phân vùng OpenWrt | Địa chỉ bắt đầu | Dung lượng | Quyền trong DTS | Chức năng |
|---|---|---|---|---|
| `bootloader` | `0x00000000` | 512 KiB (`0x80000`) | `read-only` | ATF BL2/BL32 + U-Boot gốc (`env` tại `+0x7c000`, 16 KiB) |
| `romfile` | `0x00080000` | 256 KiB (`0x40000`) | `read-only` | Cấu hình mặc định VNPT (gzip) — có bản sao tại `reservearea + 0x80000` |
| `tclinux` | `0x000c0000` | 30 MiB (`0x1e00000`) | `read-only` | **Slot A — Firmware gốc VNPT (luôn giữ nguyên vẹn)** |
| `tclinux_slave` | `0x01ec0000` | 30 MiB (`0x1e00000`) | **Read/Write (`denx,fit`)** | **Slot B — OpenWrt** (`openwrt,fit-offset = <0x100>` tự cắt `kernel` + `rootfs` + `rootfs_data`) |
| `config` | `0x03cc0000` | 1 MiB (`0x100000`) | `read-only` | JFFS2 cấu hình runtime FW gốc |
| `userdata` | `0x03dc0000` | 10 MiB (`0xa00000`) | `read-only` | Dữ liệu ứng dụng FW gốc |
| `safedata` | `0x047c0000` | 10 MiB (`0xa00000`) | `read-only` | Vùng SafeGate FW gốc |
| `reservearea` | `0x06dc0000` | 2.00 MiB (`0x200000`) | `read-only` | **Vùng hiệu chuẩn nhà máy (MT7916 EEPROM + EN7571 BoB + backup romfile)** |
| `bootflag` | `0x06fc0000` | **128 KiB (`0x20000`)** | **Read/Write** *(read-only ở ảnh RAM-boot)* | **Đúng 1 eraseblock cô lập** — chỉ chứa 1 byte `bootflag` (`'0'`/`'1'`) tại `+0x0`; `gw040ns-bootflag` đọc-sửa-ghi trọn 128 KiB + `cmp` toàn block |
| `bmt_pool` *(chỉ map ở ảnh RAM-boot R7/R8)* | `0x07000000` | 16 MiB (`0x1000000`) | **`read-only`** *(không map ở bản sysupgrade)* | Vùng **EcoNet BMT/BBT** (`"BMT"` + `"RAWB"`) chỉ mở đọc trên ảnh R7/R8 để `/sbin/gw040ns-bmt-inspect` kiểm tra trước khi cài Flash |

### Lưu ý P0 — Quản lý Bad Block NAND (EcoNet BMT / BBT)

Bootloader gốc sử dụng **EcoNet BMT v1 (`"BMT"`) + BBT (`"RAWB"`)** nằm trong 16 MiB cuối (`0x07000000..0x08000000`).
- **Tuyệt đối không bật `mediatek,bmt-v2`**: định dạng v2 không tương thích BMT v1 của EcoNet và sẽ ghi đè bảng ánh xạ.
- **Không bật mù quáng `airoha_bmt.c` gốc**: hàm `init()` trong `airoha_bmt.c` upstream tự gọi `reconstruct_from_oob()` (xóa và ghi đè BMT/BBT lên NAND) nếu parse không khớp.
- **Quy trình đúng (R7 → R8)**: Boot RAM bằng ảnh `initramfs-kernel.bin` (100% `read-only`), chạy `/sbin/gw040ns-bmt-inspect` để đọc trực tiếp bảng `"BMT"`/`"RAWB"` thực tế trên chip NAND của máy bạn (kiểm tra số entry remap = `0` hay `> 0`) trước khi quyết định ghi vĩnh viễn vào Flash.

> **Tại sao tách `bootflag` (`0x06fc0000`, 128 KiB) ra khỏi `reservearea` (`0x06dc0000`)?**
> Qua phân tích `mtd11.bin` thực tế, vùng `0x200000..0x240000` chỉ chứa duy nhất 1 byte `0x30`/`0x31` tại `+0x200000`, phần còn lại là `0xFF`, và 128 KiB ngay trước nó (`0x1e0000..0x200000`) cũng trống hoàn toàn (`0xFF`). Thu gọn đúng 1 eraseblock 128 KiB (`0x06fc0000..0x06fe0000`) cho phép OpenWrt chuyển slot bằng `/sbin/gw040ns-bootflag` trong phạm vi nhỏ nhất có thể, đồng thời khóa **100% dữ liệu hiệu chuẩn Wi-Fi/quang ở trạng thái `read-only` tuyệt đối**. Trong ảnh thử nghiệm RAM (`initramfs-kernel.bin`), **cả `tclinux_slave` lẫn `bootflag` đều bị khóa `read-only`**.

---

## 2. Bản đồ Dữ liệu Hiệu chuẩn trong `reservearea` (`0x06dc0000`)

| Offset tương đối | Kích thước | Nội dung | Cách OpenWrt đọc |
|---|---|---|---|
| `+0x04c000` | 4096 B | **MT7916 RF EEPROM** (`chip_id = 0x7916` LE tại byte `0..1`) | `mediatek,mtd-eeprom = <&reservearea 0x4c000>;` |
| `+0x080000` | ~64 KiB | Bản sao dự phòng của `romfile` (gzip) | Chỉ đọc (không dùng trong OpenWrt) |
| `+0x140477` | **512 B** (`0x200`) | **EN7571 BoB Calibration** (magic `0x07050701` LE tại `+0x94`) | NVMEM cell `en7571_bob: bob@140477` gán cho `lddla@70` |
| `+0x200000` | 1 B | **`bootflag`** (`'0'` = `0x30` Slot A, `'1'` = `0x31` Slot B) | Tách sang phân vùng `bootflag` (`0x06fc0000`) |

> **Cảnh báo**: Tuyệt đối không bao giờ chép dữ liệu hiệu chuẩn quang (`+0x140477`) hay Wi-Fi (`+0x4c000`) từ modem khác sang modem của bạn — mỗi diode laser EN7571 có đường đặc tuyến dòng bias/modulation riêng tại nhà máy.

---

## 3. Bảng GPIO & Ngoại vi (Đối chiếu `7529_62led.conf` gốc VNPT)

| Chức năng | GPIO | Cực tính | Ghi chú |
|---|---|---|---|
| **Optical TX Disable** | `16` | `ACTIVE_HIGH` | Ngắt phát quang vật lý; không trùng nhóm `pon_pins` (`29..33`) |
| **LED Power** | `27` | `ACTIVE_LOW` | Khớp `power_gpio=1B1B` trong U-Boot env |
| **LED Internet** | `1` | `ACTIVE_LOW` | Khớp `internet_gpio=01` |
| **LED PON** | `10` | `ACTIVE_LOW` | Khớp `dsl_gpio=0a` |
| **LED LOS (đỏ)** | `6` | `ACTIVE_LOW` | Cảnh báo mất tín hiệu quang |
| **Nút Reset** | `0` | `ACTIVE_LOW` | Nhấn giữ để reset cấu hình OpenWrt |
| **Nút WPS** | `11` | `ACTIVE_LOW` | — |
| **Nút Wi-Fi** | `26` | `ACTIVE_LOW` | — |
| **LED Wi-Fi 2.4G/5G** | *(MT7916 nội bộ)* | `led-active-low` | Điều khiển trực tiếp bởi chip MT7916 qua PCIe |

## 4. Bản đồ Switch MT7530 (DSA)

| Cổng vật lý | Giao diện Linux | Ghi chú |
|---|---|---|
| LAN 1 | `lan1` | Có thể chuyển sang WAN2 bằng `/sbin/gw040ns-wanport wan` |
| LAN 2 | `lan2` | Mặc định nằm trong `br-lan` |
| LAN 3 | `lan3` | Mặc định nằm trong `br-lan` |
| LAN 4 | `lan4` | Mặc định nằm trong `br-lan` |
| CPU port | `eth0` | Kết nối nội bộ GDM1 → MT7530 |
| PON WAN | `pon0` / `xpon0` | Giao diện quang nội bộ EN7523 |
