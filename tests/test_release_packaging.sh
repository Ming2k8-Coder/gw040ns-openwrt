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
printf '%s\0' "$@" >> "$MOCK_GH_NUL"
printf '\n' >> "$MOCK_GH_NUL"
STATE_FILE="${MOCK_STATE_FILE:-/dev/null}"
case "${1:-}" in
  api)
    case "$*" in
      *"-X POST"*)
        [ "${MOCK_GH_MODE:-ok}" = "race_422" ] && { echo "HTTP 422: already exists" >&2; exit 1; }
        echo "1" > "$STATE_FILE"
        echo '{"id":999,"upload_url":"https://uploads.example.test/repos/gianguyen14/gw040ns-openwrt/releases/999/assets{?name,label}"}'
        exit 0 ;;
      *"-X DELETE"*)
        [ "${MOCK_CLEANUP_FAIL:-0}" = "1" ] && { echo "HTTP 500: delete failed" >&2; exit 1; }
        exit 0 ;;
      *"releases/999"*)
        [ "${MOCK_DRAFT_PUBLISHED:-0}" = "1" ] && { echo "false"; exit 0; }
        echo "true"; exit 0 ;;
      *)
        [ "${MOCK_GH_MODE:-ok}" = "missing_tag" ] && { echo "HTTP 404" >&2; exit 1; }
        if [ "${MOCK_TAG_MOVED_AFTER_POST:-0}" = "1" ] && [ -f "$STATE_FILE" ]; then
          case "$*" in
            *".object.type"*) echo "commit"; exit 0 ;;
            *".object.sha"*) printf 'deadbeef%.0s' {1..8}; echo; exit 0 ;;
          esac
        fi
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
esac
exit 1
EOF

cat > "$MOCK_BIN/curl" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' "$@" >> "$MOCK_CURL_NUL"
printf '\n' >> "$MOCK_CURL_NUL"
[ "${MOCK_UPLOAD_FAIL:-0}" = "1" ] && { echo "HTTP 500: upload failed" >&2; exit 1; }
exit 0
EOF
chmod +x "$MOCK_BIN/gh" "$MOCK_BIN/curl"

ASSETS="$TMP/assets"
mkdir -p "$ASSETS/ignored_subdir"
printf 'bin-data' > "$ASSETS/fw image.bin"
printf 'tar-data' > "$ASSETS/patches.tar.gz"
printf 'ignore-me' > "$ASSETS/ignored_subdir/nested.txt"
SHA_A="$(printf 'a%.0s' {1..64})"

# 1. Empty directory fails closed
EMPTY_DIR="$TMP/empty"
mkdir -p "$EMPTY_DIR"
export MOCK_GH_NUL="$TMP/gh1.nul" MOCK_CURL_NUL="$TMP/curl1.nul" MOCK_GH_MODE="ok" MOCK_STATE_FILE="$TMP/s1"
export MOCK_TAG_MOVED_AFTER_POST=0 MOCK_UPLOAD_FAIL=0 MOCK_DRAFT_PUBLISHED=0 MOCK_CLEANUP_FAIL=0
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$EMPTY_DIR" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: empty dir should fail" >&2; exit 1
fi
echo "[PASS] 1. Empty release-assets fails closed"

# 2. Missing tag / wrong SHA fails closed before POST
export MOCK_GH_NUL="$TMP/gh2.nul" MOCK_CURL_NUL="$TMP/curl2.nul" MOCK_STATE_FILE="$TMP/s2"
export MOCK_GH_MODE="missing_tag"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: missing tag should fail" >&2; exit 1
fi
export MOCK_GH_MODE="wrong_sha"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: wrong SHA should fail" >&2; exit 1
fi
if tr '\0' ' ' < "$MOCK_GH_NUL" | grep -q "POST"; then
    echo "FAIL: POST called despite tag failure" >&2; exit 1
fi
echo "[PASS] 2. Missing tag & SHA mismatch fail closed before POST"

# 3. Filename with '#' fails closed
HASH_DIR="$TMP/hash_assets"
mkdir -p "$HASH_DIR"
printf 'x' > "$HASH_DIR/firmware#1.bin"
export MOCK_GH_NUL="$TMP/gh3.nul" MOCK_CURL_NUL="$TMP/curl3.nul" MOCK_GH_MODE="ok" MOCK_STATE_FILE="$TMP/s3"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$HASH_DIR" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: '#' filename should fail" >&2; exit 1
fi
echo "[PASS] 3. Unsupported '#' filename rejected fail-closed"

