# Ready-to-Review Upstream Pull Request Packages

All Pull Request packages below are prepared with authentic DCO sign-off:
`Signed-off-by: Gia Nguyen <truongphamgianguyen@chilanggialai.edu.vn>`

> [!IMPORTANT]
> **Manual Review Required — None of these PRs have been submitted externally.**
> - Do **not** add `Tested-by:` tags for hardware tests that have not been executed on the `openwrt@2d24f29baa2b` (Linux `6.18.68`) base-board build.
> - Inherited community patches retain their original authors; request upstream author confirmation (`Acked-by:` / `Signed-off-by:`) where applicable during review.

---

## Submission Sequence (Small, Independently Reviewable PRs)

| # | Target Repository | PR Package | Title | Depends On | Hardware Test Status on `2d24f29baa2b` |
|---|---|---|---|---|---|
| 0 | `openwrt/firmware-utils` | [00-firmware-utils-mkvnpt-hdr2](00-firmware-utils-mkvnpt-hdr2/PR-DRAFT.md) | `add mkvnpt-hdr2 image header generator and verifier` | None | Host CMake + CRC32 verified against real images |
| 1 | `openwrt/openwrt` | [01-en7523-text-offset-loadaddr](01-en7523-text-offset-loadaddr/PR-DRAFT.md) | `airoha: en7523: set ARM TEXT_OFFSET and FIT loadaddr to 0x80208000` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| 2 | `openwrt/openwrt` | [02-en7523-pcie-bar0-quirk](02-en7523-pcie-bar0-quirk/PR-DRAFT.md) | `airoha: en7523: add PCIe root-complex bogus BAR0 quirk` | None | Concept validated on `6.18.54`; **untested on `6.18.68`** |
| 3 | `openwrt/openwrt` | [03-en7523-ethernet-dsa-i2c-pinctrl](03-en7523-ethernet-dsa-i2c-pinctrl/PR-DRAFT.md) | `airoha: en7523: add Ethernet, MT7530 DSA, I2C, pinctrl and SoC DTSI nodes` | None | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| 4 | `openwrt/openwrt` | [04-en7523-thermal-sensor](04-en7523-thermal-sensor/PR-DRAFT.md) | `airoha: en7523: add read-only thermal sensor driver and DTSI node` | PR #3 (`scu_reg`) | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| 5 | `openwrt/openwrt` | [05-en7523-qdma-rx-sync-bql-trtcm](05-en7523-qdma-rx-sync-bql-trtcm/PR-DRAFT.md) | `airoha: en7523: add reusable QDMA RX sync, BQL batching and trTCM fixes` | PR #3 | Build-verified on `6.18.68`; **untested on `6.18.68`** |
| 6 | `openwrt/openwrt` | [06-gw040ns-dual-slot-sysupgrade](06-gw040ns-dual-slot-sysupgrade/PR-DRAFT.md) | `airoha: en7523: add HDR2-verified dual-slot sysupgrade and DSA 02_network` | PR #1, #3 | Shell/CRC sandbox verified; **untested on `6.18.68`** |
| 7 | `openwrt/openwrt` | [07-vnpt-gw040ns-board-support](07-vnpt-gw040ns-board-support/PR-DRAFT.md) | `airoha: en7523: add VNPT iGate GW040-NS board support` | PR #0, #1–#4, #6 | Build-verified on `6.18.68`; **not yet flashed/booted** |

---

## Manual Fork & Submission Steps (When Owner Approves)

Neither `gianguyen14/firmware-utils` nor `gianguyen14/openwrt` currently exists on GitHub. When you are ready to submit:

```bash
# 1. Start with openwrt/firmware-utils (zero dependencies)
gh repo fork openwrt/firmware-utils --clone=false
git -C /path/to/firmware-utils remote add fork https://github.com/gianguyen14/firmware-utils.git
git -C /path/to/firmware-utils push -u fork add-mkvnpt-hdr2
# Open PR on GitHub using upstream/prs/00-firmware-utils-mkvnpt-hdr2/PR-DRAFT.md

# 2. Fork openwrt/openwrt and create one branch per PR package (#1..#7)
gh repo fork openwrt/openwrt --clone=false
# Apply the corresponding patch file with `git am` onto upstream `main` (2d24f29baa2b or later)
# and open PRs using each folder's PR-DRAFT.md.
```

> Experimental out-of-tree GPON/OMCI/EN7571 drivers (`Series 08`) and EN7523 NPU/HW NAT research (`v1.3.0`) are intentionally excluded from these PRs.
