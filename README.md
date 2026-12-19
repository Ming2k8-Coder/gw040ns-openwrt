# OpenWrt cho VNPT iGate GW040-NS (V1 — Airoha/EcoNet EN7523)

Dự án xây dựng bản **OpenWrt (Linux 6.18.54)** hoàn chỉnh cho GPON ONT Wi-Fi 6 **VNPT iGate GW040-NS (V1)** trên SoC **Airoha/EcoNet EN7523**, thiết kế theo kiến trúc **Dual-Slot A/B an toàn**:

- **Giữ nguyên 100% U-Boot gốc (`mtd0`), `romfile` (`mtd1`), toàn bộ dữ liệu hiệu chuẩn quang/Wi-Fi (`reservearea`) và Firmware gốc VNPT tại Slot A (`tclinux`) ở chế độ `read-only`**.
- **Chỉ cài OpenWrt vào Slot B (`tclinux_slave`, 30 MiB)** với định dạng **`HDR2` + FIT chuẩn U-Boot gốc** (`fdt@1`, `kernel@1`, `filesystem@1`, `conf@1`) — không cần thay đổi bootloader.
- Hỗ trợ chuyển qua lại giữa **OpenWrt ↔ Firmware gốc VNPT** bằng 1 lệnh (`/sbin/gw040ns-bootflag`, đọc-sửa-ghi trọn **1 eraseblock 128 KiB cô lập `0x06fc0000`** + đối chiếu toàn block bằng `cmp`).
- Cung cấp riêng ảnh **RAM-boot chẩn đoán R7/R8 (`initramfs-kernel.bin`, ~9.29 MiB)** dùng nén XZ (`17.55 MiB < 21.97 MiB` sau giải nén, **dư `+4.42 MiB` dưới `loadaddr=0x81800000`**), **khóa `read-only` 100% cả 10 phân vùng SPI-NAND (gồm cả `bmt_pool` cho `/sbin/gw040ns-bmt-inspect`)**, **vô hiệu hóa cứng phần cứng GPON/BoB/PCIe trong DTB (`status = "disabled"`)**, **loại bỏ hoàn toàn mọi `.ko` GPON & Wi-Fi khỏi rootfs** và khóa cứng `/sbin/gw040ns-bootflag` ở chế độ `status-only`.
- Lưu ý về **EasyMesh (`prplMesh 6.2.0`)**: tích hợp đầy đủ trong **`squashfs-sysupgrade.bin`** (chỉ lược khỏi bản `initramfs` chẩn đoán để giữ dung lượng RAM dưới `21.97 MiB`).

