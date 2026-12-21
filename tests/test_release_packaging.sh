#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Dry-run & mock tests for scripts/package-release.sh (no real GitHub Release created).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Empty directory must fail closed
EMPTY_DIR="$TMP/empty"
mkdir -p "$EMPTY_DIR"
if bash "$ROOT/scripts/package-release.sh" "$EMPTY_DIR" "v1.2.1-rc1" "owner/repo" 2>/dev/null; then
    echo "FAIL: empty directory should fail" >&2
    exit 1
fi
echo "[PASS] Empty release-assets fails closed"

# 2. Filenames with spaces + subdirectory ignored + exact file list passed to gh
ASSETS="$TMP/assets"
mkdir -p "$ASSETS/ignored_subdir"
printf 'bin-data' > "$ASSETS/fw image.bin"
printf 'tar-data' > "$ASSETS/patches.tar.gz"
printf 'ignore-me' > "$ASSETS/ignored_subdir/nested.txt"

MOCK_BIN="$TMP/bin"
mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "$*" > "$MOCK_GH_LOG"
exit 0
EOF
chmod +x "$MOCK_BIN/gh"

export MOCK_GH_LOG="$TMP/gh.log"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt"

grep -q -- "--repo gianguyen14/gw040ns-openwrt" "$MOCK_GH_LOG"
grep -q -- "--draft" "$MOCK_GH_LOG"
grep -q -- "--prerelease" "$MOCK_GH_LOG"
grep -q -- "fw image.bin" "$MOCK_GH_LOG"
grep -q -- "patches.tar.gz" "$MOCK_GH_LOG"
grep -q -- "SHA256SUMS" "$MOCK_GH_LOG"
if grep -q -- "ignored_subdir" "$MOCK_GH_LOG"; then
    echo "FAIL: subdirectory leaked into gh release create" >&2
    exit 1
fi
if grep -q -- "SHA256SUMS" "$ASSETS/SHA256SUMS"; then
    echo "FAIL: SHA256SUMS hashed itself" >&2
    exit 1
fi
echo "[PASS] Spaces, non-.bin artifacts, and subdirectory exclusion verified"

# 3. Existing release / atomic gh failure must fail closed
cat > "$MOCK_BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "release already exists" >&2
exit 1
EOF
chmod +x "$MOCK_BIN/gh"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.0-gw040ns" "gianguyen14/gw040ns-openwrt" 2>/dev/null; then
    echo "FAIL: existing release error should fail closed" >&2
    exit 1
fi
echo "[PASS] Existing release / non-zero gh exit fails closed"
