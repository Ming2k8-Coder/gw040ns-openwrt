# Series 02 — MT7916 Wi-Fi Calibration & Factory MAC Handling

## Proposed Upstream Commit Title
1. `airoha: en7523: add PCIe root-complex bogus BAR0 quirk`
2. `airoha: en7523: configure MT7916 calibration NVMEM and MAC derivation for GW040-NS`

## Scope
1. **EN7523 PCIe Root Complex Quirk (`110-PCI-quirk-airoha-EN7523-root-complex.patch`)**:
   - Original community attribution: `realldz/econet-42x6-openwrt` (GPL-2.0-only).
   - EN7523 PCIe RC advertises a bogus 4 GiB 64-bit prefetchable BAR 0 causing `pci_enable_resources()` to fail with `-EINVAL`, leaving Memory Space Enable and Bus Master Enable clear so MT7916 WFDMA never fetches descriptors.
   - Upstream target: Linux `drivers/pci/quirks.c` (reusable across all EN7523 boards with PCIe Wi-Fi).
2. **MT7916 Factory RF EEPROM Calibration (Board-Specific)**:
   - Factory 4096-byte MT7916 EEPROM resides at `reservearea + 0x4c000` (chip ID `0x7916` LE at bytes `0..1`), strictly read-only.
   - Current validated DTS uses `mediatek,mtd-eeprom = <&reservearea 0x4c000>;` on `pcie1/pci@1,0/wifi@0,0` (`14c3:7906`), with HIF2 (`14c3:790a`) on `pcie0`.
   - **Upstream refinement**: Convert to standard `nvmem-cells` (`eeprom_factory_4c000: eeprom@4c000 { reg = <0x4c000 0x1000>; };` inside `reservearea` `fixed-layout`) so `mt76` loads calibration via NVMEM without legacy `mediatek,mtd-eeprom` deprecation warnings.
   - Never fall back to generic default `mt7916_eeprom.bin` (R9 RF safety invariant).
3. **Factory MAC Address Derivation**:
   - Stock U-Boot passes the board's base MAC via kernel command line `ethaddr=XX:XX:XX:XX:XX:XX`.
   - `02_network` assigns `base_mac` to `lan` (`ucidef_set_interface_macaddr "lan" "$lan_mac"`).
   - Wireless radios derive `macaddr_add "$base_mac" 1` (2.4 GHz) and `macaddr_add "$base_mac" 2` (5 GHz) cleanly via `02_network` / `11-mt76-caldata` (without hardcoding board-unrelated UCI defaults).

## Canonical Patches in Repository
- `overlay/target/linux/airoha/patches-6.18/110-PCI-quirk-airoha-EN7523-root-complex.patch`

## Upstream Blocker
- Verify whether `mt76` in target OpenWrt `main` prefers `nvmem-cells` + `nvmem-cell-names = "eeprom"` for PCIe MT7916 (`14c3:7906`) on ARM32 EN7523 before dropping `mediatek,mtd-eeprom`.
- Obtain real-name DCO `Signed-off-by:` from original `110-PCI-quirk` author or submit clean re-implementation with `Co-developed-by:` / credit.

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
