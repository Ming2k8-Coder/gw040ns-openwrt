<div align="center">

# VNPT iGate GW040-NS — OpenWrt (`EN7523` + `EN7571`)

**Tiếng Việt** · [English](README.en.md)

[![Latest Release](https://img.shields.io/github/v/release/gianguyen14/gw040ns-openwrt?label=Release)](https://github.com/gianguyen14/gw040ns-openwrt/releases/latest)
[![CI Verify](https://github.com/gianguyen14/gw040ns-openwrt/actions/workflows/ci-verify.yml/badge.svg)](https://github.com/gianguyen14/gw040ns-openwrt/actions/workflows/ci-verify.yml)
[![Kernel](https://img.shields.io/badge/Linux-6.18.54-blue)](https://github.com/gianguyen14/gw040ns-openwrt)
[![SoC](https://img.shields.io/badge/SoC-Airoha%20EN7523-informational)](docs/hardware-and-flash.md)

Firmware **OpenWrt (Linux 6.18.54)** hoàn chỉnh cho GPON ONT **VNPT iGate GW040-NS (V1)** — đã xác minh **GPON O5 + OMCI `generic` + PPPoE IPv4/IPv6** trên phần cứng thật (`gw040ns-validate`: `PASS=9, WARN=0, FAIL=0`).

[Tải Firmware](#-tải-firmware-v120-gw040ns) · [Phần cứng](#-thông-số-phần-cứng) · [Cài đặt nhanh](#-thiết-lập-nhanh-gpon--pppoe-vnpt) · [Tài liệu](docs/hardware-and-flash.md)

</div>

> [!IMPORTANT]
> **An toàn Dual-Slot A/B:** Giữ nguyên `mtd0` (U-Boot), `romfile`, `reservearea` (EEPROM Wi-Fi/quang) và firmware gốc VNPT tại **Slot A (`tclinux`)** ở chế độ `read-only`. OpenWrt chỉ ghi vào **Slot B (`tclinux_slave`, 30 MiB)** và quay về firmware gốc bằng 1 lệnh: `gw040ns-bootflag stock`.

---

## 📦 Tải Firmware (`v1.2.0-gw040ns`)

| Tệp | Mục đích | SHA-256 |
| :--- | :--- | :--- |
| **[sysupgrade.bin](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin)** | Ảnh chính (~14.75 MiB, `HDR2`+FIT) cho Slot B | `fe10e4dc611a...8f97d2` |
| [patches-6.18.tar.gz](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-v1.2.0-patches-6.18.tar.gz) | Chuỗi patch kernel `6.18.54` (`950-01`..`950-39`) | `09a01034b87d...88e103` |
| [optimization-report.md](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/v1.2.0-optimization-report.md) | Báo cáo kỹ thuật & ma trận phần cứng | `e819f6c034c6...f74431` |
| [validate-v1.2.0.sh](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/gw040ns-validate-v1.2.0.sh) | Script kiểm chứng phần cứng (`/usr/sbin/gw040ns-validate`) | `89811323b580...9c271d` |
| [SHA256SUMS](https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/SHA256SUMS) | Checksum đầy đủ toàn bộ release | — |

---

## 🧩 Thông số Phần cứng

| Thành phần | Phần cứng | Trạng thái (`v1.2.0`) |
| :--- | :--- | :--- |
| **SoC** | Airoha/EcoNet **EN7523** (Dual Cortex-A53 ARMv7) | ✅ Full + `thermal_zone0` |
| **RAM** | **512 MiB** DDR3 (~480 MiB khả dụng) | ✅ `nf_conntrack_max=32768` |
| **Flash** | **128 MiB** SPI-NAND (On-Die ECC) | ✅ Dual-Slot A/B (`30 MiB` Slot B) |
| **Switch LAN** | MediaTek **MT7530** (`lan1..lan4` GbE DSA) | ✅ Hardware FDB/VLAN offload |
| **Wi-Fi 6** | MediaTek **MT7916** AX3000 DBDC (`pcie0`) | ✅ `mt7915e` + EEPROM `+0x4c000` |
| **Quang GPON** | **EN7571** BoB (I2C `0x70`) + xPON MAC/PHY | ✅ **O5 + OMCI + PPPoE** + R10 fail-closed |
| **LEDs & Nút** | 4 GPIO LEDs + 2 Wi-Fi LEDs + 3 nút | ✅ `gw040ns-gpon-guard` + `mt76` |

---

## 🛡️ An toàn & Tối ưu Dataplane

- **Fail-closed quang học (R9/R10):** Giữ laser tắt nếu thiếu calibration EN7571 (`+0x140477`) hoặc chưa có GPON Serial; tự khóa TX khi cảnh báo công suất/bias cao.
- **Boot an toàn (`START=99`):** `en7523_allow_ext_preamble=0` lúc boot để LAN/SSH/LuCI luôn lên trước; crash-sentinel 15 giây tự chuyển Safe Mode nếu treo.
- **Bảo vệ `/overlay`:** Tự chuyển `ramoverlay` nếu JFFS2 lỗi I/O sau mất điện đột ngột — không xóa cấu hình người dùng.
- **Chống deadlock Flowtable:** Từ chối `TC_SETUP_BLOCK` trên `eth1` (`flow_offloading=1`, `flow_offloading_hw=0`).

<details>
<summary><b>Chi tiết tối ưu Dataplane (<code>950-32</code>..<code>950-39</code>)</b></summary>

| Patch | Tối ưu | Xác minh |
| :--- | :--- | :--- |
| `950-32` | Khởi tạo GPON S1 Sleep Window (`0x3a8=0xffffffff`) | Phần cứng |
| `950-33` | Sửa bucket shift WAN egress trTCM (`CBS=5`, `PBS=6`) | Phần cứng |
| `950-34` | Xuất 6 thanh ghi QDMA/PSE qua `ethtool -S eth1` | Phần cứng |
| `950-35` | WAN BQL `min_limit=32768`, cô lập OMCI `skip_bql`, `dma_wmb()` | Phần cứng |
| `950-36` | Per-subqueue TX completion batching ngoài `q->lock` | Phần cứng + C test |
| `950-37` | GPON service classifier **RCU O(1)** (`vid_map[0..4095]`) | Phần cứng + C test |
| `950-38` | Chuyển 25 TX counters sang per-CPU `u64_stats_sync` | Phần cứng |
| `950-39` | `dma_sync_single_for_cpu` đúng độ dài gói RX (~90% ít invalidation hơn) | Phần cứng |

</details>

---

## ⚡ Thiết lập Nhanh (GPON + PPPoE VNPT)

```sh
# 1. Đặt GPON Serial (in ở mặt đáy modem: VNPTxxxxxxxx)
uci set omci.main.serial='VNPTxxxxxxxx'
uci set omci.main.vendor_id='VNPT'
uci set omci.main.olt_profile='generic'
uci commit omci
omcictl apply
/etc/init.d/gw040ns-gpon restart

# 2. Kiểm tra O5 & VLAN do OLT cấp (ví dụ eth1.226)
omcictl status | grep -E 'state|agent-operational|olt-profile|bosa-alarms'
dmesg | grep -E 'OMCI Class 171|GEM port' | tail -n 20

# 3. Cấu hình PPPoE WAN trên eth1.226
uci set network.wan=interface
uci set network.wan.proto='pppoe'
uci set network.wan.device='eth1.226'
uci set network.wan.username='<user_pppoe>'
uci set network.wan.password='<pass_pppoe>'
uci commit network && /etc/init.d/network restart
```
