# Hướng dẫn Sao lưu, Cài đặt Slot B & Quay về Firmware Gốc

## 1. Bước Bắt buộc: Sao lưu Toàn bộ 12 Phân vùng MTD

Trước khi thực hiện bất kỳ thao tác ghi Flash nào, hãy SSH vào firmware gốc VNPT và sao lưu toàn bộ `mtd0..mtd11` về máy tính (giữ ngoại tuyến, **không chia sẻ công khai**):

```bash
# Trên máy tính (Linux/macOS/WSL):
mkdir -p gw040ns-backup
ssh -o HostKeyAlgorithms=+ssh-rsa admin@192.168.1.1 "cat /proc/mtd" > gw040ns-backup/partitions.txt
for i in $(seq 0 11); do
    echo "Dumping mtd${i}..."
    ssh -o HostKeyAlgorithms=+ssh-rsa admin@192.168.1.1 "cat /dev/mtd${i}" > "gw040ns-backup/mtd${i}.bin"
done
md5sum gw040ns-backup/mtd*.bin > gw040ns-backup/MD5SUMS
```

Kiểm tra nhanh `gw040ns-backup/partitions.txt` phải khớp:
- `mtd0`: `00080000` (`bootloader`)
- `mtd1`: `00040000` (`romfile`)
- `mtd4`: `01e00000` (`tclinux` — Slot A FW gốc)
- `mtd7`: `01e00000` (`tclinux_slave` — Slot B mục tiêu cài OpenWrt)
- `mtd11`: `00240000` (`reservearea` — chứa calibration + `bootflag` tại `+0x200000`)

---

## 2. Cài đặt OpenWrt vào Slot B (`tclinux_slave`) từ FW Gốc

1. Tải `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` từ trang **Releases** và đối chiếu `sha256sum` với `SHA256SUMS`.
2. Đẩy file vào `/tmp` trên modem (RAM còn trống ~290 MB):
   ```bash
   scp -O -o HostKeyAlgorithms=+ssh-rsa \
       openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin \
       admin@192.168.1.1:/tmp/openwrt.bin
   ```
3. Đăng nhập SSH vào modem và **kiểm tra kỹ đúng `mtd7` là `tclinux_slave`**:
   ```sh
   cat /proc/mtd
   # Đảm bảo dòng mtd7 ghi: mtd7: 01e00000 00020000 "tclinux_slave"
   ```
4. Ghi ảnh vào **Slot B (`mtd7`)** (tuyệt đối không ghi vào `mtd0`, `mtd1`, `mtd4` hay `mtd11`!):
   ```sh
   mtd write /tmp/openwrt.bin /dev/mtd7
   ```
5. Chuyển `bootflag` từ Slot A (`0`) sang Slot B (`1`) bằng công cụ chuẩn của firmware gốc VNPT (nếu FW gốc có `prolinecmd` / `mtd` hỗ trợ chuyển bank, ưu tiên dùng công cụ có sẵn của hệ thống; kiểm tra kỹ trước khi `reboot`):
   ```sh
   # Ví dụ kiểm tra công cụ chuyển bootflag có sẵn trên FW gốc:
   which prolinecmd tcapi mtd
   ```
   > **Cảnh báo về `mtd11`**: Không dùng lệnh `mtd erase /dev/mtd11` vì sẽ xóa sạch calibration Wi-Fi (`+0x4c000`) và quang (`+0x140477`). Nếu cần chuyển `bootflag` thủ công ở mức byte trên FW gốc, chỉ thao tác đúng eraseblock tại offset `0x200000` (`mtd_debug` / `nandwrite` có giữ nguyên `0x000000..0x1fffff`).
6. Khởi động lại (`reboot`). Khi OpenWrt khởi động xong:
   - IP mặc định: **`192.168.1.1`**
   - WebUI LuCI: `http://192.168.1.1` (hoặc `https://192.168.1.1`)
   - SSH: `ssh root@192.168.1.1` (đặt mật khẩu root ngay lần đầu đăng nhập).

---

## 3. Nâng cấp về sau (Sysupgrade trên OpenWrt)

Khi đã chạy OpenWrt, chỉ cần vào **LuCI → System → Backup / Flash Firmware** (hoặc chạy `sysupgrade -n /tmp/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin`). Script `platform.sh` sẽ tự động chỉ ghi đè vào `tclinux_slave` (Slot B), không bao giờ chạm vào Slot A hay vùng calibration.

---

## 4. Quay về Firmware Gốc VNPT trong 1 Lệnh

Từ SSH của OpenWrt:
```sh
gw040ns-bootflag status    # Kiểm tra slot hiện tại
gw040ns-bootflag stock     # Ghi '0' vào phân vùng bootflag cô lập (0x06fc0000) & verify
reboot                     # Khởi động lại thẳng vào FW gốc VNPT tại Slot A
```

Để quay lại OpenWrt sau này, hoặc cứu hộ nếu gặp sự cố boot: xem [docs/bootloader-and-recovery.md](bootloader-and-recovery.md).
