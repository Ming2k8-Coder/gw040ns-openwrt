# EN7523 hardware acceleration (v1.3.0-gw040ns)

Status: **experimental, disabled by default, not validated on physical hardware.**
v1.3.0 adds host-programmed PPE flow offload for LAN↔GPON traffic (patch
`950-40`). With the switch off (the default), v1.3.0 forwards traffic exactly
like v1.2.0.

Every statement below is labelled with how it was established:

| Label | Meaning |
|---|---|
| **[HW]** | Observed on a running GW040-NS |
| **[STOCK-RE]** | Read from the disassembly or DTS of the GW040-NS stock firmware (MTD dump) |
| **[SRC]** | Read from the Linux 6.18.54 source used for this build |
| **[INFERRED]** | Deduced from the above, not observed directly |

Nothing about the new datapath is **[HW]** yet.

---

## 1. Evidence base

All stock evidence comes from the device's own rootfs (`mtd3`, squashfs at offset 0),
read from a private backup that is not published. The same files appear byte-identical in two other
EN7523 stock images (`42x6`, `G040E5`).

| Item | Value |
|---|---|
| `userfs/npu_rv32.bin` | 60 552 B, sha256 `672713bed56b29fe73f4c0bf357502ccff206b7a0cf78c802c0761f8174b11e0` |
| `userfs/npu_data.bin` | 712 B, sha256 `546d7e0bcf97b7d7e80808c236f8afacecf03db6b43003c74bc197a5d973219a` |
| `lib/modules/npu.ko` | `license=GPL`, "EcoNet NPU Host Driver" |
| `lib/modules/hw_nat.ko` | `license=Proprietary` (used only for analysis, never shipped) |
| `lib/modules/fe_core.ko` | `license=Proprietary` |
| `lib/modules/mt_whnat.ko` | `license=GPL`, "Register for MTK WIFI-to-Eth Offload Engine" |
| `lib/modules/gpon_flow.ko`, `xponmap.ko` | `license=GPL` |

The disassembly was done with the OpenWrt `arm-openwrt-linux-objdump -dr`
(relocations resolved). No stock binary or firmware blob is redistributed.

---

## 2. NPU

| Finding | Label |
|---|---|
| The stock DTS has `npu@1e800000`, `compatible = "econet,ecnt-npu"`, `reg = <0x1e800000 0x60000 0x1e900000 0x313000>`, 7 interrupts (SPI 0x76–0x7b, 0x7d), and `memory-region` = `npu_binary@84000000` (1 MiB, no-map). | [STOCK-RE] |
| The second window `0x1e900000/0x313000` matches the upstream EN7581 `npu@1e900000` size exactly. | [STOCK-RE]+[SRC] |
| `npu.ko init_module` copies `npu_rv32.bin` (limit `0x200000`) into the reserved region and `npu_data.bin` (limit `0x10000`) into the NPU-local SRAM window, then boots cores 0–3. These limits equal `NPU_EN7581_FIRMWARE_RV32_MAX_SIZE` / `..._DATA_MAX_SIZE` in `airoha_npu.c`. | [STOCK-RE]+[SRC] |
| The core is RV32 ("Cyc_Cnt", "MCAUSE", "MEPC" CSR dump strings). Version string `V1.001`, build date `Nov 10 2022`. | [STOCK-RE] |
| **The firmware implements only Wi-Fi offload.** Its strings cover MT7916/MT7915 RX descriptors, BA reordering (`npu_ba_reorder`, `ba_indicate_reordering_mpdus_le_seq`), `wifi_mail_*` mailbox handling, PCIe base and `hw_rx_desc` setup, and "Support NPU Wifi offload". It contains no PPE, HWNAT, FOE-init or flow function. | [STOCK-RE] |
| The upstream `airoha_npu` PPE protocol (`NPU_FUNC_PPE`, `PPE_FUNC_SET_WAIT_HWNAT_INIT`) therefore has no counterpart in the EN7523 firmware. | [INFERRED] |

