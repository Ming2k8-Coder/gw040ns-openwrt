# Hướng dẫn Sao lưu, Cài đặt Slot B & Quay về Firmware Gốc

> [!CAUTION]
> **Khuyến nghị an toàn bắt buộc**:
> - Không có cơ chế auto-rollback nếu Linux bị treo giữa chừng sau khi `bootm` đã chạy, và TFTP trong 3 giây `bootdelay` bị giới hạn race-condition (xem [bootloader-and-recovery.md](bootloader-and-recovery.md)).
> - **Không thực hiện Bước 4 (đổi `bootflag` & reboot) trên modem đang chạy Internet chính** nếu bạn chưa có dây **USB-TTL 3.3V (UART)** hoặc chưa có modem dự phòng để kiểm chứng phục hồi.

---

## 1. Bước Bắt buộc: Sao lưu Toàn bộ 12 Phân vùng MTD

```bash
mkdir -p gw040ns-backup
ssh -o HostKeyAlgorithms=+ssh-rsa admin@192.168.1.1 "cat /proc/mtd" > gw040ns-backup/partitions.txt
for i in $(seq 0 11); do
    echo "Dumping mtd${i}..."
    ssh -o HostKeyAlgorithms=+ssh-rsa admin@192.168.1.1 "cat /dev/mtd${i}" > "gw040ns-backup/mtd${i}.bin"
done
sha256sum gw040ns-backup/mtd*.bin > gw040ns-backup/SHA256SUMS
```

---

## 2. Thử nghiệm An toàn Trên RAM Trước (Chuẩn R7 / R8 / R9 / R10 — Khuyên dùng khi có UART)

Ảnh `openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin` (từ **`v1.0.2-gw040ns`** trở đi):
- Dùng nén XZ bên trong kernel, dung lượng giải nén **`< 21.97 MiB`** (`~19.5 MiB`, đã xác minh giải nén byte-for-byte bằng đúng mã ARM LZMA của `mtd0.bin`) → boot an toàn tại `loadaddr = 0x81800000`, **0 byte chồng lấn RAM**.
- **Khóa `read-only` 100% toàn bộ 10 phân vùng SPI-NAND** (kể cả `tclinux_slave`, `bootflag`, và thêm `bmt_pool` `0x07000000..0x08000000` chỉ đọc).
- **Tắt tự nạp cả GPON/quang lẫn Wi-Fi khi khởi động** (các file autoload đã chuyển sang `/etc/modules-manual.d/`, toàn bộ `.ko` vẫn nằm sẵn trong `/lib/modules/6.18.54/` để nạp thủ công từng bước).

```text
# Trong shell U-Boot qua UART:
tftpboot 0x81800000 openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin
bootm 0x81800000
```

Sau khi vào được SSH OpenWrt trên RAM, thực hiện tuần tự các bước chẩn đoán chỉ đọc:
```sh
# R8: Kiểm tra BMT/BBT thực tế & calibration trong reservearea (0 lượt ghi Flash)
gw040ns-bmt-inspect

# R9: Nạp thủ công Wi-Fi MT7916 và xác minh đọc ĐÚNG EEPROM thật (KHÔNG fallback default!)
modprobe mt7915e
dmesg | grep -iE 'mt7915|eeprom'    # KHÔNG được xuất hiện "eeprom load fail, use default bin"

# R10: (ĐÃ RÚT DÂY NHẢY QUANG!) Nạp thủ công stack quang & kiểm tra BoB calibrated=1
modprobe optical_frontend
modprobe airoha_lddla
cat /sys/class/optical_frontend/*/calibrated   # PHẢI trả về 1
modprobe phy-airoha-xpon
modprobe xpon
modprobe omci
modprobe airoha-xpon
dmesg | grep -iE 'lddla|xpon|o7|calibrated'
```

---

## 3. Cài đặt OpenWrt vào Slot B (`tclinux_slave`) từ SSH FW Gốc

> **Lưu ý cú pháp `/userfs/bin/mtd` gốc của VNPT**: Binary này dùng `atoi()` nên **mọi tham số `<length>` và `<offset>` BẮT BUỘC phải là số thập phân (DECIMAL)** — tuyệt đối không nhập hex `0x200000`!

1. Rút dây nhảy quang khỏi modem. Chép `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` vào `/tmp/openwrt.bin` và kiểm tra kích thước (`SZ=$(wc -c < /tmp/openwrt.bin)`) + header `HDR2`:
   ```sh
   ls -l /tmp/openwrt.bin
   head -c 4 /tmp/openwrt.bin; echo        # PHẢI in ra: HDR2
   /userfs/bin/mtd readflash /tmp/bf_now 1 2097152 reservearea
   cat /tmp/bf_now; echo                   # PHẢI in ra: 0
   ```
2. Ghi vào Slot B (`tclinux_slave`, không chạm Slot A `tclinux`) và đối chiếu byte-for-byte:
   ```sh
   SZ=$(wc -c < /tmp/openwrt.bin)
   /userfs/bin/mtd writeflash /tmp/openwrt.bin "$SZ" 0 tclinux_slave
   /userfs/bin/mtd readflash /tmp/verify.bin "$SZ" 0 tclinux_slave
   cmp /tmp/openwrt.bin /tmp/verify.bin && echo ">>> VERIFY SLOT B OK <<<"
   rm -f /tmp/verify.bin /tmp/openwrt.bin
   ```
3. *(Chỉ thực hiện khi bạn đã có phương án phục hồi chắc chắn như UART)* Chuyển `bootflag` sang Slot B (`1`) tại đúng offset thập phân `2097152` (= `0x200000`):
   ```sh
   printf '1' > /tmp/bf_1
   /userfs/bin/mtd writeflash /tmp/bf_1 1 2097152 reservearea
   /userfs/bin/mtd readflash /tmp/bf_chk 1 2097152 reservearea
   cat /tmp/bf_chk; echo                   # PHẢI in ra: 1
   /userfs/bin/mtd readflash /tmp/ee_chk 2 311296 reservearea
   hexdump -C /tmp/ee_chk                  # PHẢI thấy: 16 79 (MT7916 EEPROM nguyên vẹn)
   sync && reboot
   ```

---

## 4. Quay về FW Gốc VNPT trong 1 Lệnh (từ OpenWrt)

```sh
gw040ns-bootflag status    # Kiểm tra slot hiện tại
gw040ns-bootflag stock     # Ghi '0' vào 1 eraseblock bootflag cô lập (0x06fc0000, 128 KiB) & verify
reboot                     # Boot lại 100% FW gốc VNPT tại Slot A
```
