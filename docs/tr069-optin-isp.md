# TR-069 / CWMP Compatibility Research Notes (Untested, Disabled by Default)

> [!WARNING]
> **Research Note Only — Untested on GW040-NS:** TR-069 / CWMP is **disabled and excluded** from default `gw040ns-openwrt` builds. Connecting to an ISP ACS grants remote read/write access to device configuration (PPPoE, Wi-Fi SSID/passphrase, reboot) and exposes sensitive identifiers (GPON Serial, MAC, credentials) to the ACS. Do not enable without auditing your specific client build.

---

## 1. Open Research Areas Before Any Opt-in Integration

1. **Firmware Upgrade Protection Beyond `RPC Download`:**
   - Stock VNPT `userfs/bin/tr69` accepts ACS firmware pushes. Simply rejecting `RPC Download` (`FileType = 1 Firmware Upgrade Image`, e.g. CWMP fault `9001 Request denied`) is **not sufficient** by itself.
   - Any opt-in CWMP client (`easycwmp`, `icwmp`, `bbfd`, etc.) must also be audited for all other remote upgrade or execution paths—such as vendor-specific `X_*` RPCs, `SetParameterValues` hooks, `ScheduleInform` / `TransferComplete` triggers, or `sysupgrade` helper scripts—and verified to return `9001` in live tests with the exact client version.
2. **Data Model Compatibility (`TR-098` / `TR-181` vs Vendor `X_*`):**
   - Stock firmware exposes EcoNet/VNPT vendor-specific parameters (`X_*` / Proline-backed fields). Generic OpenWrt CWMP data models only cover standard objects and will return `9005 Invalid Parameter Name` for unmapped vendor queries.
3. **Package Manager & Client Config Verification:**
   - Exact package installation commands (`opkg` vs `apk` on newer OpenWrt snapshots), UCI schema keys, and RPC handler paths vary by OpenWrt release and CWMP client version, and must be verified against the target build before writing an installation guide.
4. **Protected MTD Partitions:**
   - Regardless of userspace management agents, keep `mtd0` (`bootloader`), `mtd1` (`romfile`), `tclinux`, and `reservearea` `read-only` in DTS.