**Consequence:** hardware NAT on EN7523 does not need the NPU. The stock
`hw_nat.ko` programs the FOE table from the host. v1.3.0 does the same and does
**not** boot the NPU. That also keeps the proprietary NPU firmware out of the
image.

---

## 3. PPE / FOE flow entry

### 3.1 Register use (host-side, from `airoha_ppe_hw_init()`, EN7523 branch) [SRC]

| Register | Value programmed |
|---|---|
| `REG_PPE_TB_BASE(i)` | `foe_dma + sram_table_size` (DRAM part of the table) |
| `REG_PPE_TB_CFG(i)` (FE+0x0e1c) | SRAM+DRAM tables on, hash modes, **entry size 64 B (BIT(3)=0, fixed by 950-40)**, age enables, keepalive 3, search-miss 3 |
| `REG_PPE_PPE_FLOW_CFG(i)` | IPv4 NAPT/NAT, IPv6 3T/5T route, L2 bridge on, 6RD off |
| `REG_PPE_BND_AGE0/1`, `REG_PPE_UNBIND_AGE`, `REG_PPE_BIND_RATE` | 60 s / TCP-FIN 1 s / bind after 0x1e packets |
| `REG_PPE_HASH_SEED` | `PPE_HASH_SEED` |
| `REG_PPE_GLO_CFG(i)` | `PPE_GLO_CFG_EN` |
| `REG_PPE_DFT_CPORT(ppe, fport)` | CDM1 for QDMA0 ports, CDM2 for QDMA1 (xPON) |
| `REG_PPE_RAM_CTRL` / `REG_PPE_RAM_ENTRY` | direct host write of SRAM entries (no NPU) |

These registers were already used by the community EN7523 port. Before v1.3.0
they were never reached on GW040-NS: `airoha_ppe_offload_setup()` required an
NPU device, and no NPU node existed.

### 3.1a Entry size: a latent bug fixed in 950-40 [STOCK-RE]+[SRC]

In `hw_nat.ko init_module`, the code at `0x3cb0` sets `TB_CFG(0xbfb50e1c) |= BIT(3)`
when `foeSize == 80`, and the code at `0x4124` clears BIT(3) when `foeSize == 64`.
So BIT(3)=1 means 80-byte entries.

The 6.18 tree defines `PPE_ENTRY_SIZE 64`, with an IPv6 layout that has data@40,
ib2@44 and l2@48. The community EN7523 `hw_init` nevertheless set BIT(3)=1. The
host would then write 64-byte entries while the PPE walked them with an 80-byte
stride. This was never seen in practice because the PPE was never initialised
on GW040-NS.

The stock `PpeSetPortInfo` IPv6 offsets (+41, +45, +50) are the 64-byte
layout. 950-40 therefore programs BIT(3) from `PPE_ENTRY_SIZE`, which gives 0.
It also pins these offsets with `static_assert()`:

- `sizeof == 64`
- `ipv4.ib2 @16`, `ipv4.data @40`, `ipv4.l2.etype @46`
- `ipv6.data @40`, `ipv6.ib2 @44`, `ipv6.l2.etype @50`

The build fails if any of them drifts.

### 3.2 FOE entry layout used for GPON egress

IB2 bit layout in stock `PpeSetInfoBlk2` (`0x1c4f4`): PSE port `[8:5]`, QoS
bit 9, `[23:13]` port-AG. This matches `AIROHA_FOE_IB2_*` in the source.
[STOCK-RE]+[SRC]

Stock `hw_nat.ko PpeSetPortInfo` (`0x1d7a0`) dispatches on the TX magic. The
GPON WAN magic `0x727a` is set by `xpon.ko gwan_prepare_tx_message`, and
`0x7275` by `eth.ko` for LAN. For an IPv4 entry (`r4` = FOE entry, `r6` = QDMA
TX message of the learning packet), the stock code at `0x1dd64…0x1dda0` does
the following [STOCK-RE]:

