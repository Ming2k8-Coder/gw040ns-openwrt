# Bootloader Gốc, Giới hạn Bộ nhớ RAM, Định dạng `HDR2`-FIT & Thực trạng Cứu hộ

Tài liệu này tổng hợp kết quả dịch ngược trực tiếp U-Boot gốc của VNPT iGate GW040-NS (`mtd0`, phiên bản `G040E500000003`, địa chỉ load `0x81e00000`).

---

## 1. Chuỗi Khởi động & Yêu cầu `HDR2`-FIT của U-Boot Gốc

1. **ATF BL2 / BL32** giải nén U-Boot từ `mtd0 + 0x24c00` vào RAM (`0x81e00000`).
2. Trước `main_loop()`, U-Boot khởi tạo `ecnt_eth` (`192.168.1.1`), bật IRQ 69 và đếm ngược `bootdelay=3` giây.
3. Hết 3 giây, U-Boot chạy `bootcmd = flash imgread 2048; bootm`:
   - `imgread` (`0x81e0d3a0`) luôn bỏ qua **256 byte header `HDR2` (`+0x100`)** trước khi tìm FIT magic `0xd00dfeed`.
   - `verify_image` (`0x81e1dbf0`) trả về `0` vô điều kiện (**không kiểm tra chữ ký RSA trên kernel/FIT**).
   - `get_tclinux_imginfo` (`0x81e1c790`) bắt buộc phải tìm thấy đủ 3 node con đúng tên trong FIT:
     - `/images/fdt@1`
     - `/images/kernel@1` (LZMA, `load = <0x80208000>`, `entry = <0x80208000>`)
     - `/images/filesystem@1` (marker 4 byte trong OpenWrt; phần đuôi FIT sau `filesystem@1` phải `<= 2048 B`)
     - `/configurations/conf@1` làm `default`.
   - Khi `bootflag == 1` (Slot B), U-Boot gốc (`0x81e0d460`) chèn cứng `root=/dev/mtdblock6 ro ... bootflag=1 ethaddr=...` vào `/chosen/bootargs`. Trên bảng phân vùng OpenWrt + `mtdsplit_fit`, `mtd5` là `rootfs` SquashFS còn `mtd6` là `rootfs_data` trống (`0xFF`) — nếu giữ `CONFIG_CMDLINE_FROM_BOOTLOADER=y`, `prepare_namespace()` (`init/do_mounts.c:512`) sẽ ghi đè `ROOT_DEV` bằng `(31,6)` gây **kernel panic 100% ở Slot B**. Từ **`v1.0.3-gw040ns`**, kernel bật **`CONFIG_CMDLINE_EXTEND=y`** với **`CONFIG_CMDLINE="root= rootfstype=squashfs,jffs2"`**: tham số `root=` ở cuối xóa `saved_root_name` để `CONFIG_MTD_ROOTFS_ROOT_DEV` mount đúng `mtd5` (`rootfs`), đồng thời **giữ nguyên `ethaddr=` và `bootflag=`** từ U-Boot.

---

## 2. Giới hạn Bộ nhớ RAM Khi Giải nén (`loadaddr = 0x81800000`)

U-Boot gốc nạp ảnh FIT mặc định tại **`loadaddr = 0x81800000`** và giải nén `kernel@1` vào **`0x80208000`**:

```text
Giới hạn tối đa của kernel sau giải nén tại loadaddr mặc định:
0x81800000 - 0x80208000 = 0x015F8000 = 23,035,904 byte (21.97 MiB)
```

Nếu kích thước `Image` sau giải nén vượt quá `21.97 MiB`, vùng giải nén sẽ ghi đè lên ảnh FIT tại `0x81800000` và U-Boot sẽ dừng với lỗi:
`ERROR: new format image overwritten - must RESET the board to recover`.

Do đó từ **`v1.0.3-gw040ns`**:
- **`squashfs-sysupgrade.bin`**: nhân sạch chỉ `~12.55 MiB` sau giải nén (`0x80208000..0x80E948A0`, **dư `+9.42 MiB`** dưới `0x81800000`).
- **`initramfs-kernel.bin`**: dùng nén **`CONFIG_TARGET_INITRAMFS_COMPRESSION_XZ=y`** và loại bỏ hoàn toàn mọi `.ko` GPON/Wi-Fi nên file chỉ `9.29 MiB`, tổng `Image` sau giải nén chỉ **`17.55 MiB`** (**dư `+4.42 MiB`** dưới `0x81800000`), **khóa `read-only` 100% toàn bộ 10 phân vùng SPI-NAND** và tắt cứng `&xpon`/`&xpon_phy`/`&bob`/`&pcie0`/`&pcie1` trong DTB.
- Mọi bản build đều bị kiểm tra cứng giới hạn `end < 0x81800000`, `root= rootfstype=squashfs,jffs2` và DTB safety bởi [`scripts/verify-hdr2-fit.py`](../scripts/verify-hdr2-fit.py), đồng thời đã kiểm chứng giải nén byte-for-byte bằng đúng hàm `lzmaBuffToBuffDecompress` (`0x81e1fee4`) của U-Boot gốc qua Unicorn ARMv7.

