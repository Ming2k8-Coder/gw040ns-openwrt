# PR #5 (`openwrt/openwrt`) — `airoha: en7523: add reusable QDMA RX sync, BQL batching and trTCM fixes`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Split Patch Files** (independent `airoha_eth` changes, all depend on `0006`):
  - [`0010-airoha-net-airoha-sync-only-received-bytes-on-QDMA-R.patch`](0010-airoha-net-airoha-sync-only-received-bytes-on-QDMA-R.patch) (PR #5a: QDMA RX exact-len DMA sync)
  - [`0011-airoha-net-airoha-batch-per-subqueue-BQL-TX-completi.patch`](0011-airoha-net-airoha-batch-per-subqueue-BQL-TX-completi.patch) (PR #5b: per-subqueue BQL TX completion batching)
  - [`0012-airoha-en7523-fix-WAN-egress-trTCM-token-bucket-shif.patch`](0012-airoha-en7523-fix-WAN-egress-trTCM-token-bucket-shif.patch) (PR #5c: EN7523 WAN egress trTCM bucket shift fix)
- **Depends on**: PR #3 (`airoha_eth` EN7523 support)
- **Origin / Attribution**:
  - `950-01` (RX exact-length DMA sync): `Benjamin Larsson <banan@ludd.ltu.se>` (`Sirherobrine23/airoha_kernel` `2071918b4300`)
  - `950-02` (per-subqueue BQL completion batching) & `950-03` (EN7523 trTCM 1024-byte bucket shift): `Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`
- **DCO**: `Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
Three reusable `airoha_eth` QDMA patches rebased cleanly onto upstream
`airoha_gdm_dev` (Linux `6.18.68`), independent of any out-of-tree xPON/GPON stack:

1. **`950-01` — Sync only received bytes on QDMA RX** (Benjamin Larsson, `2071918b4300`):
   Validate descriptor `len` before calling `dma_sync_single_for_cpu()`, avoiding
   unnecessary cache invalidation of trailing buffer bytes on non-coherent ARMv7.
2. **`950-02` — Batch per-subqueue BQL TX completions & shorten `q->lock`**:
   Aggregate `netdev_tx_completed_queue()` in an 8-slot stack batch table (with
   exact 1:1 flush on overflow and end of NAPI poll) and move `napi_consume_skb()`
   outside `q->lock`.
3. **`950-03` — EN7523 WAN egress trTCM 1024-byte token bucket shift**:
   Match EN7523 byte-mode hardware encoding (`1024 << shift`: CBS 32 KiB -> 5,
   PBS 64 KiB -> 6) instead of `(1 << shift)`.

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Cleanly compiled in `airoha_eth.o` on `openwrt@2d24f29baa2b`.
- Offline C accounting/bounds regression suite (`tests/test_bql_rcu_accounting.c`) passed with `-Wall -Wextra -Werror`.
- Equivalent `950-02`/`950-03` behavior previously validated on GW040-NS hardware under `openwrt@9b95be9` (Linux `6.18.54`).

### Not Tested
- Physical hardware throughput, latency, and completion-parity benchmarks on the rebased `openwrt@2d24f29baa2b` (`airoha_gdm_dev`, Linux `6.18.68`) build have **not** yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
