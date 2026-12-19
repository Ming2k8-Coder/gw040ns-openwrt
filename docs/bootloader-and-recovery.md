# Bootloader Gốc, Định dạng `HDR2`-FIT & Cứu hộ TFTP Không Cần UART

Tài liệu này tổng hợp kết quả phân tích trực tiếp U-Boot gốc của VNPT iGate GW040-NS (`mtd0`, phiên bản `G040E500000003`, địa chỉ load `0x81e00000`).

---

## 1. Chuỗi Khởi động của U-Boot Gốc

1. **ATF BL2 / BL32** giải nén U-Boot từ `mtd0 + 0x24c00` vào RAM (`0x81e00000`).
2. Trước khi vào `main_loop()`, U-Boot chạy tuần tự (`0x81e01208..0x81e01234`):
   - Khởi tạo mạng `ecnt_eth` với IP mặc định `192.168.1.1` (serverip `192.168.1.126`).
   - In `Uip activated` và gọi `eth_init()`, **kích hoạt sẵn ngắt Ethernet IRQ 69 (`ecnt_eth_recv`)**.
   - Vào `main_loop()` và đếm ngược `bootdelay=3` giây.
3. Hết 3 giây, U-Boot chạy `bootcmd`:
   ```text
   flash imgread 2048; bootm
   ```

---

## 2. Yêu cầu Cứng của `flash imgread 2048; bootm`

Qua dịch ngược `do_flash` (`0x81e0d3a0`) và `get_tclinux_imginfo` (`0x81e1c790`):

1. **Bỏ qua 256 byte header `HDR2` (`+0x100`)**:
   - `imgread` luôn cộng thêm `+0x100` vào địa chỉ phân vùng (`tclinux` = `0x00c0000 + 0x100`, `tclinux_slave` = `0x1ec0000 + 0x100`) trước khi tìm magic FIT `0xd00dfeed`.
   - `verify_image` (`0x81e1dbf0`) trả về `0` vô điều kiện — **không kiểm tra chữ ký RSA trên kernel/FIT**.
2. **Bắt buộc có đủ 3 node con đúng tên trong FIT**:
   - `/images/fdt@1` (DTB)
   - `/images/kernel@1` (kernel nén LZMA, `load = <0x80208000>`, `entry = <0x80208000>`)
   - `/images/filesystem@1` (marker 4 byte trong ảnh OpenWrt; SquashFS thật nằm ngay sau FIT ở biên block 128 KiB)
   - `/configurations/conf@1` làm `default`, trỏ tới `fdt@1`, `kernel@1`, `filesystem@1`.
   - Phần đuôi FIT sau `filesystem@1` phải `<= 2048 B` (`0x800`) để khớp lệnh đọc cuối của `get_tclinux_imginfo` (ảnh của dự án chỉ tốn **32 byte**).
3. **Truyền `bootargs` vào Linux**:
   - Khi `bootflag == 0` (Slot A): U-Boot truyền `root=/dev/mtdblock3 ro ... bootflag=0 ethaddr=...`.
   - Khi `bootflag == 1` (Slot B): U-Boot truyền **`root=/dev/mtdblock6 ro ... bootflag=1 ethaddr=...`**.
   - Để tránh Linux 6.18 mount nhầm `mtd6` (`rootfs_data`) thay vì `mtd5` (`rootfs`), kernel OpenWrt bật **`CONFIG_MANGLE_BOOTARGS=y`**, tự đổi `root=/dev/mtdblock6` thành `mangled_rootblock=6` khi vừa khởi động để `CONFIG_MTD_ROOTFS_ROOT_DEV` tự động mount đúng phân vùng `rootfs` SquashFS do `mtdsplit_fit` (`openwrt,fit-offset = <0x100>`) tách ra.

---

## 3. Cấu trúc Header `HDR2` (256 byte)

Cấu trúc Little-Endian được kiểm tra bởi `Verify image!!!` (`0x81e1ca1c`, dùng khi cứu hộ TFTP):

| Offset | Kích thước | Kiểu | Giá trị |
|---|---|---|---|
| `0x00` | 4 B | ASCII | `"HDR2"` |
| `0x04` | 4 B | `uint32 LE` | `hdr_len = 0x00000100` (256) |
| `0x08` | 4 B | `uint32 LE` | `img_len` (tổng byte từ `0x00` tới hết SquashFS, trước trailer `fwtool`) |
| `0x0C` | 4 B | `uint32 LE` | `crc32 = (~zlib.crc32(data[0x100 : img_len])) & 0xffffffff` |
| `0x10` | 32 B | ASCII | Chuỗi phiên bản (`G040E5VN0T0203\n\0...`) |
| `0x30` | 32 B | ASCII | Metadata phiên bản (`000_010_000_000\n\0...`) |

> Nhờ tính `HDR2` **trước** bước `append-metadata` của OpenWrt, ảnh thành phẩm `squashfs-sysupgrade.bin` đồng thời thỏa mãn **100% `fwtool` (`sysupgrade`)** và **100% `Verify image!!!` của U-Boot TFTP** (`filesize >= img_len` và CRC32 khớp chính xác khoảng `[0x100 : img_len]`).

---

## 4. Hai Lớp Bảo vệ / Cứu hộ Không Cần UART

### Lớp 1 — Tự động Rollback của U-Boot (`0x81e05ec8 → 0x81e1c734`)
- Nếu `flash imgread 2048` hoặc `bootm` thất bại trước khi nhảy vào Linux (ví dụ ảnh slot B lỗi/hỏng hash), `do_bootm` tự động gọi `0x81e1c734`:
  1. Gọi `bootflag swap` (lật `bootflag` ở `0x06fc0000` từ `'1'` về `'0'`).
  2. Chạy ngay `flash imgread 2048; bootm` để boot lại **Slot A (FW gốc VNPT)**.

### Lớp 2 — Cứu hộ TFTP qua Dây LAN (khi Linux treo giữa chừng)
- Vì IRQ 69 (UDP port 69) **luôn hoạt động trong 3 giây `bootdelay` mỗi khi mở nguồn**:
  1. Đặt IP tĩnh cho máy tính: `192.168.1.126`, subnet `255.255.255.0`, cắm dây LAN vào cổng LAN của GW040-NS.
  2. Đổi tên file sao lưu **`mtd4.bin`** (FW gốc VNPT của chính máy bạn) thành **`tclinux.bin`**.
  3. Tắt nguồn modem, chuẩn bị sẵn lệnh gửi TFTP rồi bật nguồn modem và gửi ngay trong 1–3 giây đầu:
     ```bash
     tftp -m binary 192.168.1.1 -c put tclinux.bin
     ```
  4. Khi nhận gói UDP port 69, U-Boot in `Start Tftp handler`, nhận file vào RAM, kiểm tra FIT SHA-1 + `HDR2` CRC32, xóa & ghi lại `tclinux` (`0x00c0000`), và **tự đặt `bootflag = 0`** (`0x81e1cbe4`). Chờ ~1–2 phút cho đến khi đèn ổn định rồi khởi động lại modem.