| Entry byte offset | Field (6.18 struct) | Source |
|---|---|---|
| +41 bits 7:3 | `ipv4.data` `AIROHA_FOE_CHANNEL` | TX-msg channel |
| +41 bits 2:0 | `ipv4.data` `AIROHA_FOE_QID` | TX-msg queue |
| +42 | `ipv4.data` `AIROHA_FOE_SHAPER_ID` | TX-msg byte 0 |
| +17 bit 1 (IB2 bit 9) | `ipv4.ib2` `AIROHA_FOE_IB2_PSE_QOS` | set to 1 |
| +46 (u16) | `ipv4.l2.etype` = **SP_TAG** | TX-msg SP_TAG (GEM port) |

The IPv6 branch (`0x1da78…`) writes the same fields at +45 (IB2) and +50
(`ipv6.l2.etype`). The offsets match the 6.18 structures exactly:
`ipv4.ib2`@16, `ipv4.data`@40, `ipv4.l2.etype`@46, `ipv6.l2.etype`@50. [SRC]

`PpeGemportCheck` (`0x1b7f4`) and `PpeTxHandler` (`0x217d0`) keep the learning
packet's GEM (`skb+0xc6`) in a host-side extension table (`foe_ext[idx]+0x48`).
They delete the hardware entry when a later packet arrives with a different
GEM ("Gemport changed, delete the original entry"). [STOCK-RE]

### 3.3 GPON metadata relationship [SRC]+[STOCK-RE]+[INFERRED]

```
OMCI (GEM port CTP / T-CONT / priority queue / VLAN filter)
  └─ airoha_xpon.c installs services → airoha_eth xpon_services[] (gem, tcont, queue, vlan, pcp)
       ├─ CPU path  : QDMA TX msg0 {CHAN=T-CONT, QUEUE=queue, SP_TAG=GEM}, msg1 {NBOQ=T-CONT, FPORT=GDM2}   [HW: works in v1.2.0]
       └─ PPE path  : FOE {data.CHANNEL=T-CONT, data.QID=queue, IB2.PSE_PORT=GDM2, IB2.PSE_QOS=1, l2.etype(SP_TAG)=GEM}  [STOCK-RE layout, not yet HW]
```

In v1.3.0 the PPE values come from the same service lookup the CPU path uses.
`airoha_eth_xpon_flow_tx_info()` calls `airoha_eth_xpon_lookup_service()`, so a
hardware flow selects the same GEM, T-CONT and queue as the software path would
for the same VLAN.

---

## 4. Wi-Fi (MT7916) acceleration

| Finding | Label |
|---|---|
| The stock DTS declares `wdma` (`en751221,wdma`, `0x1fa06000`+`0x1fa06400`, 6 IRQs) and `wed`/`wed2` (`en751221,wed`, `0x1fa02000`, `0x1fa03000`, `wed_num = 2`, `pci_slot_map = <0 1>`). | [STOCK-RE] |
| `mt_whnat.ko` (GPL) exports `wed_init`, `wed_ring_init`, `wed_tx_ring_init`, `token_info_init`, `wdma_init` and `wdma_rx_ring_init`. This is the MediaTek WHNAT/WED v1 driver model. | [STOCK-RE] |
| **Correction to v1.2.0 docs:** v1.2.0 said EN7523 has no WED/WDMA. The stock DTS and `mt_whnat.ko` show that EN7523 has WED v1–style blocks. Their compatibility with Linux `mtk_wed` has not been established. | [STOCK-RE] |
| The NPU firmware also carries a Wi-Fi RX-offload path (BA reorder, RX descriptors), used by the stock `mt7916_ap.ko` stack. | [STOCK-RE] |

**Not implemented in v1.3.0.** The blocker is concrete: Linux `mtk_wed` is
bound to `mtk_eth_soc` (its PPE, WDMA and register layout). Attaching it to
`airoha_eth` on EN7523 needs three things:

1. The WED/WDMA register map at `0x1fa02000/0x1fa03000/0x1fa06000` checked
   against `mtk_wed_regs.h`.
