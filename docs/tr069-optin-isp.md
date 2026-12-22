# Opt-in TR-069 / CWMP Compatibility (Firmware Upgrade Blocked)

> [!WARNING]
> **Opt-in Only (Disabled by Default):** TR-069 (`cwmp`) is **not** included in default `gw040ns-openwrt` builds. Enabling an ISP ACS allows remote configuration reads/writes (PPPoE, Wi-Fi SSID/password, reboot). Only enable this if you explicitly require ISP ACS compatibility.

---

## 1. Architecture & Safety Rules

1. **Block `RPC Download` (Firmware Upgrades):** Stock VNPT `userfs/bin/tr69` accepts ACS firmware pushes. On OpenWrt (`easycwmp` / `icwmp`), you **must** disable firmware upgrade handling and reject `RPC Download` (`FileType = 1 Firmware Upgrade Image`) with CWMP fault **`9001 Request denied`** so an ISP ACS cannot flash stock firmware over Slot B or brick the unit.
2. **Data Model Gap:** Stock firmware exposes vendor-specific parameters (`X_*` / Proline-backed fields). Standard OpenWrt CWMP (`TR-098` / `TR-181`) covers generic `Device.*` / `InternetGatewayDevice.*` objects; vendor-specific ACS queries may return `9005 Invalid Parameter Name` unless explicitly mapped.
3. **Protected Partitions:** Keep `mtd0` (`bootloader`), `mtd1` (`romfile`), `tclinux`, and `reservearea` `read-only` in DTS regardless of CWMP state.

---

## 2. Minimal Opt-in Setup (`easycwmp`)

```sh
# Install open-source CWMP client (optional)
opkg update
opkg install easycwmp

# Configure ACS URL & credentials (replace with your own authorized values)
uci set easycwmp.@acs[0].url='https://acs.example.invalid/cwmp'
uci set easycwmp.@acs[0].username='YOUR_ACS_USER'
uci set easycwmp.@acs[0].password='YOUR_ACS_PASS'
uci set easycwmp.@acs[0].periodic_enable='1'
uci set easycwmp.@acs[0].periodic_interval='3600'
uci commit easycwmp
```

### Blocking Firmware Downloads
In `/usr/share/easycwmp/functions/download` (or custom RPC handler), return fault `9001` (`Request denied`) before invoking any flash/`sysupgrade` helper:

```sh
# Reject all ACS firmware upgrade attempts (CWMP fault 9001)
easycwmp_download_fault 9001 "Firmware upgrade via TR-069 is disabled on OpenWrt"
return 1
```
