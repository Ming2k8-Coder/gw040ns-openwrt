# GW040-NS R10 — response to the post-build independent safety audit

Date: 2026-12-19. Device NOT flashed. All results below are static analysis,
the project's own offline verifier, and offline logic simulation — clearly
distinguished from physical-hardware validation (which was NOT performed).

---

## P0 — INITRAMFS RAM OVERLAP  →  CONFIRMED REGRESSION, FIXED

The audit was correct. The 14,960,171-byte R10 initramfs was built by flipping
`CONFIG_TARGET_ROOTFS_INITRAMFS=y` on the **full** image profile, so it embedded
the full package rootfs instead of the R7/R8 diagnostic profile.

Project verifier (`scripts/verify-hdr2-fit.py`) results:

| image | result |
|-------|--------|
| full-rootfs initramfs (DISCARDED) | **RAM OVERLAP** — decompressed 57,198,816 B, ends 0x838948e0, exceeds 0x81800000 by 34,162,912 B |
| sysupgrade | PASS — decompressed 12.55 MiB, ends 0x80e948e0, margin +9.42 MiB |

The diagnostic profile was effectively lost, so it was rebuilt **separately**
from `configs/gw040ns-ramboot.config`. New diagnostic initramfs:

- size 9,755,963 B
- `[PASS] RAM bounds: 0x80208000..0x813948e0 (17.55 MiB) < 0x81800000, margin +4.42 MiB`
- `[PASS] ALL 10 SPI-NAND partitions read-only + GPON/BoB/PCIe disabled` (embedded DTB)
- rootfs: **no** GPON/Wi-Fi/optical modules present at all (lib/modules), none
  auto-loaded (only i2c-mt7621 in modules.d); no optical TX init possible
- no init script writes bootflag at boot; MTD is read-only regardless
- BMT inspection tool present: `/sbin/gw040ns-bmt-inspect`

Required inequality `0x80208000 + decompressed_size < 0x81800000`:
- sysupgrade: 0x80208000 + 0x6c48e0 = 0x80e948e0  < 0x81800000  ✅ (+9.42 MiB)
- diagnostic initramfs: 0x80208000 + 0x118c8e0 = 0x813948e0 < 0x81800000 ✅ (+4.42 MiB)

The broken image was archived as `BROKEN-full-rootfs-initramfs-DO-NOT-USE.bin.discarded`.

## P0 — BOOTFLAG GUARD  →  STRENGTHENED

The script already verified: partition **name** ("bootflag"), **size** = 128 KiB,
**erasesize** = 128 KiB, full 128 KiB read-modify-write (bytes 1..131071
preserved), post-write **readback + byte-for-byte cmp**, read-only/RAM-boot
refusal, and the R10 byte-0 identity guard (0x30/0x31/0xff only).

Added (this audit): verification of the **absolute offset = 0x06FC0000**
(117,178,368) read from `/sys/class/mtd/<part>/offset`, refusing the write on a
mismatch (GW040NS_FORCE=1 overrides; sysfs-absent falls back to the other
guards). So identity is now checked by name + offset + size + erasesize, not
byte 0 alone. Full eraseblock preservation + readback were already enforced and
are unchanged.

## P1 — GPON R10 audit  →  PASS

ROGUE_ONU_STATUS semantics (regs.h + en7571_txrx.c):
- register 0x0168 bit 0x400; **not read-to-clear** — clearing is an explicit
  write-1 to byte 0x0169 (`en7571_rogue_clear` via lddla_update8). GPON-02's
  status read is therefore non-destructive; it does not consume the event.
- **I2C read failure**: `lddla_rd32` != 0 ⇒ the `&&` short-circuits ⇒ no count.
  No software false-lockout; the hardware "Tx SD" rogue latch is independent and
  preserved.
- **duplicate counting**: one rogue ⇒ one count after `rogue_clear`; if the clear
  itself fails over I2C the status stays set and later rearms over-count — which
  only latches TX off *sooner* (fail-safe).
- **persistence across watchdog restart**: `tx_fault_latched` is cleared ONLY by
  the explicit debugfs rearm (`airoha_lddla_core.c:944`); no probe/restart path
  clears it. GPON-03 additionally makes the registration watchdog skip the PON
  restart while a latch is present.
- **hardware protection preserved**: rogue detection / Tx-SD in hardware is
  untouched; R10 changed only the software auto-rearm lockout accounting.

