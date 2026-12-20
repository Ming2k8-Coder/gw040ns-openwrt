#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Verify 100% patch series coverage, unified diff syntax, and zero-fuzz dry-run where kernel tree exists
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PATCH_DIR="$REPO_DIR/overlay/target/linux/airoha/patches-6.18"

# 1. Verify every patch in overlay/ is mapped to exactly one upstream/series/*/SERIES.txt
python3 - "$REPO_DIR" <<'PY'
import pathlib, sys

repo = pathlib.Path(sys.argv[1])
patch_dir = repo / "overlay/target/linux/airoha/patches-6.18"
all_patches = sorted(p.name for p in patch_dir.glob("*.patch"))

mapped = {}
dups = []
missing_files = []

for st in sorted((repo / "upstream/series").glob("*/SERIES.txt")):
    series_name = st.parent.name
    for raw in st.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if not (patch_dir / line).is_file():
            missing_files.append(f"{series_name}: {line}")
        if line in mapped:
            dups.append(f"{line} in both {mapped[line]} and {series_name}")
        mapped[line] = series_name

orphans = sorted(set(all_patches) - set(mapped.keys()))
assert not missing_files, f"Missing patch files referenced in SERIES.txt: {missing_files}"
assert not dups, f"Duplicate patch assignments: {dups}"
assert not orphans, f"Unassigned patches in overlay: {orphans}"
print(f"[PASS] All {len(all_patches)} kernel patches mapped cleanly across upstream/series/*/SERIES.txt (0 orphans, 0 duplicates)")
PY

# 2. Validate every patch has well-formed unified diff hunks
bad_syntax=0
for p in "$PATCH_DIR"/*.patch; do
	if ! grep -q '^--- ' "$p" || ! grep -q '^+++ ' "$p" || ! grep -q '^@@ ' "$p"; then
		echo "[FAIL] Malformed unified diff: $(basename "$p")" >&2
		bad_syntax=1
	fi
done
[ "$bad_syntax" -eq 0 ]
echo "[PASS] Unified diff syntax verified across all patches"

# 3. Verify zero-fuzz (--fuzz=0) reverse + forward round-trip when LINUX_SRC is explicitly supplied (e.g. CI build)
KSRC="${LINUX_SRC:-}"
if [ -n "$KSRC" ] && [ -d "$KSRC/drivers/net/ethernet/airoha" ]; then
	TMP_RT="$(mktemp -d /tmp/gw040ns-patch-rt.XXXXXX)"
	trap 'rm -rf "$TMP_RT"' EXIT
	mkdir -p "$TMP_RT/drivers/net/ethernet"
	cp -a "$KSRC/drivers/net/ethernet/airoha" "$TMP_RT/drivers/net/ethernet/"

	STACK=(
		950-35-airoha-eth-en7523-xpon-wan-bql-minimum.patch
		950-36-airoha-eth-per-subqueue-tx-completion-batching.patch
		950-37-airoha-eth-rcu-indexed-gpon-service-lookup.patch
		950-38-airoha-eth-percpu-xpon-dataplane-stats.patch
		950-39-airoha-eth-qdma-rx-sync-len-optimization.patch
	)
	for ((i=${#STACK[@]}-1; i>=0; i--)); do
		patch -d "$TMP_RT" -p1 -R --fuzz=0 -s < "$PATCH_DIR/${STACK[$i]}"
	done
	for p in "${STACK[@]}"; do
		patch -d "$TMP_RT" -p1 --fuzz=0 -s < "$PATCH_DIR/$p"
	done
	diff -rq "$KSRC/drivers/net/ethernet/airoha" "$TMP_RT/drivers/net/ethernet/airoha"
	echo "[PASS] Zero-fuzz (--fuzz=0) reverse + forward round-trip verified byte-identical for 950-35..950-39"
else
	echo "[INFO] Local Linux 6.18.54 build_dir not present; skipped live-tree --fuzz=0 round-trip check"
fi
