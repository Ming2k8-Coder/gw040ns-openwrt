# OpenWrt cho VNPT iGate GW040-NS (V1 — Airoha/EcoNet EN7523)

Dự án xây dựng bản **OpenWrt (Linux 6.18.54)** hoàn chỉnh cho GPON ONT Wi-Fi 6 **VNPT iGate GW040-NS (V1)** trên SoC **Airoha/EcoNet EN7523**, thiết kế theo kiến trúc **Dual-Slot A/B an toàn**:

- **Giữ nguyên 100% U-Boot gốc (`mtd0`), `romfile` (`mtd1`), toàn bộ dữ liệu hiệu chuẩn quang/Wi-Fi (`reservearea`) và Firmware gốc VNPT tại Slot A (`tclinux`) ở chế độ `read-only`**.
- **Chỉ cài OpenWrt vào Slot B (`tclinux_slave`, 30 MiB)** với định dạng **`HDR2` + FIT chuẩn U-Boot gốc** (`fdt@1`, `kernel@1`, `filesystem@1`, `conf@1`) — không cần thay đổi bootloader.
- Hỗ trợ chuyển qua lại giữa **OpenWrt ↔ Firmware gốc VNPT** bằng 1 lệnh (`/sbin/gw040ns-bootflag`, đọc-sửa-ghi trọn **1 eraseblock 128 KiB cô lập `0x06fc0000`** + đối chiếu toàn block bằng `cmp`).
- Cung cấp riêng ảnh **RAM-boot chẩn đoán R7/R8 (`initramfs-kernel.bin`, ~9.29 MiB)** dùng nén XZ (`17.55 MiB < 21.97 MiB` sau giải nén, **dư `+4.42 MiB` dưới `loadaddr=0x81800000`**), **khóa `read-only` 100% cả 10 phân vùng SPI-NAND (gồm cả `bmt_pool` cho `/sbin/gw040ns-bmt-inspect`)**, **vô hiệu hóa cứng phần cứng GPON/BoB/PCIe trong DTB (`status = "disabled"`)**, **loại bỏ hoàn toàn mọi `.ko` GPON & Wi-Fi khỏi rootfs** và khóa cứng `/sbin/gw040ns-bootflag` ở chế độ `status-only`.
- Lưu ý về **EasyMesh (`prplMesh 6.2.0`)**: tích hợp đầy đủ trong **`squashfs-sysupgrade.bin`** (chỉ lược khỏi bản `initramfs` chẩn đoán để giữ dung lượng RAM dưới `21.97 MiB`).

> [!WARNING]
> **Lưu ý quan trọng & Các cổng an toàn (`v1.0.5-gw040ns` — R9 TX Safety Hardened)**:
> - Toàn bộ ảnh `v1.0.5-gw040ns` đã đồng bộ **đầy đủ 43 bản vá EN7523/xPON/R2/R5/R9/Thermal** vào `overlay/target/linux/airoha/patches-6.18/` (khớp 100% với binary phát hành), vượt qua `138/138` kmod `vermagic=6.18.54`, kiểm tra trực tiếp symbol/string R9 bên trong SquashFS, `HDR2`+`FIT`+`CRC32` và kiểm tra zero-leak.
> - **Đã xác minh trên phần cứng thật (qua `sys memrl` trên SSH gốc)**:
>   - **SPI-NAND ECC Strap (`0x1fb00284 = 0x0203e80e`, `BIT(8) == 0`)**: **Flash On-Die ECC**, khớp 100% với `spi-airoha-snfi.c`; `0x1fa10114 = 0x6` → chạy **DMA SPI-NAND tốc độ đầy đủ**.
>   - **Cảm biến nhiệt EN7523 (`402-08`)**: Công thức eFuse `PTPSPARE0/2` khớp sát số đo live (`72.5°C` vs `73.3°C`).
> - **Đã vá triệt để trong R9 (`v1.0.5-gw040ns` — đóng đủ 14/14 hạng mục audit tĩnh GPON)**:
>   - **`950-15` (`airoha_lddla` / `en7571`)**: Không khởi động DCL trong `en7571_probe()` (#1); kiểm tra đầy đủ lỗi I2C trong `en7571_reg_init/dcl/safe/rogue` (#4); `state->ready` gắn chặt với `bob_valid && !i2c_failed && !tx_fault_latched` (#5); bỏ `en7571_rogue_clear()` tự động khi probe và giới hạn rearm tối đa 3 lần (#6); thêm `en7571_shutdown()` khóa DCL khi tắt/reboot (#7); tự khóa cứng TX sau 2 lần liên tiếp báo `TX_HIGH_POWER` / `TX_HIGH_BIAS` (#14).
>   - **`950-16` (`phy-airoha-xpon` & `airoha_xpon`)**: Giữ `TX_DISABLE` khóa trong `phy_power_on()` và dời `airoha_xpon_tx_enable(true)` xuống **sau** `gpon_prepare_hardware()`, `gpon_dev_init()` và nạp Serial (#2); thêm `.shutdown` cho cả PHY và MAC (#7); kiểm tra `ready`/`!tx_fault`/`calibrated` trước khi mở TX và lập tức khóa `TX_DISABLE` khi telemetry báo cảnh báo TX cao (#14).
>   - **`950-17` (`net/xpon/omci/profiles.c`)**: Tắt mặc định `OMCI_OLT_QUIRK_FAKE_UNSUPPORTED_SUCCESS` để không phản hồi thành công giả với ME/CTC/LOID không hỗ trợ (#12).
> - **Hai giới hạn phần cứng còn lại**:
>   1. **EcoNet BMT + RAWB hai tầng**: Chỉ được coi là tuyến tính 1:1 khi xác nhận cả `BMT` (`entries == 0`) và `RAWB` (`bad_blocks == 0`).
>   2. **Không có cứu hộ không UART trong U-Boot gốc (`mtd0`)**: **UART 3.3V (`115200 8N1`) là đường phục hồi an toàn duy nhất** — không đổi `bootflag` trên modem Internet chính nếu chưa có UART 3.3V hoặc thiết bị dự phòng.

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
| **R2 — GPON/OMCI an toàn** | Patch `950-12` (fail-closed O7 tuyệt đối), `950-13` (O3–O5, bit-delay, watchdog 120s→960s, OMCC crypto), **`950-15`/`950-16`/`950-17` (R9: khóa TX khi probe, kiểm tra lỗi I2C, giới hạn rogue clear, `.shutdown`, khóa TX khi alarm cao, tắt OMCI fake-success)**, đã đồng bộ đầy đủ 43 patch lên GitHub | **Hoàn tất (`v1.0.5-gw040ns`)** |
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
