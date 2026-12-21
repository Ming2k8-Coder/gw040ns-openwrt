# Handoff for Claude — EN7523 Upstream Fixes & NAND Reliability for `v1.3.0`

- **Target branch (DO NOT modify from upstream prep):** `feat/v1.3.0-hw-accel` (`/root/vgp-42x6v1/gw040ns-v130`, currently `4eb078f` / `8bac356` with uncommitted local edits — untouched by this handoff).
- **Current `v1.3.0` baseline patch:** `overlay/target/linux/airoha/patches-6.18/950-40-airoha-ppe-en7523-host-offload-gpon-gem-tcont.patch` (843 lines, default off `en7523_hw_offload=0`, Linux `6.18.54`).
- **Evidence labels:** `[HW]` = verified on GW040-NS V1; `[STOCK-RE]` = disassembled from stock firmware; `[SRC]` = verified in source/diff; `[EXT]` = reported by upstream/community on other EN7523 boards.

> [!CAUTION]
> **Do NOT blindly cherry-pick these commits.** Every commit below targets `Sirherobrine23/airoha_kernel` (`airoha_all`, Linux `6.18.64+`), NOT our `9b95be9` / Linux `6.18.54` tree. In particular, **`b04cf6cb` directly contradicts `950-40`'s 64-byte `static_assert` FOE layout** and **`d1371303` interacts with `950-29`'s HW-GRO disable on xPON QDMA1**.

---

## 1. Priority P0 Commit Analysis

### 1.1 `364d5a16` — `net: airoha: fix kernel panic on change firewall on en7523` (CRITICAL)
- **Author:** Matheus Sampaio Queiroga `<srherobrine20@gmail.com>` (`2026-12-19`, GPL-2.0)
- **Upstream diff (`airoha_ppe.c`, +3/-1 lines):**
  ```c
  static void airoha_ppe_v1_engine_disarm(struct airoha_ppe *ppe)
  {
      u32 val;
  -   if (!ppe || !READ_ONCE(ppe->offload_setup_done))
  +   /* V2 also sets offload_setup_done, but must not use the v1 teardown. */
  +   if (!ppe || !(ppe->eth->soc->ppe_version & AIROHA_FOE_V1) ||
  +       !READ_ONCE(ppe->offload_setup_done))
          return;
  ```
- **Compatibility with `v1.3.0` (`6.18.54` + `950-40`):**
  - Check whether `airoha_ppe_v1_engine_disarm()` exists in our `6.18.54` `airoha_ppe.c` (it was introduced in newer `airoha_all` PPE V1/V2 split refactors, e.g., `98465f64`).
  - **Conflict risk with `950-40`:** Low if absent (N/A on `6.18.54`); **HIGH** if `v1.3.0` later rebases onto `airoha_all` because `950-40` sets `offload_setup_done` in EN7523's host-programmed `airoha_ppe_offload_setup()` path!
- **Interaction with O5 lifecycle & flush:** Verify that when `en7523_hw_offload` flips `1 -> 0` or O5 drops, `950-40`'s `airoha_ppe_en7523_flush_work()` (double-walk `INVALID` + `wmb`) runs instead of any V1 engine disarm path.
- **Required test:** Reload firewall (`fw4 restart`) repeatedly while `en7523_hw_offload=1` with active LAN→GPON flows, and also during O5↔O2 transition. Confirm zero panic, zero `BUG`/`Oops`, and `flushed_entries` increments cleanly.

