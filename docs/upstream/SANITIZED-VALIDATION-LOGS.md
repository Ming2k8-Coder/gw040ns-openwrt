# Sanitized Physical Hardware Validation Logs — VNPT iGate GW040-NS

All personal identifiers (GPON Serial Number, MAC addresses, public IPv4/IPv6 addresses, and PPPoE credentials) have been redacted (`<REDACTED>`). Every measurement below comes directly from physical GW040-NS hardware runs or offline regression test runs — no values are fabricated or extrapolated.

---

## 1. `v1.2.0-gw040ns` Official Release Hardware Sign-Off (commit `a97b29a`)

Run on physical GW040-NS (Airoha EN7523, MT7916, EN7571, Linux `6.18.54`) using `/usr/sbin/gw040ns-validate` (firmware SHA-256 `fe10e4dc611a739e649856250340f99f4f61a268afac1674c9e7939b498f97d2`):

```text
Result: PASS=9, WARN=0, FAIL=0

Verified checks:
  [1/9 PASS] GPON O5 operational (state=5)
  [2/9 PASS] OMCI agent operational (olt-profile=generic, agent-operational=1)
  [3/9 PASS] Optical transceiver healthy (EN7571 calibrated=1, bosa-alarms=0, tx_fault=0)
  [4/9 PASS] Exact 1:1 QDMA TX enqueue/completion accounting (xpon_tx_qdma_enq + xpon_tx_oam_enq == xpon_tx_qdma_done)
  [5/9 PASS] Zero QDMA drops, zero DMA errors, zero ring busy events
  [6/9 PASS] All 8/8 WAN TX subqueues configured with BQL limit_min=32768
  [7/9 PASS] Dynamic SMP IRQ affinity active (airoha_eth.0 & airoha_eth.4 pinned to CPU1)
  [8/9 PASS] Healthy available RAM (512 MiB DDR3, >200 MiB free)
  [9/9 PASS] Dual-slot MTD partition layout intact (7 stock partitions read-only, bootflag=128 KiB @ 0x06fc0000)
```

> **Scope note**: This sign-off confirms functional bring-up, dataplane integrity, safety invariants, and runtime configuration on `v1.2.0`. Multi-hour sustained-load soak tests have not been separately executed on `v1.2.0`.

---

## 2. `v1.1.3-exp1-gw040ns` Upload Throughput & 1:1 Accounting Baseline (commit `2ffb7fa`)

Measured on physical GW040-NS on a 300 Mbps subscribed VNPT FTTH line (validating `950-35` BQL 32 KiB + `950-36` per-subqueue completion batching):

```text
Wi-Fi Internet Upload (before 950-35/36, DQL limit=3036 B):  130 - 147 Mbps
Wi-Fi Internet Upload (with 950-35/36, BQL min=32768 B):     >300 Mbps (line-rate)
Wi-Fi Local iPerf3 (MT7916 5 GHz HE80):                      387 Mbps DL / 430 Mbps UL

ethtool -S eth1 snapshot after upload load:
  GPON data enqueue (xpon_tx_qdma_enq):   281,323
  OMCI OAM enqueue (xpon_tx_oam_enq):         399
  QDMA completions (xpon_tx_qdma_done):   281,722   (exact 281,323 + 399 = 281,722)
  QDMA drops (xpon_tx_qdma_drop):               0
  DMA errors (xpon_tx_dma_err):                 0
  Ring busy (xpon_tx_busy):                     0
  Driver queue stops:                           0
  TX watchdog errors:                           0
  Average completion batch (interval):       5.64 pkts
  Maximum completion batch:                    64 pkts
  TX ring high watermark:                     407
```

---

## 3. Sanitized GPON O5, OMCI & PPPoE Bring-Up Evidence (VNPT Nokia ISAM OLT)

### 3.1. EN7571 Calibration & Boot-Safe Bring-Up
```text
en7571 0-0070: loaded 512-byte little-endian BOB from NVMEM: magic 0x07050701, chip-id 0x01, profile 0x07
en7571 0-0070: EN7571 TxSD calibrated: offset=219 tiaflt=229 tiasd=205 pav_d=143 threshold=0x041
en7571 0-0070: EN7571 initialised (TX dark until enabled): GPON, rev 2, KT1, DDMI1
```

### 3.2. `omcictl status` (Sanitized, `generic` Profile)
```text
state: 5
onu-id: 93
gem-port: 2
channel-up: true
agent-operational: 1
olt-profile-configured-name: generic
olt-profile-effective-name: generic
olt-profile-forced-name: unspecified
mib-sync: 56
mib-objects: 363
rx-packets: 399
tx-packets: 399
unsupported: 0
fake-responses: 0
bosa-alarms: 0
serial: <REDACTED>
vendor-id: VNPT
hardware-version: GW040-NS
software-version-0: G040E5VN0T0203
software-version-1: G040E5VN0T0203
equipment-id: GW040-NS
```