2. The FE PSE port that WDMA uses on EN7523.
3. mt76 `mt7915e` WED attach on a 32-bit ARM platform.

Each of these needs register reads on a running unit, which this release cannot
make. Wi-Fi traffic keeps using the validated mt76 software path. Wi-Fi
flowtable entries are refused: `airoha_ppe_get_wdma_info()` only resolves
`mtk_wdma` paths, which mt76 does not create without WED.

---

## 5. Checksum, SG and TSO

| Finding | Label |
|---|---|
| `airoha_eth` already advertises `NETIF_F_IP_CSUM / IPV6_CSUM / SG / TSO / TSO6` (`AIROHA_HW_FEATURES`). It fills the QDMA TX message TCO/UCO/ICO/TSO bits. | [SRC] |
| Stock `tso2.ko` is a LAN-only helper (`tso_lan`, `qdma_bm_transmit_packet_tso`, `tsoShortcut`) on top of the same QDMA descriptor bits. No separate checksum or segmentation engine was found. | [STOCK-RE] |
| GDM2/xPON generic offloads stay as in v1.2.0. The spec forbids re-enabling the GDM2 features known to stall. | — |

**No change in v1.3.0.** The hardware capability is already in use where it is
safe (LAN). Nothing new was found to justify touching GPON TX.

---

## 6. Capability matrix

| Capability | v1.2.0 | v1.3.0 default | v1.3.0 enabled | Evidence level |
|---|---|---|---|---|
| Software flow offload (nftables) | on | on | on (fallback) | [HW] |
| PPE IPv4 TCP/UDP NAPT, LAN→GPON | — | off | yes (GEM/T-CONT from OMCI service) | [STOCK-RE]+[SRC], **not HW** |
| PPE IPv4 TCP/UDP, GPON→LAN | — | off | **not supported** (ingress allow-list), see §9 | design |
| PPE IPv6 5-tuple route | — | off | opt-in (`ipv6_tcp/udp`) | [SRC], **not HW** |
| PPPoE / single 802.1Q on WAN, upstream | sw | sw | yes (PPE VLAN/PPPoE insert, PCP 0) | [SRC]+[INFERRED], **not HW** |
| VLAN whose GEM depends on 802.1p | sw | sw | **always sw** (refused) | design |
| QinQ / DS-Lite / 6RD | sw | sw | sw | — |
| Wi-Fi↔GPON (WED/NPU) | sw | sw | sw | blocker §4 |
| NPU boot | no | no | no | §2 |
| LAN TSO/CSUM | on | on | on | [SRC] |
| OMCI / PLOAM / management | CPU | CPU | CPU (never in the flowtable) | design |

---

## 7. Design of patch 950-40

- **Master switch** `airoha_eth.en7523_hw_offload` (default `N`).
  - While off, the driver refuses `FLOW_CLS_REPLACE` and xPON tc/flowtable
    binds (950-31 behaviour), and never initialises the PPE.
  - `DESTROY`, `STATS` and `UNBIND` always pass.
  - Writing `0` at runtime schedules a work item that marks every bound FOE entry
    INVALID. Every BIND commit is refused afterwards.
- **No NPU, no `request_module()`** on EN7523. The 950-31 D-state hang happened
  while hardware offload was being set up on `eth1`. The old code called
  `request_module("airoha-npu")` from the flowtable workqueue while holding
  `flow_offload_mutex`, once per flow. That is the most likely cause, but it was
  **not reproduced**.
- **Revalidation.** Every BIND commit of a GPON-egress entry (PSE port GDM2 with
  PSE_QOS) re-resolves the service. If the service changed, the entry is rewritten
  (CHANNEL, QID, GEM). If it is gone, the entry stays unbound (software path).
- **OMCI reprovisioning.** Any service-table rebuild queues a work item that
  unbinds every GPON-egress hardware flow.
  - The lock order is always `ppe_lock → xpon_service_lock`. The service path
    only calls `schedule_work()`.
  - The work item drops `ppe_lock` every 256 entries.