### 1.2 `b04cf6cb` — `net: airoha: fix the EN7523 IPv6 FOE entry layout` (CONFLICT ALERT!)
- **Author:** Navid Ghahremani `<ghahramani.navid@gmail.com>` (`2026-12-14`, fixes `Sirherobrine23/airoha_kernel#9`, PR `#10`, GPL-2.0)
- **Corroborated by:** `idiazraz/gn630v-alphawrt` `kernel-patches/0007-net-airoha-ppe-EN7523-IPv6-entries-in-the-vendor-lay.patch` (`[EXT]` AlphaWRT 0.5/0.6).
- **Upstream diff summary:**
  - Adds `struct { u32 rsv[3]; u32 data; u32 ib2; struct airoha_foe_mac_info l2; } en7523;` inside `struct airoha_foe_ipv6`.
  - Uses `airoha_foe_ipv6_data()`, `airoha_foe_ipv6_ib2()`, `airoha_foe_ipv6_l2()` macros across `airoha_ppe.c` and `airoha_ppe_debugfs.c`.
  - Writes **full 48-bit source MAC** (`src_mac_hi` + `src_mac_lo`) + `pppoe_id` instead of `SMAC_ID` table index.
  - **Field layout (20 words = 80 bytes):**
    - Words 0–9: `INFO1`, `SIPv6[0..3]`, `DIPv6[0..3]`, `SP | DP`
    - Words 10–12: `rsv[3]` (three 6RD words, bytes 40–51)
    - Word 13 (byte **52**): `data` (`CHANNEL`, `QID`, `SHAPER`)
    - Word 14 (byte **56**): `ib2` (`PSE_PORT`, `PSE_QOS`)
    - Word 15 (byte **60**): `SP_TAG` (GEM) | `1st VLAN`
    - Words 16–17: `DMAC[47:16]`, `DMAC[15:0] | 2nd VLAN`
    - Words 18–19: `SMAC[47:16]`, `SMAC[15:0] | PPPoE ID`
- **DIRECT CONFLICT WITH `950-40`!** `[SRC]`
  `950-40` currently enforces **64-byte** entries:
  ```c
  static_assert(sizeof(struct airoha_foe_entry) == PPE_ENTRY_SIZE);
  static_assert(PPE_ENTRY_SIZE == 64);
  static_assert(offsetof(struct airoha_foe_entry, ipv6.data) == 40);
  static_assert(offsetof(struct airoha_foe_entry, ipv6.ib2) == 44);
  static_assert(offsetof(struct airoha_foe_entry, ipv6.l2.etype) == 50);
  ```
  and writes `TB_CFG BIT(3)` = `0` (`PPE_ENTRY_SIZE == 80` → false).
  Meanwhile, **`b04cf6cb` proves Zyxel EX3501-T0 stock `hw_nat.ko` (`ipv6_3_5t_print()`) uses 80-byte IPv6 entries (word 13 = byte 52, word 14 = byte 56, word 15 = byte 60)**!
  - Adding `b04cf6cb`'s `en7523` union arm **expands `sizeof(struct airoha_foe_entry)` from 64 B to 80 B**, breaking all 4 `static_assert`s and making `TB_CFG BIT(3)=0` **wrong**!
