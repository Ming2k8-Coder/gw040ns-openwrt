#!/usr/bin/env bash
# Clean 2-pass build for VNPT iGate GW040-NS:
#   Pass 1: clean squashfs-sysupgrade.bin (HDR2 + stock-compatible FIT + SquashFS + fwtool)
#   Pass 2: initramfs-kernel.bin (RAM-bootable FIT)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OWRT_DIR="${1:-$REPO_DIR/openwrt}"
OUT_DIR="${2:-$REPO_DIR/releases/gw040-ns}"
IMG_DIR="$OWRT_DIR/bin/targets/airoha/en7523"

mkdir -p "$OUT_DIR"
cd "$OWRT_DIR"

echo "=== Pass 1: Building clean sysupgrade image (no embedded initramfs) ==="
sed -i 's/^CONFIG_TARGET_ROOTFS_INITRAMFS=y/# CONFIG_TARGET_ROOTFS_INITRAMFS is not set/' .config
make defconfig >/dev/null
make -j"$(nproc)"

cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin" "$OUT_DIR/"
cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns.manifest" "$OUT_DIR/"

echo "=== Pass 2: Building initramfs RAM-boot image ==="
sed -i 's/^# CONFIG_TARGET_ROOTFS_INITRAMFS is not set/CONFIG_TARGET_ROOTFS_INITRAMFS=y/' .config
make defconfig >/dev/null
make target/linux/install -j"$(nproc)"
cp -f "$IMG_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin" "$OUT_DIR/"

# Restore clean .config
sed -i 's/^CONFIG_TARGET_ROOTFS_INITRAMFS=y/# CONFIG_TARGET_ROOTFS_INITRAMFS is not set/' .config
make defconfig >/dev/null

(
	cd "$OUT_DIR"
	sha256sum \
		openwrt-airoha-en7523-vnpt_gw040-ns-initramfs-kernel.bin \
		openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin > SHA256SUMS
)

echo "=== Verifying HDR2 + stock U-Boot FIT + mtdsplit_fit ==="
python3 "$REPO_DIR/scripts/verify-hdr2-fit.py" \
	"$OUT_DIR/openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin"

echo "=== Build complete ==="
ls -lh "$OUT_DIR"
cat "$OUT_DIR/SHA256SUMS"