> [!WARNING]
> **Lưu ý quan trọng & Các cổng an toàn P0 trước khi flash (`v1.0.3-gw040ns`)**:
> - Toàn bộ ảnh `v1.0.3-gw040ns` đã vượt qua kiểm thử offline nghiêm ngặt (`verify-hdr2-fit.py`, 44/44 test QEMU ARMv7 BusyBox/`ucode` cho `gw040ns-bmt-inspect` + `gw040ns-bootflag` + `platform_check_image`, kiểm tra giải nén LZMA ARMv7 trực tiếp bằng hàm `lzmaBuffToBuffDecompress` của U-Boot gốc qua Unicorn, và kiểm tra 0 `.ko` GPON/Wi-Fi trong R7 `initramfs`).
> - **Các cổng an toàn P0 chưa xác minh trên bo thật (BẮT BUỘC kiểm tra bằng R7 RAM-boot trước khi ghi Flash)**:
>   1. **EcoNet BMT + RAWB hai tầng**: U-Boot gốc dịch địa chỉ theo 2 tầng (tầng 1 dịch trượt theo `RAWB`, tầng 2 ánh xạ lại theo `BMT`), trong khi `900-airoha-bmt-support.patch` thiếu tầng 1. Chỉ được coi là tuyến tính 1:1 khi `/sbin/gw040ns-bmt-inspect` xác nhận **cả hai** bảng `BMT` (`entries == 0`, checksum hợp lệ) **và** `RAWB` (`bad_blocks == 0`, checksum hợp lệ) trên đủ `128/128` block `bmt_pool`.
>   2. **SPI-NAND ECC Strap (`SCU[0x1fb00284]` BIT(8))**: U-Boot gốc dùng Flash On-Die ECC khi `BIT(8) == 0` và SNFI HW BCH ECC khi `BIT(8) == 1`; driver Linux `spi-airoha-snfi.c` **chỉ hỗ trợ Flash On-Die ECC**. Trước mọi thao tác ghi Flash, phải xác nhận `SCU[0x1fb00284] & 0x100 == 0` và SHA-256 của `bootloader`/`romfile`/`reservearea`/`bootflag` đọc từ R7 RAM-boot khớp byte-for-byte với bản dump gốc.
>   3. **Cửa sổ khởi tạo Laser GPON (`en7571_dcl_start`) trên `sysupgrade`**: Trên bản R7 RAM-boot, `&bob`/`&xpon_phy`/`&xpon` bị `status = "disabled"` và không có `.ko` nên an toàn tuyệt đối. Trên bản `sysupgrade`, dù `gdm2` tắt mặc định, hàm `en7571_probe()` gọi `en7571_init()` → `en7571_dcl_start()` khi `airoha_lddla.ko` tự nạp qua I2C `0x70` mà chưa ràng buộc thứ tự với `phy-airoha-xpon` (GPIO 16 `TX_DIS`) — rút dây nhảy quang khi lần đầu thử nghiệm `sysupgrade` cho tới khi kiểm tra xong O7/O1.
>   4. **Không có cơ chế cứu hộ không UART trong U-Boot gốc (`mtd0`)**: Dịch ngược toàn bộ `uboot.bin` xác nhận **không có nút nhấn GPIO recovery**, **không có HTTP web recovery** (`Uip` chỉ nhận TFTP/TCBulkFW ghi thẳng NAND với race-condition 3 giây), và **không có watchdog rollback sau `bootm`**. **UART 3.3V (`115200 8N1`) là đường phục hồi an toàn duy nhất** — không đổi `bootflag` trên modem Internet chính nếu chưa có UART 3.3V hoặc thiết bị dự phòng.
> - **Nhiệt độ & Quản lý nguồn EN7523 (`v1.0.4-gw040ns`)**: Đã tích hợp driver cảm biến nhiệt độ SoC EN7523 **100% chỉ-đọc** (`402-08-thermal-airoha-add-en7523-support.patch`, `airoha,en7523-thermal` tại `0x1efbd000`, đọc qua `/sys/class/thermal/thermal_zone0/temp`) trên **cả 2 ảnh `sysupgrade` và `initramfs`**. Driver dùng hiệu chuẩn eFuse do BL2 nạp sẵn tại `PTPSPARE0/2` (`0x1efbdf20`/`0x1efbdf28`), lấy trung bình cắt 4/6 mẫu từ `Chip-SCU 0x2f0`, không đụng thanh ghi AVS hay PTP IRQ/trip và **không đặt trip `critical`** để tránh tắt nguồn nhầm. (FW gốc cũng không có `cpufreq`/quạt/throttling SoC; MT7916 tự bảo vệ nhiệt ở firmware MCU Wi-Fi `110°C/120°C`.)
> - **Luôn sao lưu toàn bộ 12 phân vùng MTD (`mtd0..mtd11`)** về máy tính trước khi thao tác. Repository này **KHÔNG** chứa bất kỳ file dump flash, dữ liệu hiệu chuẩn (EEPROM/BoB), firmware độc quyền hay thông tin định danh cá nhân (SN/MAC/PPPoE) nào.

---

## 1. Thông số Phần cứng (Đã xác minh trên phần cứng thật)

| Thành phần | Chi tiết |
|---|---|
| **SoC** | Airoha / EcoNet **EN7523** (Dual-Core ARM Cortex-A53 chạy 32-bit ARMv7) |
| **RAM** | **512 MiB** DDR3 (khả dụng ~480 MiB) |
| **Flash** | **128 MiB** SPI-NAND (128 KiB eraseblock, 16 MiB cuối `0x07000000..0x08000000` dành cho BMT pool) |
| **Switch** | MediaTek **MT7530** tích hợp (MMIO DSA, 4× GbE LAN `lan1..lan4`) |
| **Wi-Fi 6** | MediaTek **MT7916** DBDC AX3000 (PCIe, RF EEPROM tại `reservearea + 0x4c000`, `chip_id=0x7916`) |
| **Quang (BOSA/BoB)** | **EN7571** LDD/LA qua I2C `0x70` (calibration `512 B` tại `reservearea + 0x140477`, magic `0x07050701` tại `+0x94`) |
| **GPIO TX-Disable** | **GPIO 16** (`ACTIVE_HIGH`, tách biệt hoàn toàn khỏi nhóm `pon_pins`) |
| **Bootloader gốc** | ATF BL2/BL32 + U-Boot `G040E500000003` (`mtd0`, 512 KiB, U-Boot env tại `0x7c000`) |

