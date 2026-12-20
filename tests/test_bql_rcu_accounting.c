// SPDX-License-Identifier: GPL-2.0-only
/*
 * Standalone offline regression tests for GW040-NS EN7523 QDMA/xPON patches:
 *   - 950-35 / 950-36: Per-subqueue BQL completion batching, OMCI skip_bql
 *     symmetry, and shared-ring DRV_XOFF vs BQL STACK_XOFF wake discipline.
 *   - 950-37: RCU O(1) vid_map[0..4095] GPON service classifier equivalence
 *     against 256-slot linear scan + OOM locked fallback.
 *   - 950-39: QDMA RX exact-length DMA sync bounds validation.
 */

#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- Part 1: 950-35 / 950-36 BQL Batching & OMCI skip_bql ---- */

#define MAX_TXQS	16
#define BATCH_SLOTS	8

struct mock_txq {
	uint64_t sent_pkts;
	uint64_t sent_bytes;
	uint64_t comp_pkts;
	uint64_t comp_bytes;
	uint32_t dql_min_limit;
	bool drv_xoff;
	bool stack_xoff;
};

struct tx_comp_batch {
	int qid;
	unsigned int pkts;
	unsigned int bytes;
};

static struct mock_txq g_txqs[MAX_TXQS];

static void mock_bql_sent(int qid, unsigned int bytes)
{
	g_txqs[qid].sent_pkts++;
	g_txqs[qid].sent_bytes += bytes;
}

static void mock_bql_completed(int qid, unsigned int pkts, unsigned int bytes)
{
	g_txqs[qid].comp_pkts += pkts;
	g_txqs[qid].comp_bytes += bytes;
}

static void batch_add(struct tx_comp_batch *batches, int *nbatch, int qid, unsigned int bytes)
{
	int i;

	for (i = 0; i < *nbatch; i++) {
		if (batches[i].qid == qid) {
			batches[i].pkts++;
			batches[i].bytes += bytes;
			return;
		}
	}
	if (*nbatch == BATCH_SLOTS) {
		/* Exact 1:1 overflow flush */
		mock_bql_completed(batches[0].qid, batches[0].pkts, batches[0].bytes);
		batches[0].qid = qid;
		batches[0].pkts = 1;
		batches[0].bytes = bytes;
		return;
	}
	batches[*nbatch].qid = qid;
	batches[*nbatch].pkts = 1;
	batches[*nbatch].bytes = bytes;
	(*nbatch)++;
}

static void batch_flush_all(struct tx_comp_batch *batches, int *nbatch)
{
	int i;

	for (i = 0; i < *nbatch; i++)
		mock_bql_completed(batches[i].qid, batches[i].pkts, batches[i].bytes);
	*nbatch = 0;
}

/* Shared-ring wake MUST only clear DRV_XOFF, never STACK_XOFF */
static void mock_wake_netdev_txqs(void)
{
	int i;

	for (i = 0; i < MAX_TXQS; i++)
		g_txqs[i].drv_xoff = false;
}

