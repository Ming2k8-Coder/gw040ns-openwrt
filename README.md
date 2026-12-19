# OpenWrt cho VNPT iGate GW040-NS (V1 — Airoha/EcoNet EN7523)

Dự án xây dựng bản **OpenWrt (Linux 6.18.54)** hoàn chỉnh cho GPON ONT Wi-Fi 6 **VNPT iGate GW040-NS (V1)** trên SoC **Airoha/EcoNet EN7523**, thiết kế theo kiến trúc **Dual-Slot A/B an toàn**:

- **Giữ nguyên 100% U-Boot gốc (`mtd0`), `romfile` (`mtd1`), toàn bộ dữ liệu hiệu chuẩn quang/Wi-Fi (`reservearea`) và Firmware gốc VNPT tại Slot A (`tclinux`) ở chế độ `read-only`**.
- **Chỉ cài OpenWrt vào Slot B (`tclinux_slave`, 30 MiB)** với định dạng **`HDR2` + FIT chuẩn U-Boot gốc** (`fdt@1`, `kernel@1`, `filesystem@1`, `conf@1`) — không cần thay đổi bootloader.
- Hỗ trợ chuyển qua lại giữa **OpenWrt ↔ Firmware gốc VNPT** bằng 1 lệnh (`/sbin/gw040ns-bootflag`, đọc-sửa-ghi trọn **1 eraseblock 128 KiB cô lập `0x06fc0000`** + đối chiếu toàn block bằng `cmp`).
- Cung cấp riêng ảnh **RAM-boot chẩn đoán R7/R8 (`initramfs-kernel.bin`)** dùng nén XZ (`< 21.97 MiB` sau giải nén, **không chồng lấn `loadaddr=0x81800000`**), **khóa `read-only` 100% cả 10 phân vùng SPI-NAND (gồm cả `bmt_pool` để `/sbin/gw040ns-bmt-inspect` kiểm tra BMT/BBT)** và **tắt tự nạp GPON/Wi-Fi khi khởi động** để test thủ công từng bước.
- Lưu ý về **EasyMesh (`prplMesh 6.2.0`)**: tích hợp đầy đủ trong **`squashfs-sysupgrade.bin`** (chỉ lược khỏi bản `initramfs` chẩn đoán để giữ dung lượng RAM dưới `21.97 MiB`).

> [!WARNING]
> **Lưu ý quan trọng trước khi flash**:
> - Toàn bộ ảnh thành phẩm đã vượt qua kiểm thử offline (`verify-hdr2-fit.py` kiểm tra `HDR2`, FIT, giới hạn RAM `< 0x81800000`, `mtdsplit_fit`, `fwtool`, 138 module kernel không thiếu symbol, và chạy live trên QEMU ARMv7).
> - **Chưa có auto-rollback nếu Linux treo sau `bootm`**, và cơ chế TFTP 3 giây của U-Boot gốc có giới hạn race-condition (xem [docs/bootloader-and-recovery.md](docs/bootloader-and-recovery.md)). **Không khuyến nghị đổi `bootflag` trên modem Internet chính nếu chưa có UART 3.3V hoặc thiết bị dự phòng.**
> - **Luôn sao lưu toàn bộ 12 phân vùng MTD (`mtd0..mtd11`)** về máy tính trước khi thao tác.
> - Repository này **KHÔNG** chứa bất kỳ file dump flash, dữ liệu hiệu chuẩn (EEPROM/BoB), firmware độc quyền hay thông tin định danh cá nhân (SN/MAC/PPPoE) nào.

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
| **R1 — Nền tảng phần cứng** | DTS chuẩn GW040-NS (`reservearea=0x06dc0000`, `bob@140477`, `mt7916@4c000`, đúng toàn bộ GPIO/LED/nút nhấn từ `7529_62led.conf`), DSA 4 cổng LAN | **Hoàn tất** |
| **R2 — GPON/OMCI an toàn** | Patch `950-12` (**fail-closed O7 tuyệt đối** — khóa phát laser vô thời hạn nếu thiếu SN hoặc BoB calibration hợp lệ), `950-13` (tối ưu O3–O5, chống EN7571 latch-off, watchdog tự phục hồi 120s→960s, mã hóa OMCC), OMCI `0x007f` (đủ 7 model), `omci-agent` + `luci-app-omci` | **Hoàn tất (đã kiểm thử build & QEMU)** |
| **R3 — Dual-Slot & An toàn Boot** | Đóng gói `HDR2` + FIT chuẩn U-Boot gốc (`fdt@1`, `kernel@1`, `filesystem@1`, `conf@1`), `openwrt,fit-offset=<0x100>`, `CONFIG_MANGLE_BOOTARGS=y`, thu gọn `bootflag` còn **1 eraseblock 128 KiB (`0x06fc0000`)** + `/sbin/gw040ns-bootflag`, ảnh RAM-boot `initramfs` nén XZ `< 21.97 MiB` khóa 100% MTD `read-only` | **Hoàn tất (đã kiểm chứng trên `mtd0` & giới hạn RAM `0x81800000`)** |
| **R4 — Kiểm thử quang thực tế** | Đo kiểm O1→O5, OMCI với OLT VNPT (ZTE/Huawei), VLAN/PPPoE và MT7916 trên bo thật | **Cần test trên máy thật** |
| **R5 — Hiệu năng & Offload** | Patch `950-14`: QDMA RX ring 0 (`512→1024`), ring 4 (`16→128`), tham số `airoha_eth.en7523_offload` kiểm soát PPE hardware offload, đệm 20 byte ONU2-G Equipment ID, tích hợp `bridger` (BPF fast-path) | **Hoàn tất** |
| **R6 — Userspace Full** | `wpad-openssl` (Multi-PSK / Dynamic VLAN), `prplmesh 6.2.0` (EasyMesh Controller/Agent), `usteer` + LuCI, `mwan3` + LuCI, `/sbin/gw040ns-wanport` (chuyển `lan1` thành WAN2), `luci-ssl`, `ethtool`, `tcpdump-mini`, `iperf3`, `i2c-tools` | **Hoàn tất (đã kiểm thử QEMU)** |

---

## 3. Tải Firmware (Releases)

Tải trực tiếp tại trang **[GitHub Releases](https://github.com/gianguyen14/gw040ns-openwrt/releases)**:

- `openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin` (~14.75 MiB): Ảnh chính để flash vào **Slot B (`tclinux_slave`)** và dùng cho mọi lần `sysupgrade` sau này trên LuCI. Còn trống >15.2 MiB cho `/overlay`.
- `openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin` (~15 MiB): Ảnh chạy tạm trên RAM (qua UART/TFTP) không ghi Flash.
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
