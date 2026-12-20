# PR #6 (`openwrt/openwrt`) — `airoha: en7523: add HDR2-verified dual-slot sysupgrade and DSA 02_network`

- **Target repo**: `openwrt/openwrt` (`main`, verified on `2d24f29baa2b`)
- **Patch file**: [`0006-airoha-en7523-add-HDR2-verified-dual-slot-sysupgrade.patch`](0006-airoha-en7523-add-HDR2-verified-dual-slot-sysupgrade.patch)
- **Depends on**: PR #1, PR #3
- **Origin / Attribution**: `platform.sh` structure & `02_network` DSA rationale from `Long Ngo Tien <realldz@users.noreply.github.com>` (`realldz/econet-42x6-openwrt`); HDR2 verification logic by `Gia Nguyen`
- **DCO**: `Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

## PR Description (Ready to Paste)
```markdown
Add board-scoped `platform.sh` and `02_network` for `vnpt,gw040-ns`:

- `platform_check_image()` validates `HDR2` magic (`+0x00`), `hdr_len == 256`,
  `img_len <= 30 MiB`, FIT magic `0xd00dfeed` (`+0x100`), and bitwise-inverted
  IEEE CRC32 using only BusyBox utilities before upgrading Slot B (`tclinux_slave`).
- Slot A (`tclinux`) and all factory calibration partitions remain untouched.
- `02_network` configures `br-lan` over MT7530 DSA user ports `lan1..lan4`
  (excluding conduit `eth0`) and applies the factory `ethaddr=` MAC from cmdline.

### Testing Performed
- `sh -n` syntax validation passed.
- Offline mock tests verified acceptance of valid HDR2+FIT images and rejection of corrupted CRC32 or missing FIT magic.
- `git apply --check` clean on `openwrt@2d24f29baa2b`.

### Not Tested
- Live `sysupgrade` execution of the `openwrt@2d24f29baa2b` (Linux `6.18.68`) image on physical GW040-NS hardware has **not** yet been performed.

Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>
```