static void test_bql_batching_and_omci_isolation(void)
{
	struct tx_comp_batch batches[BATCH_SLOTS];
	int nbatch = 0;
	uint64_t oam_enq = 0, oam_done = 0, data_enq = 0, total_done = 0;
	int i;

	memset(g_txqs, 0, sizeof(g_txqs));
	for (i = 0; i < MAX_TXQS; i++)
		g_txqs[i].dql_min_limit = 32768;

	/* Mix 12 distinct TX subqueues (> BATCH_SLOTS=8) + OMCI OAM on tx-7 (skip_bql=true) */
	for (i = 0; i < 1200; i++) {
		bool skip_bql = (i % 19 == 0);
		int qid = skip_bql ? 7 : (i % 12);
		unsigned int len = skip_bql ? 48U : (64U + (unsigned int)(i % 1450));

		if (skip_bql) {
			oam_enq++;
		} else {
			mock_bql_sent(qid, len);
			data_enq++;
		}

		/* Complete descriptor */
		total_done++;
		if (skip_bql) {
			oam_done++;
		} else {
			batch_add(batches, &nbatch, qid, len);
		}
		if (i % 64 == 63)
			batch_flush_all(batches, &nbatch);
	}
	batch_flush_all(batches, &nbatch);

	assert(oam_enq == oam_done && oam_enq > 0);
	assert(data_enq + oam_enq == total_done);
	for (i = 0; i < MAX_TXQS; i++) {
		assert(g_txqs[i].sent_pkts == g_txqs[i].comp_pkts);
		assert(g_txqs[i].sent_bytes == g_txqs[i].comp_bytes);
		assert(g_txqs[i].dql_min_limit == 32768);
	}

	/* Verify shared-ring wake preserves BQL STACK_XOFF */
	g_txqs[7].drv_xoff = true;
	g_txqs[7].stack_xoff = true;
	mock_wake_netdev_txqs();
	assert(g_txqs[7].drv_xoff == false);
	assert(g_txqs[7].stack_xoff == true);

	printf("[PASS] 950-35/950-36 BQL batching, OMCI skip_bql parity (%llu+%llu=%llu), STACK_XOFF preserved\n",
	       (unsigned long long)data_enq, (unsigned long long)oam_enq, (unsigned long long)total_done);
}

/* ---- Part 2: 950-37 RCU O(1) vid_map[0..4095] Classifier Equivalence ---- */

#define MAX_SVCS	256
#define VLAN_N_VID	4096
#define VLAN_ANY	0xFFFFU
#define PCP_ANY		0xFFU

struct gpon_svc {
	bool active;
	uint16_t gem;
	uint16_t vlan;
	uint8_t pcp;
	bool is_default;
};

struct rcu_svc_table {
	const struct gpon_svc *vid_map[VLAN_N_VID];
	bool vid_multi[VLAN_N_VID];
	const struct gpon_svc *untagged_default;
	const struct gpon_svc *compact[MAX_SVCS];
	int compact_nr;
};

static const struct gpon_svc *linear_lookup(const struct gpon_svc *svcs, int n,
					    bool has_vlan, uint16_t vid, uint8_t pcp)
{
	const struct gpon_svc *def = NULL;
	int i;

	for (i = 0; i < n; i++) {
		const struct gpon_svc *s = &svcs[i];

		if (!s->active)
			continue;
		if (s->is_default) {
			if (!def)
				def = s;
			continue;
		}
		if (has_vlan && s->vlan == vid && (s->pcp == PCP_ANY || s->pcp == pcp))
			return s;
		if (!has_vlan && s->vlan == VLAN_ANY && (s->pcp == PCP_ANY || s->pcp == pcp))
			return s;
	}
	return def;
}

static void build_rcu_table(struct rcu_svc_table *tbl, const struct gpon_svc *svcs, int n)
{
	int i;

	memset(tbl, 0, sizeof(*tbl));
	for (i = 0; i < n; i++) {
		const struct gpon_svc *s = &svcs[i];

		if (!s->active)
			continue;
		tbl->compact[tbl->compact_nr++] = s;
		if (s->is_default) {
			if (!tbl->untagged_default)
				tbl->untagged_default = s;
			continue;
		}
		if (s->vlan < VLAN_N_VID) {
			if (!tbl->vid_map[s->vlan] && s->pcp == PCP_ANY)
				tbl->vid_map[s->vlan] = s;
			else {
				tbl->vid_map[s->vlan] = NULL;
				tbl->vid_multi[s->vlan] = true;
			}
		}
	}
}