- **Action required for Claude BEFORE touching IPv6 in `950-40`:**
  1. Re-disassemble **GW040-NS stock `hw_nat.ko`** `PpeSetPortInfo()` and `ipv6_3_5t_print()` (or equivalent print/dump helper) to verify whether VNPT's `hw_nat.ko` is compiled with `foeSize == 64` (bytes 40/44/50) **or** `foeSize == 80` (bytes 52/56/60). Check `PpeSetPortInfo` byte offsets (`+41`, `+45`, `+50` in `docs/en7523-hw-acceleration.md` — could those be `u8` field offsets inside a 64B build, whereas Zyxel's `hw_nat.ko` is an 80B build?).
  2. **Crucial hardware fact:** Both `64 B` (`BIT(3)=0`) and `80 B` (`BIT(3)=1`) are supported by the EN7523 silicon! **Whichever stride the host writes MUST match `TB_CFG BIT(3)` AND the hardware IPv6 field map (especially `src_mac_lo` vs `SMAC_ID`).**
  3. Keep `v1.3.0-exp1` **IPv4-only** for initial hardware bring-up (matching `idiazraz`'s `0004` default mask!), then verify IPv6 offloaded `h_source` via `debugfs` and packet capture before enabling IPv6 FOE.
- **Required test:** 8/8 large IPv6 TCP downloads + LAN→GPON IPv6 PPPoE flow check; inspect `ppe/foe` debugfs to verify `SMAC == router MAC` (never `00:01:00:00:00:00`), `CHANNEL == T-CONT`, `QID == queue`, `SP_TAG == GEM`.

### 1.3 `58c59825` — `net: airoha: en7523: back-pressure QDMA TX instead of dropping` (CLEANEST P0 BACKPORT)
- **Author:** Benjamin Larsson `<banan@ludd.ltu.se>` (`2026-12-14`, GPL-2.0)
- **Upstream diff:**
  1. `airoha_regs.h`: `#define EN7523_QDMA_FC_MAPPING(_n) (0x01b0 + ((_n) << 2))`
  2. `airoha_eth.c` (`airoha_fe_init`):
     ```c
     if (airoha_is(eth, 7523)) {
         int i;
         for (i = 0; i < 4; i++) {
             airoha_fe_wr(eth, EN7523_QDMA_FC_MAPPING(i), 0x00200020);
             airoha_fe_wr(eth, EN7523_QDMA_FC_MAPPING(i) + 0x2000, 0x00400040);
         }
     }
     ```
     (Points every channel `0..3` to PSE output queue `0` of GDM1 (`0x20`) and GDM2 (`0x40`) so back-pressure actually pauses the QDMA channel.)
  3. `airoha_eth.c` (`airoha_qdma_modern_hw_init`):
     ```c
     if (airoha_is(qdma->eth, 7523))
         airoha_qdma_clear(qdma, REG_TXQ_CNGST_CFG,
                           TXQ_CNGST_DROP_EN | TXQ_CNGST_DEI_DROP_EN);
     ```
- **Compatibility with `v1.3.0` (`6.18.54` + `950-33/34/35/36/40`):**
  - **CAUTION on GDM2 / GPON QDMA1 (`0x2000` offset):**
    - On GW040-NS, GDM2 sends frames to **multiple T-CONT channels** (`channel 1`, `channel 3`, etc. — **verify `nbq` in `airoha_dev_xmit`!**). If `GDM2` indeed sends every frame to `nbq=0`, `0x00400040` works; if GPON uses per-T-CONT `nbq`, verify `REG_QDMA_FC_MAPPING` (`0x21b0..0x21bc`) against stock `gpon_flow.ko`/`qdma_wan.ko` before enabling the `+0x2000` write!
    - **Interaction with `950-35` (32 KiB BQL) & `950-36` (TX batching):** Leaving `TXQ_CNGST_DROP_EN` cleared makes the TX ring fill and trigger `netif_tx_stop_queue()` instead of silent drops. Check that `950-35`'s `airoha_qdma_wake_netdev_txqs()` always wakes `tx-7` once descriptors drain, **especially for OMCI OAM (`skip_bql`) frames** so OMCI can never starve behind a paused data queue!
    - **Check `950-34` (`wan-qdma-cngst-diag`)** to ensure it does not fight `TXQ_CNGST_DROP_EN`.
- **Conflict risk with `950-40`:** None directly (different functions), **must** test under simultaneous high-rate upload + OMCI keepalive!
- **Required test:** Sustained LAN→GPON + Wi-Fi→GPON upload (e.g. 5 min) verifying: `xpon_tx_qdma_drop == 0`, `PSE_DROP_CNT == 0`, `omcictl` RX/TX responsive (zero O5 drop / zero OMCI timeout), and `tx_watchdog == 0`.

---

## 2. Priority P1 & Reference Items

| Commit / Patch | Author / License | Compatibility & `950-40` Conflict Assessment | Recommendation for `v1.3.0` |
|---|---|---|---|
| `09aa9003` — `FE_CPORT_SHPR_CFG` 1 Gbps shaper (`BIT(31) \| (2500 << 8) \| (1 << 1)`) | Benjamin Larsson (`GPL-2.0`) | No conflict with `950-40`. Only caps FE→CPU-port/switch egress at 1 Gbps (`[EXT]` eliminated 600–900 switch `RxCtrlDrop` frames / 8 s on Genexis E650). | **Safe to backport & A/B test** with LAN-bound WAN→LAN iperf3 (check switch `RxCtrlDrop` counter). |
| `9f9af74f` — Route EN7523 RX10–14 to IRQ bank 1 (`GENMASK(14, 10)`) | Benjamin Larsson (`GPL-2.0`) | Required **before** enabling any LRO rings (11–14) to prevent RX ring hang + RCU stalls. Check `airoha_qdma_rx_irq_mask()` exists in `6.18.54`. | Backport **only together with** HW LRO work (no-op otherwise). |
| `d1371303`, `c6c14098`, `6550e839` — EN7523 HW LRO (`NETIF_F_GRO_HW`) | Benjamin Larsson (`GPL-2.0`) | **CONFLICT with `950-29` & `950-40`!** `v1.2.0` explicitly disabled HW GRO on `eth1` (GDM2/QDMA1) due to `-EBUSY` on shared xPON QDMA. Also requires PPE running & LRO IPv6 depends on `b04cf6cb`. | **Defer to post-`v1.3.0-exp1`.** Test on GDM1 (LAN) only first, never turn on for GDM2 without proving QDMA1 coexistence. |
| `idiazraz/gn630v-alphawrt` `patches/0022` — disable `CONFIG_MT7915_NPU` on EN7523 | `idiazraz` (`GPL-2.0`) | `[EXT]` With NPU RX on MT7916, RX collapsed to ~2,300 fps (25–28 Mbit/s, 46% UDP loss) vs 384/488 Mbit/s on host. Note: our `v1.2.0` already runs MT7916 RX on host (no NPU). | **Keep NPU RX disabled** in `v1.3.0`. Note discrepancy: `idiazraz` reports `airoha_wed` registers WED0/WED1 on AN7529CT, whereas our `v1.2.0` docs stated WED is unavailable on EN7523 — verify on GW040-NS DTS/bootlog before assuming either way. |
| `f6b22a0a`, `413b49cb` — RX IRQ coalescing | Benjamin Larsson (`GPL-2.0`) | Independent of `950-40`. Complementary to `950-36` TX batching. | Optional P2 tuning after P0 hardware validation. |
| `98465f64` — Default DRAM entries + `ppe_version` cleanup | Matheus Sampaio Queiroga (`GPL-2.0`) | Large refactor (+169/-189 lines across 5 files). **High conflict with `950-40`.** | **Do not backport** onto `6.18.54`; absorb naturally only if rebasing onto `airoha_all`. |
| `a73220ee` — Passive `xpon-diag` module | Sirherobrine23 (`GPL-2.0`) | Lives in `net/xpon/` rewrite tree (major delta vs our `950-*` xPON). | Reference only (great Wireshark dissector concept for future interop). |
| `idiazraz` `kernel-patches/0015` — L2B 16-word bridged PPE entries | `idiazraz` (`GPL-2.0`) | Separate feature from `950-40`'s routed upstream offload (`[EXT]` 770/445 Mbit/s bridged PPPoE on GN630V). | Future `v1.4.0` candidate if bridged/PPPoE L2 offload is desired. |
| `Kiwironic/openwrt-en7523` `econet-npu.c` & `ClankerNPU` | **Missing top-level repo LICENSE** | `econet-npu.c` carries `GPL-2.0-only` SPDX header (Wi-Fi RX only); `ClankerNPU` has no license metadata. | **Do not copy/ship** without explicit license confirmation. |

---

## 3. Dependency Graph & Backport Sequence

```mermaid
flowchart LR
  C95040["950-40 (v1.3.0-exp1)<br/>IPv4-only LAN->GPON PPE<br/>(default off)"]
  C58["58c59825<br/>QDMA FC back-pressure<br/>(verify GDM2 nbq first!)"]
  C09["09aa9003<br/>FE_CPORT 1G shaper"]
  C364["364d5a16<br/>V1 disarm guard<br/>(if rebase onto airoha_all)"]
  CB04["b04cf6cb<br/>IPv6 80B FOE layout<br/>(re-audit GW040 hw_nat.ko!)"]
  C9F["9f9af74f + d1371303<br/>IRQ bank 1 + HW LRO<br/>(check 950-29 -EBUSY)"]

  C95040 --> C58 --> C09
  C95040 --> C364
  C95040 -. "Requires 64B vs 80B resolution" .-> CB04
  CB04 -. "Required for IPv6 LRO" .-> C9F
```

**Note on `950-40` flush & O5 lifecycle:** Verify that `airoha_ppe_en7523_flush_work()` drains completely via `cancel_work_sync()` on module remove/netdev close and that **every** OMCI GEM/T-CONT change (Class 84/171 update, Alloc-ID reassign, leaving O5) schedules a flush before traffic resumes — especially when `58c59825` keeps frames queued instead of dropping!

---

## 4. Critical Reliability Investigation: NAND I/O / JFFS2 OOB `-74` (`-EBADMSG`) Config Loss

### 4.1 Observed Hardware Failure `[HW]`
From live GW040-NS failsafe capture after sudden power loss:
```text
spi-nand spi0.0: Winbond SPI NAND was found.
spi-nand spi0.0: 128 MiB, block size: 128 KiB, page size: 2048, OOB size: 96
...
jffs2: cannot read OOB for EB at 00ac0000, requested 8 bytes, read 8 bytes, error -74
mount_root: failed to mount -t jffs2 /dev/mtdblock6 /tmp/overlay: I/O error
```
Error `-74` is `-EBADMSG` (uncorrectable ECC failure).

### 4.2 Root-Cause Analysis (`[HW]` + `[SRC]` — Verified on Real `linux-6.18.54` Build Tree)
1. **`029-13` IS ALREADY APPLIED in our Linux `6.18.54` target kernel! `[SRC]`**
   - Checked directly at `/root/vgp-42x6v1/openwrt/build_dir/target-arm_cortex-a7_musl_eabi/linux-airoha_en7523/linux-6.18.54/drivers/spi/spi-airoha-snfi.c:779-783`: the `memset(txrx_buf, 0xff, ...)` guards **are present**.
   - Comparing `6.18.54` vs `6.18.68` SNFI patches shows only `029-14` (DT binding YAML) and `610-01` (register rename) differ — no newer SNFI ECC/OOB bugfix exists in `6.18.68`.
   - **Therefore, `029-13` is NOT the missing fix for the observed `-74` error.**
2. **Verified `spi-airoha-snfi.c` + Winbond `W25N01KV` + BMT facts (`[SRC]`):**
   - `dirmap_write()` (`line 762`) computes `bytes = round_up(offs + len, 64)` with `SPI_NFI_HW_ECC_EN` cleared (uses Winbond on-die ECC). For JFFS2 cleanmarkers (`offs=2050`, `len=8`), `bytes=2112 <= 2144` (`2048+96`). *(Secondary edge case worth auditing: if an upper layer writes near the end of the 96 B OOB where `offs+len > 2080`, `round_up(..., 64)` yields `2176 > 2144`.)*
   - On `W25N01KV` (`winbond.c:133-172`, `4-bit ECC / 512 B`, `2048+96` OOB), `w25n02kv_ooblayout_free` exposes 4×14 B free OOB (`+2..15`, `+18..31`, `+34..47`, `+50..63`) protected by on-die ECC (`+64..94`).
   - `900-airoha-bmt-support.patch` + `901-snand-mtk-bmt-support.patch` are compiled into `spinand/core.c`, **but** GW040-NS DTS lacks `mediatek,bmt-v2`/`mediatek,nmbm`/`mediatek,bbt`, so `mtk_bmt_attach()` (`mtk_bmt.c:418-425`) returns `0` immediately (bypassed; standard SPI-NAND OOB bad-block markers only).
3. **Why `error -74` (`-EBADMSG`) breaks the whole overlay (Driver vs Filesystem):**
   - `fs/jffs2/wbuf.c:1088-1094` calls `mtd_read_oob(c->mtd, jeb->offset, &ops)` expecting the 8-byte cleanmarker. When Winbond on-die ECC reports `STATUS_ECC_UNCOR_ERROR` (`-EBADMSG` / `-74`), JFFS2 treats it as **fatal** (unlike `mtd_is_bitflip()`) and fails to mount all of `mtd6` (`rootfs_data`).
   - **Distinction (not yet conclusively isolated):** Sudden power loss mid-erase/mid-program leaving torn page/OOB ECC is classic **raw SPI-NAND JFFS2 power-loss tearing** (filesystem-level fragility). However, we have **not yet ruled out** (a) a genuinely bad block at `mtd6 + 0x00ac0000` (check read-only via `MEMGETBADBLOCK`/`nanddump`), or (b) `dirmap_write()` issuing `PROGRAM_LOAD` vs `PROGRAM_LOAD_RANDOM` on a page whose main area or OOB was already programmed!
   - Our `81_gw040ns_overlay_guard` (`v1.2.0`) mitigates lockout **non-destructively** (`ramoverlay` fallback without auto-erasing `mtd6`), **not** by fixing the root cause.

### 4.3 Recommended Mitigation Plan (Do NOT Claim Fixed; Defer UBIFS Until Verified)
1. **Immediate (read-only / non-destructive):**
   - Do **not** blindly re-apply `029-13` (already in `6.18.54`).
   - Audit whether `mtd6 + 0x00ac0000` is a real bad block (`gw040ns-bmt-inspect` + read-only `MEMGETBADBLOCK`) and verify whether `spi-airoha-snfi.c` `dirmap_write()` handles separate main-page vs OOB-only updates safely (`offs + len > 2080` clamp + `PROGRAM_LOAD_RANDOM` semantics).
   - Keep `81_gw040ns_overlay_guard` intact and consider adding a login/LuCI warning banner when `/tmp/.gw040ns-overlay-fallback` exists.
2. **Do NOT switch to UBI/UBIFS yet:**
   - Although `CONFIG_MTD_UBI=y` and `CONFIG_UBIFS_FS=y` are already enabled in `en7523/config-6.18`, **do not migrate `rootfs_data` from JFFS2 to UBIFS** until compatibility is proven across: (a) stock U-Boot Slot B `bootflag=1` (`root=/dev/mtdblock6`), (b) `HDR2`/FIT `mtdsplit_fit` (`denx,fit`, `openwrt,fit-offset = <0x100>`), (c) dual-slot `platform.sh` sysupgrade & rollback, and (d) non-destructive recovery.
3. **Never run destructive flash stress tests on the user's primary modem.** Use an isolated test unit if/when stress-testing unclean power cuts.

---

## 5. Minimum Hardware Test Matrix for `v1.3.0` Stable Gate

1. **P0 PPE Safety (`950-40`):** `en7523_hw_offload=0` matches `v1.2.0` (`PASS=9, WARN=0, FAIL=0`); flipping `1 -> 0` and `fw4 restart` under active traffic causes zero panic/hang.
2. **P0 `58c59825` Back-pressure:** Verify `GDM2` `nbq` mapping, 5-min sustained upload with `xpon_tx_qdma_drop=0`, `PSE_DROP_CNT=0`, stable O5/OMCI.
3. **P0 `b04cf6cb` Resolution:** Disassemble GW040-NS `hw_nat.ko` IPv6 offsets; verify whether `64 B` or `80 B` matches silicon; keep IPv6 offloaded disabled until 8/8 downloads + verified `SMAC`.
4. **P0 NAND Reliability:** `029-13` is already verified in `6.18.54` (do not re-apply). Audit `mtd6 + 0x00ac0000` read-only (`MEMGETBADBLOCK`), check `dirmap_write()` OOB clamp (`> 2080`) & `PROGRAM_LOAD_RANDOM`, and keep `rootfs_data` on JFFS2 until UBIFS compatibility with U-Boot `bootflag=1` / `HDR2` / `mtdsplit_fit` / `platform.sh` is verified.
