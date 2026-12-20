# Series 04 — VNPT/EcoNet HDR2/FIT Firmware Image Support & EN7523 `TEXT_OFFSET`

## Proposed Upstream Commit Titles
1. `firmware-utils: add mkvnpt-hdr2 image header generator and verifier`
2. `airoha: en7523: set ARM TEXT_OFFSET and FIT loadaddr to 0x80208000`
3. `airoha: image: add vnpt-hdr2 and stock-compatible FIT build recipes`

## Technical Motivation
1. **ARM32 `TEXT_OFFSET` = `0x00208000` (`100-ARM-airoha-set-TEXT_OFFSET-2MiB.patch`)**:
   - On EN7523, ATF/TCBoot reserves the first 2 MiB of DRAM (`0x80000000..0x80200000`), and stock U-Boot decompresses `kernel@1` to `0x80208000`.
   - With default ARM32 `TEXT_OFFSET=0x00008000`, `head.S` computes `PHYS_OFFSET = 0x80200000`, which fails the 2 MiB alignment check in `arch/arm/kernel/phys2virt.S` and deadloops silently before `earlycon`.
   - Setting `TEXT_OFFSET=0x00208000` yields `PHYS_OFFSET = 0x80000000` (2 MiB aligned) and `_text = 0x80208000`.
   - Original attribution: `realldz/econet-42x6-openwrt`.
2. **Stock U-Boot (`G040E500000003`) `HDR2` + FIT Requirements**:
   - 256-byte `HDR2` header at partition offset `+0x00` with inverted IEEE CRC32 over `[0x100..img_len)`.
   - FIT image starting at `+0x100` (`openwrt,fit-offset = <0x100>` for `mtdsplit_fit`) with subimage names `fdt@1`, `kernel@1` (`load/entry = 0x80208000`), `filesystem@1` (4-byte marker, tail `<= 2048 B`), and `conf@1`.
   - Decompressed kernel must end strictly below U-Boot's `loadaddr = 0x81800000` (`< 21.97 MiB`).
3. **Standalone C Tool (`mkvnpt-hdr2.c`)**:
   - Replaces the inline `python3 -c` one-liners currently used in `overlay/target/linux/airoha/image/en7523.mk` with a zero-dependency ANSI C utility (`mkvnpt-hdr2.c`) ready for `tools/firmware-utils`, compatible with OpenWrt ImageBuilder.

## Proposed Upstream `image/en7523.mk` Recipe (Using `mkvnpt-hdr2`)
```makefile
define Build/vnpt-hdr2-prefix
	dd if=/dev/zero bs=256 count=1 2>/dev/null | \
		(printf 'HDR2'; dd bs=1 skip=4 2>/dev/null) > $@.hdr2
	cat $@.hdr2 $@ > $@.new
	mv $@.new $@
	rm -f $@.hdr2
endef

define Build/vnpt-hdr2-finalize
	$(STAGING_DIR_HOST)/bin/mkvnpt-hdr2 finalize $@
endef
```

## Included Files
- `mkvnpt-hdr2.c` — Zero-dependency C generator & verifier (compiled & tested with `-Wall -Wextra -Werror` in `tests/test_hdr2_fit.py`).
- `SERIES.txt` — References `100-ARM-airoha-set-TEXT_OFFSET-2MiB.patch`.

## DCO Template (Replace Before Submission)
```text
Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