### 3.3. OMCI Class 171 Service Provisioning & PPPoE Connectivity (`eth1.226`)
```text
airoha-xpon 1fb60000.xmac: GPON netdev link ready: O5=1 OMCI=1 service=1 started=1
airoha-xpon 1fb60000.xmac: OMCI service installed: cookie=0x578e70d7 GEM=257 T-CONT=0x8000 ch=1 q=0 VLAN=226 PCP=0 def=0
OMCI Class 171 entity=0x0e01 rule: f_out(p=15 vid=4096) f_in(p=8 vid=11 eth=0) rm=1 t_out(p=15 vid=0) t_in(p=8 ...)

pppoe-wan: <POINTOPOINT,MULTICAST,NOARP,UP,LOWER_UP> mtu 1492
    inet <REDACTED_IPV4> peer <REDACTED_PEER>/32 scope global pppoe-wan
    inet6 <REDACTED_IPV6>/64 scope global dynamic

ping -c 4 1.1.1.1
4 packets transmitted, 4 packets received, 0% packet loss
round-trip min/avg/max = 26.991/36.160/50.343 ms
```

---

## 4. Offline Regression & Build Verification Logs (`feat/upstream-preparation`)

Executed locally on `feat/upstream-preparation`:

```text
[PASS] 950-35/950-36 BQL batching, OMCI skip_bql parity (1136+64=1200), STACK_XOFF preserved
[PASS] 950-37 RCU O(1) classifier: 100% equivalence over 32,776 (VID, PCP) pairs
[PASS] 950-39 QDMA RX exact-length DMA sync bounds verified
[PASS] Compiled mkvnpt-hdr2.c with -Wall -Wextra -Werror
[PASS] mkvnpt-hdr2 wrap/verify/finalize & corrupted-CRC reject verified
[PASS] Verified real v1.2.0 release artifact (HDR2 CRC=0x29a15172, FIT SHA-1 OK, RAM margin +9.42 MiB, 7 stock partitions RO, SquashFS 0x3a0000)
[PASS] DTS compiled & safety-verified: en7523-vnpt-gw040ns.dts (production) & en7523-vnpt-gw040ns-ramboot.dts (ramboot)
[PASS] All 70 kernel patches mapped cleanly across upstream/series/*/SERIES.txt (0 orphans, 0 duplicates)
[PASS] Zero-fuzz (--fuzz=0) reverse + forward round-trip verified byte-identical for 950-35..950-39
[PASS] GPON optical, boot-safe START=99, non-destructive overlay guard & flowtable deadlock regression checks (6/6)
[PASS] Shell syntax (13 scripts), gw040ns-bootflag mock sandbox & platform.sh HDR2 CRC32 verifier
[PASS] Secret & personal-data scan clean (0 leaks; 0 fabricated DCO/Tested-by tags)
[PASS] DT binding YAML schemas valid (4/4: vnpt-gw040-ns, en7523-eth, en7523-switch, en7523-thermal)
```

---

## 5. Phase 2 Clean Upstream Base-Board Build Evidence (`openwrt@2d24f29baa2b`, Linux `6.18.68`)

> **Status**: **Build-verified & offline-verified ONLY (not yet booted on physical GW040-NS hardware)**. Does not replace physically validated `v1.2.0-gw040ns` stable.

```text
Upstream OpenWrt base:  2d24f29baa2b547fe03f7d55e6374b34758cefb6 (Linux 6.18.68, airoha_gdm_dev)
Git commit series:      upstream/openwrt-2d24f29-commits/0001..0015 (all 15 pass git apply --check)
firmware-utils CMake:   mkvnpt-hdr2 built cleanly in openwrt/firmware-utils via CMake (-O2 -Wall -Wextra -Werror)
Candidate artifact:     openwrt-airoha-en7523-vnpt_gw040-ns-squashfs-sysupgrade.bin (8,388,885 B)
Candidate SHA-256:      230d24f9d932e5b3f1d6b01c16538b3af20e3bc41f580bc8388636a28df89e46
HDR2 / FIT verify:      OK: HDR2 valid (hdr_len=256 img_len=8388612 crc=0x671f20e7)
                        FIT SHA-1 OK (fdt@1, kernel@1, filesystem@1)
                        RAM bounds: 0x80208000..0x80e94720 (12.55 MiB, margin +9.42 MiB < 0x81800000)
                        SquashFS: 128 KiB aligned at 0x3a0000
                        Embedded DTB: 7/7 vendor partitions read-only, bootflag=128 KiB @ 0x6fc0000,
                                      MT7916 nvmem-cells @ 0x4c000, BoB @ 0x140477, airoha,en7523-thermal
```
