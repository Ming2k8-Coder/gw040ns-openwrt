# PR #1 (`openwrt/openwrt`) — `airoha: en7523: set ARM TEXT_OFFSET and FIT loadaddr to 0x80208000`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Patch file**: [`0001-airoha-en7523-set-ARM-TEXT_OFFSET-and-FIT-loadaddr-t.patch`](0001-airoha-en7523-set-ARM-TEXT_OFFSET-and-FIT-loadaddr-t.patch)
- **Depends on**: None
- **Origin / Attribution**: `Long Ngo Tien <realldz@users.noreply.github.com>` (`realldz/econet-42x6-openwrt`)
- **DCO**: `Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
ATF/TCBoot on Airoha EN7523 reserves the first 2 MiB of DRAM
(`0x80000000..0x80200000`), and stock U-Boot decompresses `kernel@1` to
`0x80208000`. With default ARM32 `TEXT_OFFSET=0x00008000`, `head.S`
computes `PHYS_OFFSET=0x80200000` (not 2 MiB aligned), causing an
immediate silent deadloop in `arch/arm/kernel/phys2virt.S`.

Set `TEXT_OFFSET=0x00208000` and `loadaddr-$(CONFIG_TARGET_airoha_en7523) := 0x80208000`
so `PHYS_OFFSET=0x80000000` (2 MiB aligned) and `_text=0x80208000`.

### Attribution
Origin: Long Ngo Tien <realldz@users.noreply.github.com> (`realldz/econet-42x6-openwrt`).

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Cleanly compiled as part of the EN7523 base-board build on `openwrt@2d24f29baa2b`; embedded FIT kernel `load`/`entry` confirmed `0x80208000`.
- Equivalent change previously booted on GW040-NS hardware under `openwrt@9b95be9` (Linux `6.18.54`).

### Not Tested
- Physical hardware boot test of the `openwrt@2d24f29baa2b` (Linux `6.18.68`) image has not yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