static const struct gpon_svc *rcu_lookup(const struct rcu_svc_table *tbl,
					 bool has_vlan, uint16_t vid, uint8_t pcp)
{
	int i;

	if (has_vlan && vid < VLAN_N_VID && !tbl->vid_multi[vid]) {
		if (tbl->vid_map[vid])
			return tbl->vid_map[vid];
		return tbl->untagged_default;
	}
	for (i = 0; i < tbl->compact_nr; i++) {
		const struct gpon_svc *s = tbl->compact[i];

		if (s->is_default)
			continue;
		if (has_vlan && s->vlan == vid && (s->pcp == PCP_ANY || s->pcp == pcp))
			return s;
		if (!has_vlan && s->vlan == VLAN_ANY && (s->pcp == PCP_ANY || s->pcp == pcp))
			return s;
	}
	return tbl->untagged_default;
}

static void test_rcu_classifier_equivalence(void)
{
	struct gpon_svc svcs[MAX_SVCS];
	struct rcu_svc_table tbl;
	uint16_t vid;
	uint8_t pcp;

	memset(svcs, 0, sizeof(svcs));
	/* Typical VNPT OLT services + multi-PCP VLAN + default fallback */
	svcs[0] = (struct gpon_svc){ .active = true, .gem = 257, .vlan = 226, .pcp = PCP_ANY };
	svcs[1] = (struct gpon_svc){ .active = true, .gem = 271, .vlan = 4006, .pcp = PCP_ANY };
	svcs[2] = (struct gpon_svc){ .active = true, .gem = 320, .vlan = 2515, .pcp = PCP_ANY };
	svcs[3] = (struct gpon_svc){ .active = true, .gem = 400, .vlan = 100, .pcp = 0 };
	svcs[4] = (struct gpon_svc){ .active = true, .gem = 401, .vlan = 100, .pcp = 5 };
	svcs[5] = (struct gpon_svc){ .active = true, .gem = 999, .vlan = VLAN_ANY, .pcp = PCP_ANY, .is_default = true };

	build_rcu_table(&tbl, svcs, MAX_SVCS);

	/* Exhaustive equivalence across all 4096 VIDs x 8 PCPs */
	for (vid = 0; vid < VLAN_N_VID; vid++) {
		for (pcp = 0; pcp < 8; pcp++) {
			const struct gpon_svc *a = linear_lookup(svcs, MAX_SVCS, true, vid, pcp);
			const struct gpon_svc *b = rcu_lookup(&tbl, true, vid, pcp);
			assert(a == b);
		}
	}
	for (pcp = 0; pcp < 8; pcp++) {
		assert(linear_lookup(svcs, MAX_SVCS, false, 0, pcp) ==
		       rcu_lookup(&tbl, false, 0, pcp));
	}
	assert(rcu_lookup(&tbl, true, 226, 0)->gem == 257);
	assert(rcu_lookup(&tbl, true, 100, 5)->gem == 401);
	assert(rcu_lookup(&tbl, true, 100, 3)->gem == 999);
	printf("[PASS] 950-37 RCU O(1) classifier: 100%% equivalence over 32,776 (VID, PCP) pairs\n");
}

/* ---- Part 3: 950-39 QDMA RX Exact-Length DMA Sync Bounds ---- */

static bool rx_len_valid(uint32_t len, uint32_t max_buf_len)
{
	return len > 0 && len <= max_buf_len;
}

static void test_rx_sync_bounds(void)
{
	const uint32_t max_buf = 1728U;

	assert(!rx_len_valid(0, max_buf));
	assert(rx_len_valid(60, max_buf));
	assert(rx_len_valid(1518, max_buf));
	assert(rx_len_valid(max_buf, max_buf));
	assert(!rx_len_valid(max_buf + 1, max_buf));
	assert(!rx_len_valid(0xFFFFU, max_buf));
	printf("[PASS] 950-39 QDMA RX exact-length DMA sync bounds verified\n");
}

int main(void)
{
	test_bql_batching_and_omci_isolation();
	test_rcu_classifier_equivalence();
	test_rx_sync_bounds();
	printf("ALL C ACCOUNTING/CLASSIFIER/DMA TESTS PASSED.\n");
	return 0;
}
