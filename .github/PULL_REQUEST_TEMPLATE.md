## Summary
Describe the changes in this Pull Request.

## Checklist
- [ ] `ci-verify.yml` checks pass (`test_secret_scan.sh`, `test_dt_bindings.py`, `test_gpon_safety.sh`, `test_shell_scripts.sh`, `test_patch_series.sh`)
- [ ] Preserves Dual-Slot A/B read-only MTD protection (`bootloader`, `romfile`, `tclinux`, `reservearea`)
- [ ] Tested on GW040-NS hardware (`gw040ns-validate`) or marked as docs/CI-only
