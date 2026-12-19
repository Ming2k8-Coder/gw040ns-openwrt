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
   - Khi `bootflag == 1` (Slot B), U-Boot truyền `root=/dev/mtdblock6 ro ... bootflag=1 ethaddr=...` qua `/chosen/bootargs`. OpenWrt bật **`CONFIG_MANGLE_BOOTARGS=y`** để đổi thành `mangled_rootblock=6`, giúp `CONFIG_MTD_ROOTFS_ROOT_DEV` tự động mount đúng phân vùng `rootfs` SquashFS do `mtdsplit_fit` (`openwrt,fit-offset = <0x100>`) tách ra.

---

## 2. Giới hạn Bộ nhớ RAM Khi Giải nén (`loadaddr = 0x81800000`)

U-Boot gốc nạp ảnh FIT mặc định tại **`loadaddr = 0x81800000`** và giải nén `kernel@1` vào **`0x80208000`**:

```text
Giới hạn tối đa của kernel sau giải nén tại loadaddr mặc định:
0x81800000 - 0x80208000 = 0x015F8000 = 23,035,904 byte (21.97 MiB)
```

Nếu kích thước `Image` sau giải nén vượt quá `21.97 MiB`, vùng giải nén sẽ ghi đè lên ảnh FIT tại `0x81800000` và U-Boot sẽ dừng với lỗi:
`ERROR: new format image overwritten - must RESET the board to recover`.

Do đó từ **`v1.0.1-gw040ns`**:
- **`squashfs-sysupgrade.bin`**: nhân sạch chỉ `~12.55 MiB` sau giải nén (`0x80208000..0x80E948A0`, **dư `+9.42 MiB`** dưới `0x81800000`).
- **`initramfs-kernel.bin`**: dùng nén **`CONFIG_TARGET_INITRAMFS_COMPRESSION_XZ=y`** (tối giản, bỏ `prplmesh`/`mt7915-firmware`) để tổng `Image` sau giải nén **nhỏ hơn `21.97 MiB`** (dư an toàn dưới `0x81800000`) và **khóa `read-only` 100% toàn bộ 9 phân vùng SPI-NAND**.
- Mọi bản build đều bị kiểm tra cứng giới hạn `end < 0x81800000` bởi [`scripts/verify-hdr2-fit.py`](../scripts/verify-hdr2-fit.py).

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
2. **Hạn chế Race-Condition của TFTP 3 giây trong `mtd0.bin`**:
   - Dù U-Boot có trình xử lý TFTP nhận `tclinux.bin` (`0x81e1ca1c`, ghi vào Slot A `0x00c0000` và đặt `bootflag = 0`), hàm `serial_tstc()` (`0x81e008a8`) trong vòng đếm ngược `bootdelay=3` **KHÔNG kiểm tra cờ TFTP (`0x81ed45c8`)** — nó chỉ dừng đếm ngược trên phím UART hoặc cờ `MultiUpgrade` (`0x81fd4614`, gói multicast `TCBulkFW`).
   - Do đó gửi `tftp put tclinux.bin` đơn lẻ trong 3 giây có nguy cơ bị hết `bootdelay` và bị `disable_interrupts()` (`0x81e0d388`) ngắt ngang giữa chừng. **Không gửi gói `TCBulkFW` thử nghiệm trên modem chính** vì nhánh này đi trực tiếp vào logic ghi Flash của MultiUpgrade.
3. **Phương án phục hồi chắc chắn nhất**:
   - Dùng **USB-to-TTL 3.3V (UART)** để có shell U-Boot đầy đủ (`tftpboot` / `bootflag swap` / boot RAM `initramfs`), hoặc thử nghiệm trên một modem GW040-NS dự phòng trước khi thao tác trên đường truyền Internet chính.