TX_DISABLE release-path audit (phy-airoha-xpon.c + airoha_xpon.c):
- The ONLY call releasing TX (`airoha_xpon_phy_set_tx_enable(phy, true)`) is at
  airoha_xpon.c:201, inside the centralized gate `airoha_xpon_tx_enable(,true)`,
  which first requires `optical_frontend_get_state` to report
  `ready && !tx_fault && calibrated` (else asserts TX_DISABLE and returns -EACCES).
- Every other set_tx_gpio/set_tx_enable call asserts *disable* (false). GPON-01
  removed the only premature open in phy_power_on(). No alternative PHY path
  releases TX_DISABLE before the gate.

Offline fault-injection logic simulation (`sim_r10.c`, cc -std=c11): **20/20 PASS**
(20 benign rearms never latch; real rogue locks at 3; alarm streak independent of
tx_enabled; I2C read failure no false-count; stuck-rogue fail-safe; GPON-04/06
latch/flag on DCL failure; latch persists across restart; GPON-03 skips restart).
This is LOGIC simulation of the modified branches, NOT a running kernel or hardware.

## P1 — FIRST BOOT (full/sysupgrade kernel config)

- `CONFIG_CMDLINE_EXTEND=y`
- `CONFIG_MTD_SPLIT_FIT_FW=y` (FIT splitter; DTS `openwrt,fit-offset=<0x100>` = HDR2 256 B)
- `CONFIG_SQUASHFS=y` (built-in)
- `CONFIG_MTD_SPI_NAND=y`, `CONFIG_SPI_AIROHA_SNFI=y` (NAND controller built-in)
- `CONFIG_MTD_NAND_ECC=y`, `CONFIG_MTD_NAND_ECC_SW_HAMMING=y`
- `CONFIG_NET_DSA_MT7530_MMIO=y` (LAN switch built-in)
- `CONFIG_TARGET_ROOTFS_SQUASHFS=y` + `CONFIG_PACKAGE_fstools=y` (rootfs_data/overlay)
- `CONFIG_MTD_ROOTFS_ROOT_DEV=y` (confirmed in final full build)

(Exact values re-confirmed against the final full/sysupgrade build; see below.)

Known, still-open first-boot risks (recoverable, deferred — unchanged from R9):
- /proc/cmdline has no `ethaddr=` ⇒ random LAN MAC each boot
- no default WAN/GPON uplink configured in board.d
- U-Boot A/B fallback after a panicking kernel is not empirically confirmed

## SHA256 (R10 final)

```
62450a607dafb9253a2174e29d49bb62c6e16bd5a5b6192f71ebf6ea4ad5d7b5  openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin   (rebuilt with offset guard)
c4b2fa2f2fdea95ca05e586db47f58ea1edaed8baa80e92728a4da03ac9da724  openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin   (diagnostic, 9,755,963 B)
```
Discarded: 9157c00bf90c057b880f355f66483d4f5f5cb6144261907b60e82ad5645e94d5 (broken full-rootfs initramfs, 14,960,171 B)

## NOT done (by instruction)
Physical modem NOT flashed; no device I/O. Hardware validation of all GPON paths
and A/B fallback remains outstanding and can only be done on the device with UART.

---

## ADDENDUM — response to the 2nd independent review (R10-01..04) → v1.0.8

| ID | verdict | action |
|----|---------|--------|
| R10-01 rogue-status read failure not fail-closed | valid | FIXED: on `lddla_rd32` failure, set i2c_failed + tx_fault_latched, quiesce, return error (no clear/rearm into unknown state) |
| R10-02 watchdog restarts on unreadable frontend | valid | FIXED: `skip_restart = get_state_ret \|\| fe.tx_fault` — unreadable OR faulted both skip the restart |
| R10-03 offset guard not absolute | partial | TIGHTENED: unreadable sysfs offset now REFUSES the write (GW040NS_FORCE=1 override kept). First-install `mtd writeflash` from VNPT stock firmware runs OUTSIDE OpenWrt and cannot be guarded by this script — documented in the script header; first-install integrity relies on platform.sh HDR2+FIT checks + correct DTS offsets |
| R10-04 latches on 4th rearm, not 3rd | clarified | TIGHTENED: a genuine rogue now latches on the 3rd strike (`if (++rogue_clear_count >= 3) latch`), so TX is not re-armed a 3rd time into the rogue condition. Not safety-critical (hardware Tx-SD catches each rogue) but stricter |

