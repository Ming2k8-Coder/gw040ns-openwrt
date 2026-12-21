<div align="center">

<p>
  <img src="docs/assets/igate-logo.png" alt="VNPT iGate" height="56" align="middle" />
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="docs/assets/openwrt-logo.png" alt="OpenWrt" height="64" align="middle" />
</p>

# VNPT iGate GW040-NS — OpenWrt (`EN7523` + `EN7571`)

**Tiếng Việt** · [English](README.en.md)

[![Latest Release](https://img.shields.io/github/v/release/gianguyen14/gw040ns-openwrt?label=Release)](https://github.com/gianguyen14/gw040ns-openwrt/releases/latest)
[![CI Verify](https://github.com/gianguyen14/gw040ns-openwrt/actions/workflows/ci-verify.yml/badge.svg)](https://github.com/gianguyen14/gw040ns-openwrt/actions/workflows/ci-verify.yml)
[![Kernel](https://img.shields.io/badge/Linux-6.18.54-blue)](https://github.com/gianguyen14/gw040ns-openwrt)
[![SoC](https://img.shields.io/badge/SoC-Airoha%20EN7523-informational)](docs/hardware-and-flash.md)

Firmware **OpenWrt (Linux 6.18.54)** hoàn chỉnh cho GPON ONT **VNPT iGate GW040-NS (V1)** — đã xác minh **GPON O5 + OMCI `generic` + PPPoE IPv4/IPv6** trên phần cứng thật (`gw040ns-validate`: `PASS=9, WARN=0, FAIL=0`).

[Tải Firmware](#-tải-firmware-v120-gw040ns) · [Phần cứng](#-thông-số-phần-cứng) · [Cài đặt nhanh](#-thiết-lập-nhanh-gpon--pppoe-vnpt) · [Build](#-reproducible-build) · [Changelog](CHANGELOG.md) · [Tài liệu](docs/hardware-and-flash.md)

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

---

## 🛠️ Reproducible Build

```sh
git clone --object-format=sha256 https://github.com/gianguyen14/gw040ns-openwrt.git
cd gw040ns-openwrt
./scripts/build.sh
```

Xem chi tiết tùy chọn `ramboot` và CI verification tại [.github/workflows/build-firmware.yml](.github/workflows/build-firmware.yml) và [.github/workflows/ci-verify.yml](.github/workflows/ci-verify.yml).

---

## 🤝 Đóng góp & Contributors

Mọi đóng góp về kernel patch, tối ưu OMCI/GPON, hoặc tài liệu đều được hoan nghênh qua Pull Request.

<a href="https://github.com/gianguyen14/gw040ns-openwrt/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=gianguyen14/gw040ns-openwrt" alt="Contributors" />
</a>

---

## 📄 Giấy phép

Phát hành theo giấy phép **[MIT License](LICENSE)** (riêng phần kernel patch & overlay tuân theo `GPL-2.0-or-later` của nhân Linux/OpenWrt).
