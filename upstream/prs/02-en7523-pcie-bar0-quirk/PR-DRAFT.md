# PR #2 (`openwrt/openwrt`) — `airoha: en7523: add PCIe root-complex bogus BAR0 quirk`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Patch file**: [`0002-airoha-en7523-add-PCIe-root-complex-bogus-BAR0-quirk.patch`](0002-airoha-en7523-add-PCIe-root-complex-bogus-BAR0-quirk.patch)
- **Depends on**: None
- **Origin / Attribution**: `Long Ngo Tien <realldz@users.noreply.github.com>` (`realldz/econet-42x6-openwrt`)
- **DCO**: `Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
EN7523 PCIe root ports advertise a bogus 4 GiB 64-bit prefetchable BAR 0,
causing `pci_enable_resources()` to fail with `-EINVAL` and leaving
Memory Space Enable and Bus Master Enable clear. PCIe endpoints behind
the RC (such as MT7916) then never forward DMA requests upstream.

Drop the bogus BARs and explicitly enable memory decoding and bus
mastering on EN7523 root ports.

### Attribution
Origin: Long Ngo Tien <realldz@users.noreply.github.com> (`realldz/econet-42x6-openwrt`).

### Testing Performed
- `git apply --check` clean on `openwrt@2d24f29baa2b` (Linux `6.18.68`).
- Cleanly compiled in `drivers/pci/quirks.c` on `openwrt@2d24f29baa2b`.
- Equivalent quirk previously validated on GW040-NS hardware (MT7916 DBDC) under `openwrt@9b95be9` (Linux `6.18.54`).

### Not Tested
- Physical hardware boot/Wi-Fi validation on `openwrt@2d24f29baa2b` (Linux `6.18.68`) has not yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