---

## 2. Trạng thái các Mốc Hoàn thiện (R1 – R6)

| Mốc | Nội dung | Trạng thái |
|---|---|---|
| **R1 — Nền tảng phần cứng (`v1.0.4`)** | DTS chuẩn GW040-NS (`reservearea=0x06dc0000`, `bob@140477`, `mt7916@4c000`, đúng toàn bộ GPIO/LED/nút nhấn từ `7529_62led.conf`), DSA 4 cổng LAN, **cảm biến nhiệt độ CPU EN7523 chỉ-đọc** (`402-08`, `airoha,en7523-thermal`, `/sys/class/thermal/thermal_zone0/temp`) | **Hoàn tất (`v1.0.4-gw040ns`)** |
| **R2 — GPON/OMCI an toàn** | Patch `950-12` (**fail-closed O7 tuyệt đối** — khóa phát laser vô thời hạn nếu thiếu SN hoặc BoB calibration hợp lệ), `950-13` (tối ưu O3–O5, chống EN7571 latch-off, watchdog tự phục hồi 120s→960s, mã hóa OMCC), OMCI `0x007f` (đủ 7 model), `omci-agent` + `luci-app-omci` | **Hoàn tất (đã kiểm thử build & QEMU)** |
| **R3 — Dual-Slot & An toàn Boot (`v1.0.3`)** | Đóng gói `HDR2` + FIT chuẩn U-Boot gốc (`fdt@1`, `kernel@1`, `filesystem@1`, `conf@1`), `openwrt,fit-offset=<0x100>`, **sửa lỗi P0-1 panic Slot B** bằng `CONFIG_CMDLINE_EXTEND=y` + `CONFIG_CMDLINE="root= rootfstype=squashfs,jffs2"` (vô hiệu hóa `root=/dev/mtdblock6` do U-Boot gốc chèn trong khi giữ nguyên `ethaddr=`/`bootflag=`), kiểm định cứng `HDR2` + FIT + CRC32 đảo + `<= 30 MiB` trong `platform.sh`, thu gọn `bootflag` còn **1 eraseblock 128 KiB (`0x06fc0000`)** + `/sbin/gw040ns-bootflag` khóa `status-only` trên RAM-boot, `/sbin/gw040ns-bmt-inspect` viết lại bằng `ucode` (fail-closed, kiểm tra checksum `BMT`/`RAWB` khớp byte-for-byte U-Boot gốc, quét đủ 128/128 block, in SHA-256 4 phân vùng gốc), R7 `initramfs` nén XZ (`17.55 MiB < 21.97 MiB`) khóa 10/10 MTD `read-only`, tắt `&xpon`/`&xpon_phy`/`&bob`/`&pcie0`/`&pcie1` và **0 `.ko` GPON/Wi-Fi** | **Hoàn tất (`v1.0.3-gw040ns` — 44/44 QEMU + Unicorn LZMA PASS)** |
| **R4 — Kiểm thử quang thực tế** | Đo kiểm O1→O5, OMCI với OLT VNPT (ZTE/Huawei), VLAN/PPPoE và MT7916 trên bo thật | **Cần test trên máy thật** |
| **R5 — Hiệu năng & Offload** | Patch `950-14`: QDMA RX ring 0 (`512→1024`), ring 4 (`16→128`), tham số `airoha_eth.en7523_offload` kiểm soát PPE hardware offload, đệm 20 byte ONU2-G Equipment ID, tích hợp `bridger` (BPF fast-path) | **Hoàn tất** |
| **R6 — Userspace Full** | `wpad-openssl` (Multi-PSK / Dynamic VLAN), `prplmesh 6.2.0` (EasyMesh Controller/Agent), `usteer` + LuCI, `mwan3` + LuCI, `/sbin/gw040ns-wanport` (chuyển `lan1` thành WAN2), `luci-ssl`, `ethtool`, `tcpdump-mini`, `iperf3`, `i2c-tools` | **Hoàn tất (đã kiểm thử QEMU)** |

---

## 3. Tải Firmware (Releases)