- **Upstream only.** `airoha_ppe_flow_offload_replace()` accepts a flow only when
  its ingress device is an airoha LAN GDM port, either directly or through a DSA
  user port. Everything else stays on the CPU path: GPON→LAN, PPPoE or VLAN over
  the WAN, Wi-Fi, and an unknown or missing ingress. This keeps the per-GEM VLAN
  isolation of `950-30`.
  `airoha_eth.en7523_gpon_dir` accepts only `0` and `1`; writing `2` returns `-EINVAL`.
- **No O5, no binding.** A GPON-egress bind is refused without carrier. Leaving
  O5 queues the same flush as an OMCI service change.
- **Safe rewrite.** On EN7523, committing over a bound entry first sets it to
  INVALID (`wmb()`) and then writes the new data. The flush walks the table twice
  so that a hardware `ib1` write-back cannot leave an entry bound.
  The flow-kind mask `airoha_eth.en7523_offload` is unchanged.
- **Telemetry** in `debugfs ppe/en7523_accel`:
  - state: `ready`, `bound`, `bound_gpon_upstream`
  - refusals: `replace_gated`, `commit_gated`, `gpon_lookup_miss`,
    `gpon_pcp_reject`, `gpon_dir_reject`, `ingress_reject`
  - revalidation: `gpon_revalidate_update`, `gpon_revalidate_drop`
  - flushes: `flush_runs`, `flushed_entries`

**Unchanged:** R10 optical safety, the central TX gate, the rogue-ONU and
TX-fault latches, O7, PLOAM, OMCC AES, GEM encryption, BIP, DBA, the
extended-preamble gate, and the dual-slot layout.

---

## 8. Using it

```sh
gw040ns-accel status          # switches, PPE state, counters
gw040ns-accel preflight       # O5, OMCI, optical alarms, VLAN 802.1p mapping check
gw040ns-accel enable          # this boot only: pre-checks, kernel switch, flow_offloading_hw=1, fw reload
                              # (rolls back by itself if fw4 rejects the offload flowtable)
gw040ns-accel validate        # PASS/WARN/FAIL report (run after some WAN traffic)
gw040ns-accel disable         # immediate: unbind HW flows, flow_offloading_hw=0, fw reload
```

LuCI: **Network → Hardware Acceleration**.

**Recommended first test** (the PON is shared, so keep every change reversible):

1. Take a baseline with `gw040ns-validate` and a speed test, with acceleration
   off.
2. Run `gw040ns-accel enable`, generate traffic, then run
   `gw040ns-accel validate`.
3. Check `dmesg` for PPE errors.
4. Confirm the GPON state stays O5 and OMCI stays operational.
5. If anything looks wrong, run `gw040ns-accel disable`. The software path
   resumes immediately.

**Rollback levels:**

1. `gw040ns-accel disable`: runtime, no reboot. The PPE stays in pass-through
   until the next reboot.
2. Reboot, or a power loss or crash: HW NAT is **always off after boot**. The
   exact v1.2.0 datapath is back and the PPE is not initialised. There is no
   persistent "enabled" option at all.
3. `sysupgrade` back to the v1.2.0 image (Slot B).
4. `gw040ns-bootflag stock && reboot`: VNPT stock firmware (Slot A).

At every boot, `/etc/init.d/gw040ns-accel` (S18, before the firewall at S19)
writes `en7523_hw_offload=0` and resets `flow_offloading_hw=0` if a previous
runtime enable left it at 1. Failsafe mode runs neither script. The kernel
default is off, so LAN, SSH, LuCI and failsafe keep the v1.2.0 behaviour.

---

## 9. Known limitations

- **None of the new datapath has run on hardware.** The GEM/T-CONT FOE encoding
  is copied from stock `hw_nat.ko`. Whether the 6.18 QDMA1 hardware-forward
  queues deliver PPE traffic to the right T-CONT is unproven.
- Firewall semantics and traffic shaping are the same as for software flow
  offload: offloaded flows bypass egress qdiscs (as in v1.2.0 with
  `flow_offloading=1`).
