#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Strict secret, PII, and zero-leak scanner for CI & pre-commit validation
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_DIR"

# Patterns forbidden anywhere in tracked docs, configs, overlay, upstream drafts, or scripts
# (Exclude this scanner script itself from matching its own pattern string)
PATTERN='VNPT06FA|06fa0df1|7c:7b:68|7c7b68|0552D061|81282487|VnT3ch@dm1n|oper@tor|gw040ns-dump|113\.174\.|123\.29\.8\.|2001:ee0:4e23'

HITS=$(grep -rnI -E "$PATTERN" \
	--exclude-dir=.git \
	--exclude-dir=__pycache__ \
	--exclude='.gitignore' \
	--exclude='test_secret_scan.sh' \
	. || true)

if [ -n "$HITS" ]; then
	echo "[FAIL] Secret / personal-data leak detected:" >&2
	echo "$HITS" >&2
	exit 1
fi
echo "[PASS] Secret & personal-data scan clean (0 leaks across repository)"

# Ensure no fabricated/placeholder Signed-off-by or unverified Tested-by tags in upstream/ or docs/upstream/
# (Allows only the owner's authentic DCO identity and verified recovered upstream authors; zero Tested-by allowed)
BAD_SOB=$(grep -rnI -E '^Signed-off-by:' upstream/ docs/upstream/ | \
	grep -vE 'Gia Nguyen <truongphamgianguyen@chilanggialai\.edu\.vn>|Benjamin Larsson <banan@ludd\.ltu\.se>|Matheus Sampaio Queiroga <srherobrine20@gmail\.com>' || true)
BAD_TB=$(grep -rnI -E '^Tested-by:' upstream/ docs/upstream/ || true)
FAB="${BAD_SOB}${BAD_TB}"
if [ -n "$FAB" ]; then
	echo "[FAIL] Unexpected Signed-off-by/Tested-by in upstream drafts:" >&2
	echo "$FAB" >&2
	exit 1
fi
echo "[PASS] Upstream DCO/Tested-by check clean (authentic DCO only, 0 fabricated Tested-by)"