Tải trực tiếp tại trang **[GitHub Releases](https://github.com/gianguyen14/gw040ns-openwrt/releases)**:

- `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` (~14.75 MiB): Ảnh chính để flash vào **Slot B (`tclinux_slave`)** và dùng cho mọi lần `sysupgrade` sau này trên LuCI. Còn trống ~15.25 MiB cho `/overlay`.
- `openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin` (~9.29 MiB, giải nén `17.55 MiB < 21.97 MiB`): Ảnh chẩn đoán R7 chạy tạm trên RAM (qua UART/TFTP), khóa 10/10 MTD `read-only`, tắt GPON/BoB/PCIe trong DTB và không đóng gói `.ko` GPON/Wi-Fi.
- `SHA256SUMS` & `openwrt-airoha-en7523-vnpt_gw040-ns.manifest`: Checksum và danh sách gói cài sẵn.

---

## 4. Tài liệu Kỹ thuật Chi tiết

- [docs/hardware-and-flash.md](docs/hardware-and-flash.md) — Bản đồ phần cứng EN7523/EN7571/MT7916, bảng phân vùng 128 MiB SPI-NAND, offset calibration & bảng GPIO.
- [docs/bootloader-and-recovery.md](docs/bootloader-and-recovery.md) — Cơ chế U-Boot gốc (`G040E500000003`), định dạng `HDR2` + FIT, cơ chế `bootflag` auto-rollback và cứu hộ LAN TFTP không cần UART.
- [docs/gpon-omci-and-patches.md](docs/gpon-omci-and-patches.md) — Phân tích chi tiết các bản vá GPON/OMCI/PPE (`950-12`, `950-13`, `950-14`) và hướng dẫn kích hoạt quang an toàn.
- [docs/installation-and-rollback.md](docs/installation-and-rollback.md) — Hướng dẫn từng bước sao lưu, flash Slot B, quay về FW gốc bằng 1 lệnh (`gw040ns-bootflag stock`) và cứu hộ TFTP.
- [docs/mesh-multiwan-ppsk.md](docs/mesh-multiwan-ppsk.md) — Hướng dẫn cấu hình EasyMesh (`prplmesh`), Roaming (`usteer`), 1 SSID phân tách VLAN theo mật khẩu (`wpad-openssl` PPSK), Multi-WAN (`gw040ns-wanport` + `mwan3`) và `bridger`.

---

## 5. Tự Biên dịch từ Mã nguồn (Reproducible Build)

Yêu cầu máy Linux (Debian/Ubuntu) đã cài đủ gói build OpenWrt cơ bản (`build-essential`, `git`, `python3`, `device-tree-compiler`, `swig`, `unzip`, `zstd`, `libncurses-dev`, `gawk`, `file`, `rsync`).

```bash
git clone https://github.com/gianguyen14/gw040ns-openwrt.git
cd gw040ns-openwrt

# 1. Clone OpenWrt (đúng commit gốc 9b95be917b), cập nhật feeds và áp overlay + config
./scripts/apply-overlay.sh

# 2. Biên dịch 2 lượt sạch (sysupgrade HDR2-FIT + initramfs) và tự động kiểm tra ảnh
./scripts/build.sh
```

Kiểm tra nhanh bất kỳ file `sysupgrade.bin` nào bằng công cụ offline đi kèm:
```bash
python3 ./scripts/verify-hdr2-fit.py releases/gw040-ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin
```

---

## 6. Ghi nhận & Tham khảo Cộng đồng

Dự án kế thừa và tổng hợp nhiều nghiên cứu quý giá từ cộng đồng OpenWrt Airoha/EN7523:
- [realldz/econet-42x6-openwrt](https://github.com/realldz/econet-42x6-openwrt) — Nền tảng EN7523 kernel 6.18, xPON/OMCI stack, `omci-agent` & `luci-app-omci`.
- [ResearcherPT/openwrt-gw040ns](https://github.com/ResearcherPT/openwrt-gw040ns) & [ResearcherPT/vnptmodemresearch](https://github.com/ResearcherPT/vnptmodemresearch) — Nghiên cứu phần cứng, `reservearea` và firmware VNPT GW040-NS.
- [idiazraz/alphawrt-gn630e](https://github.com/idiazraz/alphawrt-gn630e) & [idiazraz/gn630v-alphawrt](https://github.com/idiazraz/gn630v-alphawrt) — Các bản vá GPON EN7571, O3–O5, OMCC encryption, PPE offload và RX ring.
- [Ming2k8-Coder/GW040-NS_openwrt](https://github.com/Ming2k8-Coder/GW040-NS_openwrt) — Nghiên cứu cộng đồng GW040-NS.