- After an OMCI service change or an O5 loss, unbound flows are rebound only
  when the PPE reports them to the CPU again. Each rebind is revalidated against
  the current service table. After a runtime disable, nothing is rebound.
- **802.1p:** the PPE inserts the WAN VLAN tag with PCP 0. `gw040ns-accel enable`
  refuses to switch on if any VLAN device has a non-zero egress priority mapping.
- PPPoE over GPON stores the GEM in `l2.etype` and relies on IB1.PPPOE for the
  PPPoE header, as the DSA path does. This is copied from stock and has not been
  validated on hardware.
- Per-flow hardware byte/packet counters are not available (EN7523 64/80-byte
  entries have no NPU stats). `nft` flow counters are not updated for
  hardware-forwarded packets.
- Wi-Fi acceleration and the NPU are not implemented (§2, §4).
- Downstream (GPON→LAN) offload is **not supported** in this release. Its PPE key
  is the 5-tuple, not the ingress GEM, so it could not enforce the 950-30 per-GEM
  VLAN isolation. The stock firmware has the same gap: `PpeGemportCheck` only
  sees packets that reach the CPU.
- The five patches `100-*`, `110-*`, `202-29/30-*` and `610-*` were already in the
  v1.2.0 build tree but were untracked on `main`. v1.3.0 tracks them; their
  content is unchanged.

---

## 10. Safety audit of 950-40 (v1.3.0-exp1)

Every finding below comes from reading the patched source. None of it has been
tested on hardware.

| Area | Finding | Result |
|---|---|---|
| FOE stride | 64-byte struct, TB_CFG BIT(3)=0 (stock: BIT(3) only for foeSize 80), `static_assert` on size and offsets | **fixed** (was 80-byte stride) |
| Alignment | `dmam_alloc_coherent` table, entries at `i*64`; SRAM commit writes 16 words | OK |
| Endianness | LE ARMv7 host, LE FE registers; MAC fields use `get_unaligned_be*` as upstream | OK |
| DMA coherency | FOE table is coherent (uncached on ARMv7); `wmb()` before `ib1`; no PPE DRAM cache register in this tree | OK [INFERRED: no cache] |
| Bind ordering | upstream wrote data with the old BIND still set | **fixed**: INVALID + `wmb()` first |
| Flush race | HW `ib1` timestamp write-back could resurrect BIND | **mitigated**: two passes 2–4 ms apart |
| Lock order | `ppe_lock(bh) → xpon_service_lock(bh)`; service/link paths only `schedule_work()`; `flow_offload_mutex` never under either | OK |
| RTNL | no RTNL taken; ingress lookup uses `dev_get_by_index_rcu` under RCU | OK |
| GEM/T-CONT IPv4 | CHANNEL/QID in `ipv4.data@40`, GEM in `l2.etype@46` | matches stock |
| GEM/T-CONT IPv6 | `ipv6.data@40`, `ib2@44`, `etype@50` | matches stock (IPv6 off by default) |
| OMCI change | service rebuild → flush GPON entries; every rebind re-resolved | OK |
| O5 loss | was not handled | **fixed**: link-down flush + bind refused without carrier |
| PPPoE reconnect / VLAN change | netdev teardown removes the nft flows (`FLOW_CLS_DESTROY`); new flows are revalidated | OK (standard flowtable) |
| Downstream | ingress check by ifindex only matched the raw xPON netdev | **fixed**: LAN ingress allow-list, downstream impossible |
| 802.1p | HW tags with PCP 0 | **guarded** in `enable` pre-check |
| Firewall | only established flows that fw4 already accepted are offered; no change to rules | OK |
| OMCI/PLOAM | CPU-generated, never forwarded flows, never offloaded | OK |
| Fallback | every refusal returns `-EOPNOTSUPP` → nft keeps the software flow | OK |
| Optical safety | `airoha_xpon.c`, `airoha_ploam.c` and `airoha_gpon_omci.c` are not touched; in `airoha_eth.c` the xPON link notifier only gains a `schedule_work()` | unchanged |

