# OpenWrt Table of Hardware (ToH) Submission Draft — VNPT iGate GW040-NS

> **Status**: Draft ready for submission to the OpenWrt Wiki Table of Hardware once Series 01–05 are accepted into `openwrt/openwrt` (or as a community hardware documentation page).

---

## 1. OpenWrt Wiki `dataentry` Template

```dokuwiki
---- dataentry techdata ----
Device Type_devicetype                    : WiFi Router # GPON ONT
Brand                                     : VNPT
Model                                     : iGate GW040-NS
Version                                   : V1
FCCID_urls                                :
Availability_availability                 : Available 2026
OWrt Supported Since Rev_hidden           :
OWrt Supported Since Rel_hidden           :
OWrt Supported Current Rel_hidden         : SNAPSHOT (out-of-tree v1.2.0-gw040ns; upstream PR staged)
OWrt Unsupported_hidden                   : Hardware NAT (EN7523 PPE/NPU), Wi-Fi WED; GPON/OMCI is out-of-tree experimental
Target_target                             : airoha
Subtarget                                 : en7523
Instruction Set_hidden                    : ARMv7
Sub Instruction Set_hidden                : Cortex-A7 (Cortex-A53 running 32-bit ARMv7)
Package architecture_pkg-arch             : arm_cortex-a7_neon-vfpv4
Bootloader_bootloader                     : U-Boot (G040E500000003, ATF BL2/BL32, HDR2+FIT)
CPU                                       : Airoha EN7523
CPU Cores_#                               : 2
CPU MHz                                   : 900
Flash MB_flashmb                          : 128NAND
RAM MB_rammb                              : 512
Ethernet 100M ports_#                     :
Ethernet Gbit ports_#                     : 4
Ethernet 2.5Gbit ports_#                  :
Switch                                    : MediaTek MT7530 (integrated MMIO DSA)
VLAN_yesno                                : Yes
Modem_modem                               : GPON (Airoha EN7571 BoB, out-of-tree experimental)
Comments network ports_                   : 4x GbE LAN (lan1..lan4) + SC/APC GPON optical port (eth1 GDM2)
WLAN Hardware                             : MediaTek MT7916 (DBDC, PCIe 14c3:7906 + 14c3:790a)
WLAN 2.4GHz                               : b/g/n/ax
WLAN 5.0GHz                               : a/n/ac/ax
WLAN 6.0GHz                               :
WLAN 60GHz                                :
WLAN 2.4GHz MIMO                          : 2x2:2
WLAN 5.0GHz MIMO                          : 2x2:2
WLAN Driver                               : mt76 (mt7915e)
WLAN Comments_                            : Factory RF EEPROM at reservearea +0x4c000 (4096 B, chip_id 0x7916)
Detachable Antennas_#                     :
Bluetooth_bluetooth                       :
USB ports_#                               :
SATA ports_#                              :
Audio ports_                              :
Phone ports_#                             :
Serial_yesno                              : Yes
Serial connection parameters_serialparam  : 115200 / 8N1 (3.3V TTL)
JTAG_yesno                                :
LED count_#                               : 6
Button count_#                            : 3
GPIOs_                                    : Reset(0), Internet(1), LOS(6), PON(10), WPS(11), TX_DISABLE(16), Wi-Fi btn(26), Power(27)
Power Supply                              : 12 VDC, 1.5 A
OpenWrt Device Page_page                  :
Device Techdata_hidden                    : View/Edit data
OWrt Forum Topic URL_url                  :
WikiDevi URL_url                          :
OEM Device Homepage URL_url               :
Firmware OEM Stock URL_url                :
Firmware OpenWrt Install URL_url          : https://github.com/gianguyen14/gw040ns-openwrt/releases/tag/v1.2.0-gw040ns
Firmware OpenWrt Upgrade URL_url          : https://github.com/gianguyen14/gw040ns-openwrt/releases/download/v1.2.0-gw040ns/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin
Picture_img                               :
Comments_                                 : Dual-slot A/B SPI-NAND (Slot A stock RO, Slot B OpenWrt 30 MiB). Failsafe active on LAN 1 only.
----
```

---

## 2. Detailed Hardware Verification Matrix

| Feature | Status | Verification Evidence |
|---|---|---|
| Dual-Slot A/B Boot (`tclinux_slave`, `HDR2`+FIT) | **Physically validated** | Boots from stock U-Boot `G040E500000003`, `gw040ns-bootflag` verified |
| 128 MiB SPI-NAND On-Die ECC + 7 RO Stock Partitions | **Physically validated** | `gw040ns-validate` Check 9 PASS, `verify-hdr2-fit.py` 5/5 PASS |
| MT7530 4× GbE DSA Switch (`lan1..lan4`) | **Physically validated** | Hardware L2 switching active; LAN 1 verified for OpenWrt Failsafe |
| MT7916 AX3000 DBDC Wi-Fi 6 (Factory EEPROM `+0x4c000`) | **Physically validated** | Local iPerf3 387/430 Mbps; Internet >300 Mbps UL; zero default-EEPROM fallback |
| EN7523 Read-Only Thermal Sensor (`thermal_zone0`) | **Physically validated** | Reads factory eFuse calibration & Chip-SCU TADC |
| 4 GPIO LEDs + 2 MT7916 Wi-Fi LEDs + 3 Buttons | **Physically validated** | GPIO mapping verified against live hardware & stock `led_def` |
| EN7571 BoB Optical Frontend (`0x70`, `+0x140477`) | **Physically validated** | `calibrated=1`, DDMI telemetry active, 0 BOSA alarms, R10 fail-closed active |
| Native GPON O5 + OMCI (`generic` profile) + PPPoE | **Physically validated on VNPT Nokia ISAM (`ALCL`)** | O5 stable, OMCI 400/400 & 399/399 RX/TX, Class 171 `eth1.226`, IPv4+IPv6 ping 0% loss |
| QDMA BQL (`950-35`) + Batching (`950-36`) + RCU (`950-37`) + Per-CPU (`950-38`) + RX Sync (`950-39`) | **Physically validated + Offline C tests** | `v1.1.3-exp1` >300 Mbps UL, `281323+399=281722` 1:1 parity; `v1.2.0` `PASS=9, WARN=0, FAIL=0` |
| Non-VNPT OLTs (Huawei / ZTE / FiberHome) | **Untested** | Not tested on physical GW040-NS hardware |
| EN7523 PPE Hardware NAT / Wi-Fi WED | **Not implemented / Disabled** | Protected by `950-31`; researched independently for `v1.3.0` |
| Multi-day sustained-load soak test | **Untested** | Only short-duration validation runs completed so far |
