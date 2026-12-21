---
name: Bug Report
about: Report a firmware, GPON/OMCI, Wi-Fi, or boot issue on VNPT iGate GW040-NS
title: "[Bug]: "
labels: bug
---

## Environment
- **Release / Commit:** (e.g. `v1.2.0-gw040ns`)
- **Hardware Revision:** (e.g. `GW040-NS V1`)
- **OLT / ISP (if GPON-related):** (e.g. `VNPT / Nokia ISAM / Huawei`)

## Description
A clear and concise description of the issue.

## Diagnostics
Please attach the output of:
```sh
gw040ns-validate
omcictl status
dmesg | tail -n 50
```
