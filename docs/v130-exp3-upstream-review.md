# v1.3.0-exp3: review of the upstream fixes in the hand-off

Input: `docs/HANDOFF-V130-UPSTREAM-FIXES.md` (main @ 8ff3523). The branch was
rebased onto 8ff3523. That hand-off is docs only and does not overlap the
exp2 code.

The hand-off describes the branch as it was in exp1 ("4eb078f with
uncommitted edits", "double-walk flush"). exp2 replaced the double-walk flush
with the engine gate, and exp3 hardens that gate.

Each item was checked against the source of **our** tree: linux-6.18.54 plus
the 950-xx series, with patches applied (`build_dir`). Nothing was integrated
blindly.

## 1. P0

### 1.1 364d5a16: firewall-change panic (airoha_all)

- **Applicability: none.** `airoha_ppe_v1_engine_disarm()` and
  `soc->ppe_version` do not exist in 6.18.54 + 950-40 (grep of the applied
  tree). The panic is the V1 teardown running on a V2 PPE. Our tree has
  neither the V1/V2 split nor a disarm path.
- **Same class of bug in our tree.** These paths were reviewed, under
  `flow_offload_mutex` unless noted:
  - **`FLOW_CLS_DESTROY` / `STATS` with the PPE not yet set up.** Only
    `REPLACE` is gated. `DESTROY` looks up `eth->flow_table`, which
    `airoha_ppe_init()` creates at probe. If the flow is not found it
    returns `-ENOENT`. No dereference of uninitialised state.
  - **Firewall reload with offload on.** fw4 tears down the flowtable, so a
    stream of `DESTROY` commands arrives. Each one removes the software flow
    and writes the entry INVALID through `commit_entry()` under `ppe_lock`.
    The exp2/exp3 gate never touches the software flow lists. It wipes only
    the hardware table, so a concurrent flush cannot free anything `DESTROY`
    uses.
  - **Teardown.** `airoha_ppe_deinit()` cleared `en7523_ppe` and called
    `cancel_work_sync()`. A link or OMCI quiesce arriving between those two
    steps could queue the work again after cancellation. **exp3 fix:**
    `en7523_dead` is set under `en7523_gate_lock` before
    `cancel_work_sync()`, and `quiesce()` queues work only while not dead,
    under the same lock.
  - **`offload_setup_done`.** Not used on the EN7523 path. 950-40 uses
    `en7523_ready`, so the hand-off's warning about rebasing onto
    `airoha_all` stays valid for that future rebase.
- **Remaining firewall-reload hazard (profile-dependent, not a panic).**
  Under a full-entry write-back profile, a runtime `DESTROY` can be undone
  by a write-back of the old entry (twin vector PPE-BIND-01). The flow would
  keep forwarding on the *same* GEM until hardware aging removes it. That
  is a policy bypass, not cross-GEM traffic. Stock deletes in place under
  traffic, which suggests ib1-only write-back (**INFERRED**). Device check:
  reload fw4 under traffic and read `bound` (see
  `docs/en7523-hw-acceleration.md` §11).
- **Verdict:** nothing to backport.

### 1.2 b04cf6cb: 80-byte IPv6 layout

- **Not cherry-picked.** The GW040-NS stock `hw_nat.ko` from the MTD dump
  runs **64-byte** entries:
  - it is loaded with the default `PPE_FOE_LEN=64` and `SRAM_FOE_NUM=7`
    (512 SRAM entries);
  - `TB_CFG` BIT(3) is cleared for `foeSize == 64`.

  Its 64-byte IPv6 fill path uses data@40, ib2@44, SP_TAG@50 and SMAC_ID,
  which are 950-40's `static_assert`s. The 80-byte print template that
  b04cf6cb cites applies only to `PPE_FOE_LEN=80`.
- Details: `docs/en7523-hw-nat-re.md` §1–2.

### 1.3 58c59825: QDMA back-pressure instead of drop

- **Research only. Not integrated in exp3.**
- What it does:
  - `EN7523_QDMA_FC_MAPPING(0..3)` = `0x00200020` (QDMA0) and
    `0x00400040` at `+0x2000` (QDMA1, the GPON side);
  - clears `TXQ_CNGST_DROP_EN | TXQ_CNGST_DEI_DROP_EN`.
- Findings in our tree:
  - The GPON TX path (`airoha_eth.c`, xPON branch of the TX message build)
    sets `QDMA_ETH_TXMSG_CHAN = xpon->tcont` **and** `NBOQ = xpon->tcont`.
    GPON frames are spread over per-T-CONT queues, **not** queue 0.
  - The QDMA1 half of the patch points every channel at GDM2 queue 0
    (`0x40`). For T-CONTs whose `nboq` is not 0 the mapping would be wrong:
    back-pressure on the wrong queue, or none.
  - The QDMA1 half must not be applied until the per-T-CONT mapping is known.
  - Our driver currently **sets** both drop enables (`airoha_qdma_hw_init`).
    `950-34` only reads `REG_TXQ_CNGST_*` for diagnostics; it does not fight
    the setting.
  - Stock (`qdma_wan.ko`, EN7516-family QDMA code) configures TXQ congestion
    at runtime (`qdma_set_txq_cngst_cfg`, `qdmamgr_wan`,
    `/proc/tc3162/fe_dyn_qdma_wan_txq_cngst`, toggled by
    `cache_on.sh`/`cache_off.sh`). The stock run-time value is not in the
    static image.
  - **OMCI risk.** With drop disabled, a full data queue stops the netdev
    queue instead of dropping. 950-35 gives OMCI `skip_bql` and its own
    sub-queue. Whether OMCI can still be starved behind a paused T-CONT
    depends on the QDMA scheduler, not on BQL. This is **[UNVERIFIED]** and
    is the main reason not to ship this blind on a GPON ONT.
- **Proposed A/B for a later build:**
  1. QDMA0 (LAN) half only, behind a module parameter, default off.
  2. Read the stock FC mapping on the modem first (read-only `devmem` of
     `QDMA1 + 0x1b0..0x1bc` under stock, or from a v1.2.0 boot, since FE
     reset values tell us the defaults).
  3. Test sustained upload plus OMCI keepalive: `xpon_tx_qdma_drop`,
     `PSE_DROP_CNT`, `omcictl` responsiveness, `tx_watchdog`.

## 2. P1 / reference items

| Item | Finding in our tree | Decision for v1.3.0 |
|---|---|---|
| `09aa9003` `FE_CPORT_SHPR_CFG` 1 Gbit/s shaper | Independent of 950-40. It caps FE→CPU-port egress only. | **Not integrated** (exp3 scope is the gate). Good first A/B candidate: WAN→LAN iperf3 with the switch `RxCtrlDrop` counter. |
| `9f9af74f` RX10–14 to IRQ bank 1 | Needed only with LRO rings 11–14. A no-op without them. | Only together with HW LRO. |
| `d1371303`/`c6c14098`/`6550e839` HW LRO | v1.2.0 (950-29) disables HW GRO on `eth1` (GDM2/QDMA1, shared xPON QDMA). LRO IPv6 assumes b04cf6cb's 80-byte layout, which GW040-NS does not use. | **Deferred.** GDM1 first; never GDM2 before QDMA1 coexistence is proven. |
| `idiazraz` 0022 (NPU RX off) | v1.2.0 already runs MT7916 RX on the host. | Keep NPU RX off. The WED-on-EN7523 discrepancy stays open: check DTS/bootlog. |
| `f6b22a0a`, `413b49cb` RX coalescing | Independent. Complements 950-36. | P2 tuning, after P0 hardware validation. |
| `98465f64` DRAM default / `ppe_version` | Large refactor, high conflict with 950-40. | **Do not backport** onto 6.18.54. |
| `a73220ee` passive `xpon-diag` | Lives in the `net/xpon/` rewrite tree. | Reference only. |
| `idiazraz` 0015 L2B bridged entries | Separate feature. | v1.4.0 candidate. |
| `Kiwironic` `econet-npu.c` / `ClankerNPU` | No top-level licence. | **Not copied.** |

## 3. NAND section of the hand-off

That section belongs to the NAND reliability work on
`origin/fix/overlay-ecc-recovery`, which is maintained separately. That
branch was neither modified nor merged. The protected NAND layout and
recovery paths are unchanged in exp3.