---

## 3. Cấu trúc Header `HDR2` (256 byte)

| Offset | Kích thước | Kiểu | Giá trị |
|---|---|---|---|
| `0x00` | 4 B | ASCII | `"HDR2"` |
| `0x04` | 4 B | `uint32 LE` | `hdr_len = 0x00000100` (256) |
| `0x08` | 4 B | `uint32 LE` | `img_len` (từ `0x00` tới hết SquashFS, trước trailer `fwtool`) |
| `0x0C` | 4 B | `uint32 LE` | `crc32 = (~zlib.crc32(data[0x100 : img_len])) & 0xffffffff` |
| `0x10` | 32 B | ASCII | `G040E5VN0T0203\n\0...` |
| `0x30` | 32 B | ASCII | `000_010_000_000\n\0...` |

---

## 4. Đánh giá Trung thực về Cơ chế Rollback & Cứu hộ

> [!CAUTION]
> **Không mặc định có cứu hộ không UART trên modem Internet chính!**

1. **Auto-rollback của U-Boot (`0x81e05ec8 → 0x81e1c734`) — CHỈ có tác dụng ở tầng U-Boot**:
   - Nếu `flash imgread` hoặc `bootm` thất bại *trước* khi nhảy vào Linux, U-Boot tự gọi `bootflag swap` (`1→0`) để boot lại Slot A (FW gốc VNPT).
   - **KHÔNG có boot counter hay watchdog rollback** nếu Linux đã khởi chạy tại `0x80208000` rồi mới treo/panic giữa chừng.
2. **Không có nút bấm GPIO recovery hay HTTP web recovery trong `mtd0.bin`**:
   - Mọi thao tác GPIO trong `uboot.bin` chỉ điều khiển LED xuất ra; nút Reset/WPS không bao giờ được đọc ở U-Boot.
   - `Uip` không có máy chủ HTTP/HTML; chỉ mở Ethernet `192.168.1.1` chờ TFTP `tclinux.bin`/`tcboot.bin` (`0x81e1ca80`, ghi trực tiếp NAND) và gói multicast `TCBulkFW` (`0x81e1c060`, ghi trực tiếp NAND).
   - Hàm `serial_tstc()` (`0x81e008a8`) trong vòng đếm ngược `bootdelay=3` **KHÔNG kiểm tra cờ TFTP (`0x81ed45c8`)** — nó chỉ dừng đếm ngược trên phím UART hoặc cờ `MultiUpgrade` (`0x81fd4614`). Do đó gửi `tftp put tclinux.bin` đơn lẻ trong 3 giây có nguy cơ bị `disable_interrupts()` (`0x81e0d388`) ngắt ngang giữa chừng. **Không gửi gói `TCBulkFW` thử nghiệm trên modem chính** vì nhánh này ghi trực tiếp Flash.
3. **Phương án phục hồi chắc chắn nhất ở tầng bootloader**:
   - Dùng **USB-to-TTL 3.3V (UART)** để có shell U-Boot đầy đủ (`tftpboot` / `bootflag swap` / boot RAM `initramfs`), hoặc thử nghiệm trên một modem GW040-NS dự phòng trước khi thao tác trên đường truyền Internet chính.

---

## 5. Cứu hộ ở Tầng OpenWrt (Khi Kernel Đã Chạy)

Khác với tầng U-Boot (không đọc nút bấm), khi kernel OpenWrt tại Slot B đã khởi động được tới `preinit`, hai lớp bảo vệ sau đã được tích hợp và xác minh trên phần cứng thật:

1. **OpenWrt Failsafe trên cổng LAN 1**:
   - Kết nối dây mạng vào **cổng LAN 1** (đặt IP tĩnh `192.168.1.2/24`), nhấn nhả nút **Reset** (GPIO 0) khi đèn LED nhấp nháy trong giai đoạn `preinit`, sau đó `ssh root@192.168.1.1`.
   - Từ shell Failsafe có thể chạy `mount_root` để sửa `/etc/config/*`, chạy `firstboot -y && reboot` nếu JFFS2 hỏng, hoặc chạy `gw040ns-bootflag stock && reboot` để quay về Firmware gốc VNPT tại Slot A.
2. **Bảo vệ không xóa cấu hình khi lỗi JFFS2 (`/lib/preinit/81_gw040ns_overlay_guard`)**:
   - Nếu `rootfs_data` (`mtd6`, raw SPI-NAND JFFS2) gặp lỗi I/O sau mất điện đột ngột, OpenWrt **không tự động format/xóa `/overlay`**.
   - Hệ thống tự chuyển sang `ramoverlay` tạm (tạo cờ `/tmp/.gw040ns-overlay-fallback`), giữ nguyên `mtd6` không bị ghi đè, đưa `gw040ns-gpon-guard` vào GPON Safe Mode và vẫn mở LAN `192.168.1.1` / DHCP / SSH / LuCI để người dùng cứu hộ an toàn.
   - Hướng dẫn thao tác từng bước xem tại [installation-and-rollback.md](installation-and-rollback.md#6-cứu-hộ-openwrt-failsafe-cổng-lan-1--bảo-vệ-overlay).