# 4. Two-runner race / 422 fails closed without DELETE
export MOCK_GH_NUL="$TMP/gh4.nul" MOCK_CURL_NUL="$TMP/curl4.nul" MOCK_GH_MODE="race_422" MOCK_STATE_FILE="$TMP/s4"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: 422 race should fail" >&2; exit 1
fi
if tr '\0' ' ' < "$MOCK_GH_NUL" | grep -q "DELETE"; then
    echo "FAIL: DELETE called on existing release!" >&2; exit 1
fi
echo "[PASS] 4. Existing release / race (422) fails closed without DELETE"

# 5. Tag moved after POST -> cleans up own draft id=999 and fails closed
export MOCK_GH_NUL="$TMP/gh5.nul" MOCK_CURL_NUL="$TMP/curl5.nul" MOCK_GH_MODE="ok" MOCK_STATE_FILE="$TMP/s5"
export MOCK_TAG_MOVED_AFTER_POST=1
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: tag move after POST should fail" >&2; exit 1
fi
tr '\0' ' ' < "$MOCK_GH_NUL" | grep -q "DELETE repos/gianguyen14/gw040ns-openwrt/releases/999"
echo "[PASS] 5. Tag changed after POST cleans up own draft id=999"

# 6. Upload failure: refuses DELETE if draft was published, surfaces error if DELETE fails, deletes own draft when draft==true
export MOCK_TAG_MOVED_AFTER_POST=0 MOCK_UPLOAD_FAIL=1 MOCK_DRAFT_PUBLISHED=1
export MOCK_GH_NUL="$TMP/gh6.nul" MOCK_CURL_NUL="$TMP/curl6.nul" MOCK_STATE_FILE="$TMP/s6"
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: upload failure should fail" >&2; exit 1
fi
if tr '\0' ' ' < "$MOCK_GH_NUL" | grep -q "DELETE"; then
    echo "FAIL: deleted published release!" >&2; exit 1
fi
export MOCK_DRAFT_PUBLISHED=0 MOCK_CLEANUP_FAIL=1
if PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A" 2>/dev/null; then
    echo "FAIL: cleanup failure should fail" >&2; exit 1
fi
echo "[PASS] 6. Refuses deleting published release & surfaces cleanup failure"

# 7. Full success: NUL-delimited curl upload URLs (bound to id=999) match SHA256SUMS
export MOCK_UPLOAD_FAIL=0 MOCK_CLEANUP_FAIL=0
export MOCK_GH_NUL="$TMP/gh7.nul" MOCK_CURL_NUL="$TMP/curl7.nul" MOCK_STATE_FILE="$TMP/s7"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/package-release.sh" "$ASSETS" "v1.2.1-rc1" "gianguyen14/gw040ns-openwrt" "$SHA_A"
PY_BIN=""
for p in python3 python; do
    if command -v "$p" >/dev/null 2>&1 && "$p" -c "import sys" >/dev/null 2>&1; then
        PY_BIN="$p"
        break
    fi
done
"$PY_BIN" - "$MOCK_CURL_NUL" "$ASSETS/SHA256SUMS" <<'PY'
import sys, urllib.parse
raw = open(sys.argv[1], 'rb').read().split(b'\n')
urls = []
for rec in raw:
    if not rec: continue
    parts = [p.decode('utf-8') for p in rec.split(b'\0') if p]
    u = [p for p in parts if p.startswith('https://uploads.example.test/')][0]
    assert '/releases/999/assets?name=' in u, f'Not bound to release 999: {u}'
    urls.append(urllib.parse.unquote(u.split('?name=', 1)[1]))
sums = [l.split(None, 1)[1].rstrip('\r\n').lstrip('*') for l in open(sys.argv[2], encoding='utf-8')]
assert urls == sums + ['SHA256SUMS'], f'Mismatch: {urls} vs {sums}'
assert 'ignored_subdir' not in urls
PY
echo "[PASS] 7. NUL-delimited upload_url (bound to id=999) matches SHA256SUMS"