Offline logic sim updated: 20/20 PASS (now includes R10-01 fail-closed, R10-04
lock-at-3rd, R10-02 watchdog fail-closed, R10-03 offset-unreadable refuse).

Diagnostic initramfs (c4b2fa2f…) is UNCHANGED by R10-01..04: the GPON modules
are not present in that image and the bootflag guard is inactive in RAM-boot
read-only mode, so it stays functionally identical for recovery.

### SHA256 (v1.0.8 final)
```
7bae2c8704a00ec6cc82c820da0015aea32a0775a8f07e6ca170d6ad3e7d0481  sysupgrade.bin  (v1.0.8, R10-01..04)
c4b2fa2f2fdea95ca05e586db47f58ea1edaed8baa80e92728a4da03ac9da724  initramfs-kernel.bin  (diagnostic, unchanged)
```
Superseded sysupgrade: 62450a60… (v1.0.7, offset guard only), 5a2a67fc… (v1.0.6).
Still outstanding: physical-hardware validation of all GPON paths, A/B fallback,
and UART-less recovery. Device NOT flashed.

---

## v1.0.9 — first real-hardware boot + xPON MAC reg-size fix

v1.0.8 BOOTED on physical hardware from NAND Slot B without UART (Linux 6.18.54,
SquashFS on mtd5, JFFS2 overlay mtd6, bootflag=1, MT7530 LAN up, factory LAN MAC
restored, MT7916 both PHYs, EN7571 + 512B BoB magic 0x07050701 calibrated=1
ready=1 tx_enabled=0). Confirmed on-hardware bug:

  airoha-xpon 1fb60000.xmac: unsupported xPON MAC resource size 0x8000 -> -EINVAL

Root cause: DTS declared `reg = <0x1fb60000 0x8000>` (32 KiB) but the driver
requires `V1_XPON_REGION_SIZE = 0x10000` (airoha_xpon.c:4704).

Fix (verified against the hardware-validated reference en7523-vgp42x6v1-pon.dtsi):
- `reg = <0x1fb60000 0x10000>; reg-names = "mac";` — no MMIO overlap (next node
  is 0x1fbf_xxxx; GPON@+0x4000 / EPON@+0x6000 live inside this window).
- NOT bypassing the driver's size validation (kept intact).
- `tx-off` reg from the reference is NOT added: no driver code looks up that
  reg-name; laser-off here is via GPIO + optical frontend. All R10/R10b optical
  protections preserved (no driver change).
- Regression guard added to verify-hdr2-fit.py: the embedded DTB must carry
  `0x1fb60000 0x10000` (and must NOT carry `0x1fb60000 0x8000`).

Remaining probe prerequisites audited and present: interrupts mac/dying-gasp
(interrupt-parent inherited from en7523.dtsi root), resets=<&scu
EN7523_XPON_MAC_RST> (needs clk patch 202-30, present in the build), airoha,scu,
phys=<&xpon_phy>, optical-frontends=<&bob> (hardware-confirmed), ethernet=<&gdm2>,
omci-vendor-id.

Sysupgrade targeting (task #8/#9): platform.sh writes ONLY `tclinux_slave`
(Slot B); stock Slot A `tclinux` (read-only) is never touched; /overlay is a
separate `data` MTD partition untouched by the image write; 30 MiB slot guard.
Upgrades directly from a running v1.0.8.

Embedded DTB confirmed: xmac@1fb60000 reg=<0x1fb60000 0x10000> reg-names="mac"
status="okay". Verifier PASS incl. the new guard.

### SHA256 (v1.0.9)
```
82a4b7bdecc830d2d2fd1359073342fd4ce8718131f78a9fb6a1a810e2e29f99  sysupgrade.bin (v1.0.9, xPON reg 0x10000)
c4b2fa2f2fdea95ca05e586db47f58ea1edaed8baa80e92728a4da03ac9da724  initramfs-kernel.bin (diagnostic, unchanged)
```
Superseded: 7bae2c87… (v1.0.8). Still untested on hardware: GPON O1->O5 bring-up
after this reg fix, OMCI registration, A/B fallback, UART-less recovery.

### Reproducibility note
The overlay carries the ~43 GW040NS-specific patches (930/940/950); the base
airoha target patches (incl. 202-30 clk reset-pulse) come from the base OpenWrt
checkout the overlay is applied onto, not from the overlay. `apply-overlay.sh`
onto a vanilla OpenWrt tree will NOT include those base patches.
