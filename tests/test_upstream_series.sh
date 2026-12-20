#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Verify that the exported upstream Git commit series (0001..0008) applies
# cleanly to pinned OpenWrt commit 2d24f29baa2b547fe03f7d55e6374b34758cefb6.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
COMMITS_DIR="$REPO_DIR/upstream/openwrt-2d24f29-commits"
PINNED_REV="2d24f29baa2b547fe03f7d55e6374b34758cefb6"

PATCHES=("$COMMITS_DIR"/*.patch)
[ "${#PATCHES[@]}" -ge 7 ] || { echo "[FAIL] Expected >= 7 commit patches in $COMMITS_DIR" >&2; exit 1; }

TMP_OWRT="$(mktemp -d /tmp/gw040ns-upstream-apply.XXXXXX)"
trap 'rm -rf "$TMP_OWRT"' EXIT

git init -q "$TMP_OWRT"
git -C "$TMP_OWRT" remote add origin https://github.com/openwrt/openwrt.git
git -C "$TMP_OWRT" fetch -q --depth=1 origin "$PINNED_REV"
git -C "$TMP_OWRT" checkout -q --detach FETCH_HEAD

for p in "${PATCHES[@]}"; do
	git -C "$TMP_OWRT" apply --check "$p"
	git -C "$TMP_OWRT" apply "$p"
	echo "[PASS git-apply] $(basename "$p")"
done

echo "[PASS] All ${#PATCHES[@]} upstream commits apply cleanly on openwrt@${PINNED_REV:0:12}"
