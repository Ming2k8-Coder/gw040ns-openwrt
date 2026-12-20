#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
#
# Dual-slot HDR2-verified sysupgrade support for VNPT iGate GW040-NS (EN7523).
# Writes strictly to Slot B ("tclinux_slave", 30 MiB) while leaving Slot A
# ("tclinux") and all factory calibration partitions ("reservearea") read-only.

gw040ns_check_hdr2_image() {
	local img="$1"
	local max_size=31457280 # 30 MiB (0x1e00000, tclinux_slave slot size)
	local file_size magic hdr_len img_len crc_hdr fit_magic
	local body_len gz_crc gz_isize calc_crc

	if [ -z "$img" ] || [ ! -r "$img" ]; then
		echo "ERROR: sysupgrade image '${img:-}' is not readable" >&2
		return 1
	fi

	file_size=$(wc -c < "$img" 2>/dev/null || echo 0)
	if [ "$file_size" -le 264 ]; then
		echo "ERROR: image too small ($file_size B)" >&2
		return 1
	fi
	if [ "$file_size" -gt "$max_size" ]; then
		echo "ERROR: image size $file_size B exceeds 30 MiB tclinux_slave slot ($max_size B)" >&2
		return 1
	fi

	magic=$(dd if="$img" bs=4 count=1 2>/dev/null | hexdump -v -e '4/1 "%02x"')
	if [ "$magic" != "48445232" ]; then
		echo "ERROR: missing HDR2 magic at +0x00 (got 0x${magic:-empty})" >&2
		return 1
	fi

	set -- $(dd if="$img" bs=4 skip=1 count=3 2>/dev/null | hexdump -v -e '1/4 "%u "')
	hdr_len="${1:-0}"
	img_len="${2:-0}"
	crc_hdr="${3:-0}"

	if [ "$hdr_len" -ne 256 ]; then
		echo "ERROR: unexpected HDR2 hdr_len=$hdr_len (expected 256)" >&2
		return 1
	fi
	if [ "$img_len" -le 264 ] || [ "$img_len" -gt "$file_size" ] || [ "$img_len" -gt "$max_size" ]; then
		echo "ERROR: invalid HDR2 img_len=$img_len (file_size=$file_size, max=$max_size)" >&2
		return 1
	fi

	fit_magic=$(dd if="$img" bs=256 skip=1 count=1 2>/dev/null | dd bs=4 count=1 2>/dev/null | hexdump -v -e '4/1 "%02x"')
	if [ "$fit_magic" != "d00dfeed" ]; then
		echo "ERROR: missing FIT magic 0xd00dfeed at +0x100 (got 0x${fit_magic:-empty})" >&2
		return 1
	fi

	body_len=$((img_len - 256))
	set -- $(tail -c +257 "$img" 2>/dev/null | head -c "$body_len" | gzip -1 -c 2>/dev/null | tail -c 8 | hexdump -v -e '2/4 "%u "')
	gz_crc="${1:-}"
	gz_isize="${2:-}"

	if [ -z "$gz_crc" ] || [ -z "$gz_isize" ] || [ "$gz_isize" -ne "$body_len" ]; then
		echo "ERROR: failed to compute HDR2 CRC32 (hashed=${gz_isize:-0} B, expected=$body_len B)" >&2
		return 1
	fi

	calc_crc=$((4294967295 - gz_crc))
	if [ "$calc_crc" -ne "$crc_hdr" ]; then
		printf 'ERROR: HDR2 inverted CRC32 mismatch (header=0x%08x, computed=0x%08x)\n' "$crc_hdr" "$calc_crc" >&2
		return 1
	fi

	return 0
}

platform_check_image() {
	case "$(board_name)" in
	vnpt,gw040-ns)
		gw040ns_check_hdr2_image "$1"
		return $?
		;;
	esac

	return 1
}

platform_do_upgrade() {
	case "$(board_name)" in
	vnpt,gw040-ns)
		PART_NAME="tclinux_slave"
		default_do_upgrade "$1"
		;;
	*)
		return 1
		;;
	esac
}
