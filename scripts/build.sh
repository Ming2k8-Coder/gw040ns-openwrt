#!/usr/bin/env bash
# Clean 2-pass build for VNPT iGate GW040-NS:
#   Pass 1: Full squashfs-sysupgrade.bin (HDR2 + stock-compatible FIT + SquashFS + fwtool)
#           kernel@1 decomp ~12.55 MiB (< 21.97 MiB limit at loadaddr=0x81800000)
#   Pass 2: Safe Minimal XZ RAM-boot initramfs-kernel.bin
#           decompressed Image < 21.97 MiB (0 RAM overlap at 0x81800000) + ALL 9 MTD parts read-only
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OWRT_DIR="${1:-$REPO_DIR/openwrt}"
OUT_DIR="${2:-$REPO_DIR/releases/gw040-ns}"
IMG_DIR="$OWRT_DIR/bin/targets/airoha/en7523"

mkdir -p "$OUT_DIR"
cd "$OWRT_DIR"

echo "=== Pass 1: Building full sysupgrade image (no embedded initramfs) ==="
cp "$REPO_DIR/configs/gw040ns-full.config" .config
make defconfig >/dev/null
make -j"$(nproc)"

cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin" "$OUT_DIR/"
cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns.manifest" "$OUT_DIR/"

echo "=== Pass 2: Building safe minimal XZ RAM-boot initramfs (all MTD read-only) ==="
cp "$REPO_DIR/configs/gw040ns-ramboot.config" .config
make defconfig >/dev/null
make -j"$(nproc)"
cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin" "$OUT_DIR/"

# Restore full .config cleanly
cp "$REPO_DIR/configs/gw040ns-full.config" .config
make defconfig >/dev/null

(
	cd "$OUT_DIR"
	sha256sum \
		openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin \
		openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin \
		openwrt-airoha-en7523-vnpt_gw040-ns.manifest > SHA256SUMS
)

echo "=== Verifying BOTH images (HDR2, FIT, RAM bounds < 0x81800000, DTB read-only) ==="
python3 "$REPO_DIR/scripts/verify-hdr2-fit.py" \
	"$OUT_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin"
python3 "$REPO_DIR/scripts/verify-hdr2-fit.py" --initramfs \
	"$OUT_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin"

echo "=== Build complete ==="
ls -lh "$OUT_DIR"
cat "$OUT_DIR/SHA256SUMS"
