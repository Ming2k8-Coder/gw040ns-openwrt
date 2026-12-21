#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Synthetic unit tests for opt-in gw040ns-omci-autoseed (zero real device data).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/overlay/target/linux/airoha/en7523/base-files/usr/sbin/gw040ns-omci-autoseed"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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
  set)
    kv="${2:-}"
    k="${kv%%=*}"
    v="${kv#*=}"
    grep -v -E "^${k}=" "$MOCK_UCI_STATE" > "$MOCK_UCI_STATE.tmp" 2>/dev/null || true
    mv "$MOCK_UCI_STATE.tmp" "$MOCK_UCI_STATE"
    printf '%s=%s\n' "$k" "$v" >> "$MOCK_UCI_STATE"
    ;;
  commit) exit 0 ;;
esac
EOF
chmod +x "$MOCK_BIN/uci"
export MOCK_UCI_STATE="$UCI_STATE"

# 1. Valid synthetic Proline reservearea binary (2 MiB) seeds only serial, vendor_id, hardware_version
BIN="$TMP/reserve.bin"
dd if=/dev/zero of="$BIN" bs=1024 count=2048 2>/dev/null
printf 'GW040-NS' | dd of="$BIN" bs=1 seek=1310764 conv=notrunc 2>/dev/null   # 0x14002c
printf 'ABCD12345678' | dd of="$BIN" bs=1 seek=1311388 conv=notrunc 2>/dev/null # 0x14029c

PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
grep -qx "omci.main.serial=ABCD12345678" "$UCI_STATE"
grep -qx "omci.main.vendor_id=ABCD" "$UCI_STATE"
grep -qx "omci.main.hardware_version=GW040-NS" "$UCI_STATE"
if grep -qE "^omci\.main\.(equipment_id|software_version_0|software_version_1)=" "$UCI_STATE"; then
    echo "FAIL: should not fabricate equipment_id or software_version_0/1" >&2; exit 1
fi
echo "[PASS] 1. Valid synthetic reservearea seeds serial, vendor_id, hardware_version only"

# 2. Partial manual config: vendor_id & hardware_version already set -> only empty serial is filled
printf 'omci.main.vendor_id=CUST\nomci.main.hardware_version=CUSTOM-HW\n' > "$UCI_STATE"
PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
grep -qx "omci.main.serial=ABCD12345678" "$UCI_STATE"
grep -qx "omci.main.vendor_id=CUST" "$UCI_STATE"
grep -qx "omci.main.hardware_version=CUSTOM-HW" "$UCI_STATE"
echo "[PASS] 2. Partial manual config preserved (only empty fields populated)"

# 3. Invalid/corrupt serial in reservearea must fail-closed (leave empty)
: > "$UCI_STATE"
printf 'BAD!SERIAL!!' | dd of="$BIN" bs=1 seek=1311388 conv=notrunc 2>/dev/null
PATH="$MOCK_BIN:$PATH" sh "$SCRIPT" "$BIN"
if grep -q "^omci.main.serial=" "$UCI_STATE"; then
    echo "FAIL: invalid serial should not be seeded" >&2; exit 1
fi
echo "[PASS] 3. Invalid reservearea serial rejected fail-closed"
