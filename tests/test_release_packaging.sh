#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Dry-run & mock tests for scripts/package-release.sh (no real GitHub Release created).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

MOCK_BIN="$TMP/bin"
mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_GH_LOG"
case "${1:-}" in
  api)
    case "$*" in
      *"-X POST"*)
        [ "${MOCK_GH_MODE:-ok}" = "race_422" ] && { echo "HTTP 422: already exists" >&2; exit 1; }
        echo "999"; exit 0 ;;
      *"-X DELETE"*)
        exit 0 ;;
      *)
        [ "${MOCK_GH_MODE:-ok}" = "missing_tag" ] && { echo "HTTP 404" >&2; exit 1; }
        case "$*" in
          *".object.type"*) echo "commit"; exit 0 ;;
          *".object.sha"*)
            if [ "${MOCK_GH_MODE:-ok}" = "wrong_sha" ]; then
              printf 'deadbeef%.0s' {1..8}; echo
            else
              printf 'a%.0s' {1..64}; echo
            fi
            exit 0 ;;
        esac ;;
    esac ;;
  release)
    [ "${2:-}" = "upload" ] && {
      [ "${MOCK_GH_MODE:-ok}" = "upload_fail" ] && { echo "upload failed" >&2; exit 1; }
      exit 0
    } ;;
esac
exit 1
EOF
chmod +x "$MOCK_BIN/gh"

ASSETS="$TMP/assets"
mkdir -p "$ASSETS/ignored_subdir"
printf 'bin-data' > "$ASSETS/fw image.bin"
printf 'tar-data' > "$ASSETS/patches.tar.gz"
printf 'ignore-me' > "$ASSETS/ignored_subdir/nested.txt"

# 1. Empty directory fails closed
EMPTY_DIR="$TMP/empty"
mkdir -p "$EMPTY_DIR"
export MOCK_GH_LOG="$TMP/gh1.log"
export MOCK_GH_MODE="ok"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$EMPTY_DIR" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: empty dir should fail" >&2; exit 1
fi
echo "[PASS] 1. Empty release-assets fails closed"

# 2. Missing tag / wrong SHA fails closed before POST
export MOCK_GH_LOG="$TMP/gh2.log"
export MOCK_GH_MODE="missing_tag"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: missing tag should fail" >&2; exit 1
fi
export MOCK_GH_MODE="wrong_sha"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: wrong SHA should fail" >&2; exit 1
fi
if grep -q "POST" "$MOCK_GH_LOG"; then
    echo "FAIL: POST called despite tag failure" >&2; exit 1
fi
echo "[PASS] 2. Missing tag & SHA mismatch fail closed before POST"

# 3. Filename with '#' fails closed
HASH_DIR="$TMP/hash_assets"
mkdir -p "$HASH_DIR"
printf 'x' > "$HASH_DIR/firmware#1.bin"
export MOCK_GH_LOG="$TMP/gh3.log"
export MOCK_GH_MODE="ok"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$HASH_DIR" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: '#' filename should fail" >&2; exit 1
fi
echo "[PASS] 3. Unsupported '#' filename rejected fail-closed"

# 4. Two-runner race / existing release (422) fails closed WITHOUT calling DELETE
export MOCK_GH_LOG="$TMP/gh4.log"
export MOCK_GH_MODE="race_422"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: 422 race should fail" >&2; exit 1
fi
if grep -q "DELETE" "$MOCK_GH_LOG"; then
    echo "FAIL: DELETE called on existing release!" >&2; exit 1
fi
echo "[PASS] 4. Existing release / race (422) fails closed without DELETE"

# 5. Upload failure cleans up ONLY own draft id=999
export MOCK_GH_LOG="$TMP/gh5.log"
export MOCK_GH_MODE="upload_fail"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})" 2>/dev/null; then
    echo "FAIL: upload failure should fail" >&2; exit 1
fi
grep -q "repos/gianguyen14/gw040ns-openwrt/releases/999" "$MOCK_GH_LOG"
grep -q "DELETE" "$MOCK_GH_LOG"
echo "[PASS] 5. Upload failure deletes only own draft id=999"

# 6. Full success: exact per-argument upload list matches SHA256SUMS
export MOCK_GH_LOG="$TMP/gh6.log"
export MOCK_GH_MODE="ok"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$(printf 'a%.0s' {1..64})"
UPLOAD_LINE="$(grep '^release upload ' "$MOCK_GH_LOG")"
echo "$UPLOAD_LINE" | grep -q -- "-- fw image.bin patches.tar.gz SHA256SUMS$"
if echo "$UPLOAD_LINE" | grep -q "ignored_subdir"; then
    echo "FAIL: subdirectory leaked into upload" >&2; exit 1
fi
echo "[PASS] 6. Exact per-argument upload list matches SHA256SUMS"
