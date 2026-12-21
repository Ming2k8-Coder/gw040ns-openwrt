#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Synthetic unit tests for gw040ns-omci-autoseed (zero real device data).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/overlay/target/linux/airoha/en7523/base-files/usr/sbin/gw040ns-omci-autoseed"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Mock uci binary backed by a state file
UCI_STATE="$TMP/uci.state"
touch "$UCI_STATE"
MOCK_BIN="$TMP/bin"
mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/uci" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  -q) shift ;;
esac
case "${1:-}" in
  get)
    key="${2:-}"
    if [ "$key" = "omci.main" ]; then exit 0; fi
    grep -E "^${key}=" "$MOCK_UCI_STATE" 2>/dev/null | head -n1 | cut -d= -f2- || true
    ;;
  batch)
    while IFS= read -r line; do
      case "$line" in
        set\ *)
          kv="${line#set }"
          k="${kv%%=*}"
          v="${kv#*=}"
          v="${v#\'}"
          v="${v%\'}"
          grep -v -E "^${k}=" "$MOCK_UCI_STATE" > "$MOCK_UCI_STATE.tmp" 2>/dev/null || true
          mv "$MOCK_UCI_STATE.tmp" "$MOCK_UCI_STATE"
          printf '%s=%s\n' "$k" "$v" >> "$MOCK_UCI_STATE"
          ;;
      esac
    done
    ;;
esac
EOF
chmod +x "$MOCK_BIN/uci"
export MOCK_UCI_STATE="$UCI_STATE"

# 1. Valid synthetic Proline reservearea binary (2 MiB)
BIN="$TMP/reserve.bin"
dd if=/dev/zero of="$BIN" bs=1024 count=2048 2>/dev/null
printf 'GW040-NS' | dd of="$BIN" bs=1 seek=1310764 conv=notrunc 2>/dev/null   # 0x14002c
printf 'ABCD12345678' | dd of="$BIN" bs=1 seek=1311388 conv=notrunc 2>/dev/null # 0x14029c

PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
grep -qx "omci.main.serial=ABCD12345678" "$UCI_STATE"
grep -qx "omci.main.vendor_id=ABCD" "$UCI_STATE"
grep -qx "omci.main.hardware_version=GW040-NS" "$UCI_STATE"
grep -qx "omci.main.equipment_id=GW040-NS" "$UCI_STATE"
echo "[PASS] 1. Valid synthetic reservearea auto-seeds OMCI identity"

# 2. Existing serial must NOT be overwritten
printf 'ZYXW87654321' | dd of="$BIN" bs=1 seek=1311388 conv=notrunc 2>/dev/null
PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
grep -qx "omci.main.serial=ABCD12345678" "$UCI_STATE"
echo "[PASS] 2. Existing omci.main.serial preserved (no overwrite)"

# 3. Invalid/corrupt serial in reservearea must fail-closed (leave empty)
: > "$UCI_STATE"
printf 'BAD!SERIAL!!' | dd of="$BIN" bs=1 seek=1311388 conv=notrunc 2>/dev/null
PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
if grep -q "^omci.main.serial=" "$UCI_STATE"; then
    echo "FAIL: invalid serial should not be seeded" >&2; exit 1
fi
echo "[PASS] 3. Invalid reservearea serial rejected fail-closed"
