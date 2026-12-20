# Series 07 — Reusable Airoha EN7523 QDMA & Ethernet Improvements

## Proposed Upstream Commit Titles
1. `net: airoha: fix EN7523 WAN egress trTCM token bucket shift` (`950-33`)
2. `net: airoha: batch per-subqueue BQL TX completions and shorten q->lock hold time` (`950-36`)
3. `net: airoha: sync only received packet length on QDMA RX` (`950-39`)
4. `net: airoha: en7523: set WAN BQL minimum, isolate OAM skip_bql, and fix shared-ring wake` (`950-35`)

## Scope (Reusable SoC / `airoha_eth` Improvements)
These four patches are **general `airoha_eth` / QDMA engineering improvements** that benefit EN7523 (and in the case of `950-36` and `950-39`, potentially AN7581/AN7583 as well after cross-SoC verification):

1. **`950-33` — EN7523 WAN Egress trTCM Bucket Shift**:
   - Fixes token bucket shift calculation for EN7523 (`1024 << shift`: `CBS=5`, `PBS=6`) matching hardware register granularity.
2. **`950-36` — Per-Subqueue TX Completion Batching & Lock-Shortened Reclaim**:
   - Aggregates `netdev_tx_completed_queue()` per Linux TX subqueue per NAPI poll (8-slot stack batch table with exact 1:1 overflow flush) instead of calling `netdev_tx_completed_queue(txq, 1, skb->len)` per packet inside `q->lock`.
   - Moves `napi_consume_skb()` outside `q->lock` to shorten spinlock hold time on dual-core ARMv7.
   - Validated on physical GW040-NS hardware (`v1.1.3-exp1` & `v1.2.0`: exact 1:1 enqueue/completion parity, 0 drops) + offline C unit tests (`tests/test_bql_rcu_accounting.c`).
3. **`950-39` — Exact-Length QDMA RX DMA Cache Sync**:
   - Validates descriptor `len` bounds before calling `dma_sync_single_for_cpu(dev, addr, len, dir)` instead of invalidating the full RX buffer (`SKB_WITH_OVERHEAD(buf_size)` ~1728 B), avoiding ~90% unnecessary cache invalidations on small TCP ACKs on non-coherent ARMv7.
   - Validated on physical GW040-NS hardware (`v1.2.0`: `PASS=9, WARN=0, FAIL=0`).
4. **`950-35` — EN7523 GPON WAN BQL Minimum (32 KiB), OAM `skip_bql` & Shared-Ring Wake**:
   - Sets `netdev_queue_set_dql_min_limit(txq, 32768)` on EN7523 GPON-managed WAN TX queues, preventing Linux DQL from collapsing to `3036 B` (`2 x 1518 B`) under GPON DBA grant jitter (which capped Wi-Fi Internet upload at ~130 Mbps; raised to >300 Mbps on hardware).
   - Fixes `airoha_qdma_wake_netdev_txqs()` to clear only `DRV_XOFF` via `netif_tx_wake_queue()` without bypassing BQL `STACK_XOFF`.
   - Adds per-descriptor `bool skip_bql` to isolate unlocked OAM TX from BQL accounting, explicit `dma_wmb()` before doorbell, and ARMv7-safe atomic64 watermarks.
   - **Note for upstream submission**: Split `950-35` into (a) pure `airoha_eth` shared-ring wake + `dma_wmb()` fix, and (b) xPON-dependent `skip_bql` + BQL `min_limit` (Series 08 prerequisite).

## Upstream Prerequisites & Rebase Notes
- Must be rebased onto OpenWrt `main` (`2d24f29baa2b`) after Series 03 (`airoha_gdm_dev` refactor `161-*`/`165-*`).
- `950-36` and `950-39` are completely independent of xPON/GPON and can be submitted directly to Linux `net-next` / `airoha_eth` maintainers once rebased and tested on AN7581/EN7523.

## Canonical Patch List
See `SERIES.txt`.

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
