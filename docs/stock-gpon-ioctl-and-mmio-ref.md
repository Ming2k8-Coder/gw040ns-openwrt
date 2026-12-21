> **Note:** Statically extracted via Ghidra from stock VNPT GW040-NS (`G040E5...`) kernel modules. KSEG1 addresses (`0xbfxxxxxx`) map directly to physical MMIO (`0x1fxxxxxx`).

# GW040-NS GPON/XPON Hardware Register & Hook Map

Extracted automatically from Ghidra decompiled C pseudocode (`extracted/decompiled/*.c`).

## `phy_ko.c` (399 named functions)

- **MMIO Registers (96 unique):**
All unique MMIO addresses: 0x1faf300c, 0x1faf3028, 0x1faf4100, 0x1faf4110, 0x1faf4120, 0x1faf4124, 0x1faf412c, 0x1faf4130, 0x1faf4134, 0x1faf413c, 0x1faf415c, 0x1faf4200, 0x1faf4204, 0x1faf4214, 0x1faf4244, 0x1faf4248, 0x1faf424c, 0x1faf4304, 0x1faf433c, 0x1faf4344, 0x1faf4530, 0x1faf4600, 0x1faf4608, 0x1faf4614, 0x1faf4620, 0x1faf4710, 0x1faf4800, 0x1faf4804, 0x1faf4808, 0x1faf480c, 0x1faf4810, 0x1fbf0300, 0xbfaf0104, 0xbfaf0108, 0xbfaf010c, 0xbfaf0110, 0xbfaf0114, 0xbfaf0118, 0xbfaf011c, 0xbfaf0124, 0xbfaf0128, 0xbfaf012c, 0xbfaf0130, 0xbfaf0138, 0xbfaf013c, 0xbfaf0140, 0xbfaf0144, 0xbfaf0148, 0xbfaf014c, 0xbfaf0150, 0xbfaf0164, 0xbfaf01a0, 0xbfaf01f4, 0xbfaf01f8, 0xbfaf0200, 0xbfaf020c, 0xbfaf021c, 0xbfaf0228, 0xbfaf0230, 0xbfaf0234, 0xbfaf0238, 0xbfaf023c, 0xbfaf0240, 0xbfaf0244, 0xbfaf0248, 0xbfaf024c, 0xbfaf0250, 0xbfaf0254, 0xbfaf0258, 0xbfaf0268, 0xbfaf0298, 0xbfaf02a0, 0xbfaf02a4, 0xbfaf02c0, 0xbfaf02c4, 0xbfaf02d4, 0xbfaf03a0, 0xbfaf0400, 0xbfaf0404, 0xbfaf0408, 0xbfaf040c, 0xbfaf0424, 0xbfaf042c, 0xbfaf0430, 0xbfaf0434, 0xbfaf0438, 0xbfaf04a0, 0xbfaf04a4, 0xbfaf0510, 0xbfaf0520, 0xbfaf0534, 0xbfaf05e0, 0xbfaf05f0, 0xbfaf05f4, 0xbfaf05f8, 0xbfbf0204, 0xbfd33333
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x19, 0)`
- **Proc/Debug Entries:** `MAC set xpon_mode=%d, do nothing`, `[%lu0ms][%s:%d] error input : gpon_gsync_prot. `, `[%lu0ms][%s:%d] error input : gpon_m1_lmt. `, `[%lu0ms][%s:%d] error input : gpon_m2_lmt. `, `create los_proc proc fail.`, `pon_phy`, `pon_phy_init`, `pon_phy_status`, `tc3162/los_status`, `xpon_phy`, `xpon_phy %s\r`

## `xpon_ko.c` (667 named functions)

- **MMIO Registers (7 unique):**
  `0xbfaf0144`, `0xbfb00834`, `0xbfb51514`, `0xbfb51890`, `0xbfb57130`, `0xbfb57134`, `0xbfb59640`
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x11, 0)`, `(0x12, 0)`, `(0x13, 0)`, `(0x1a, 0)`, `(0x1b, 0)`, `(0x24, 0)`, `(0x36, 0)`, `(0x3b, 0)`
- **Proc/Debug Entries:** `%d:ONU activation failed. The gpon tx packet is %llu.`, `%d:ONU activation successful. The gpon tx packet is %llu.`, `%s:%d call gpon disable.`, `%s:%d trafficup_dbg:[%s] [%d] gpon_traffic_status = %d!`, `&gpPonSysData->xpon_daemon.wq`, `@%s>>%d--xpon_daemon init failed`, `Error: can't allocate buffer for xpon_regs_p.`, `Finish to test the gpon ONU connection.`, `Finish to test the gpon ONU hotplug connection.`, `SW call xpon_dying_gasp_interrupt `, `[%lu0ms]After gponDevSetNewTod: sec = %x, nanosec = %x`, `[%lu0ms]Before gponDevSetNewTod sec = %x, nanosec = %x`, `[%lu0ms]GPON IRQ: gpon detect los lof.`, `[%lu0ms]GPON IRQ: gpon detect phy ready.`, `[%lu0ms]gpon isr clear dying gasp status`

## `xpon_int_ko.c` (14 named functions)

- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x19, 0)`
- **Proc/Debug Entries:** `xpon irq initialization failed`, `xpon_isr`

## `gpon_flow_ko.c` (149 named functions)

- **Proc/Debug Entries:** `%s [%d]: gpon_pkt_downstream_ani Fail\r`, `%s [%d]: gpon_pkt_handle_after_fwd_done Fail\r`, `%s [%d]: gpon_pkt_init_fwd_info Fail\r`, `%s [%d]: gpon_pkt_upstream_ani Fail\r`, `%s [%d]: gpon_pkt_upstream_uni Fail\r`, `ERROR!Create proc directory gpon_flow fail!`, `ERROR!Create proc entry debug fail!`, `ERROR!gpon_flow_ioctl_init,create chrdev gpon_flow fail`, `Enter gpon_flow_init_me_map classId=%d greater %d`, `[%s][%d] gpon_hash_destroy_table Fail`, `[%s][%d] gpon_hash_inflate_table Fail`, `[%s][%d]: gpon_flow_me_general_update fail,index = %d.`, `[%s][%d]: gpon_queue_mapping_hook invalid!`, `change gpon flow switch from [%s] to [%s]`, `gpon flow is [%s]!`

## `xponmap_ko.c` (117 named functions)

- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x1b, 0)`
- **Proc/Debug Entries:** `/dev/xponmap`, `\r Not do gpon downstream mapping option`, `gpon_ds_mapping_assign_queue`, `gpon_mapping_hook:`, `gponmap`, `gponmap/gponmap_debug`, `gponmap_ioctl: cmd = %x!`, `xponmap`, `xponmap: can't get major %d`

## `ponvlan_ko.c` (102 named functions)

- **Proc/Debug Entries:** `[%s:%d]: gponAniMap Disable`, `[%s:%d]: gpon_ani_map_get_by_gem fail`, `gpon_ani_map_get_by_gem`

## `fe_core_ko.c` (372 named functions)

- **MMIO Registers (393 unique):**
All unique MMIO addresses: 0xbfa04000, 0xbfb00834, 0xbfb00954, 0xbfb50000, 0xbfb50004, 0xbfb50008, 0xbfb5000c, 0xbfb50010, 0xbfb50014, 0xbfb50018, 0xbfb5001c, 0xbfb50024, 0xbfb50030, 0xbfb50034, 0xbfb50038, 0xbfb50040, 0xbfb50044, 0xbfb50048, 0xbfb50050, 0xbfb50054, 0xbfb50058, 0xbfb5005c, 0xbfb50070, 0xbfb50080, 0xbfb50084, 0xbfb50088, 0xbfb5008c, 0xbfb50090, 0xbfb50094, 0xbfb50098, 0xbfb5009c, 0xbfb50100, 0xbfb50104, 0xbfb50108, 0xbfb5010c, 0xbfb50110, 0xbfb50114, 0xbfb50118, 0xbfb5011c, 0xbfb50134, 0xbfb50138, 0xbfb50148, 0xbfb50150, 0xbfb50154, 0xbfb50158, 0xbfb5015c, 0xbfb50160, 0xbfb50164, 0xbfb50168, 0xbfb5016c, 0xbfb50170, 0xbfb50174, 0xbfb50194, 0xbfb501a0, 0xbfb501a4, 0xbfb50200, 0xbfb50280, 0xbfb50284, 0xbfb50308, 0xbfb50310, 0xbfb50318, 0xbfb5031c, 0xbfb50320, 0xbfb50324, 0xbfb50330, 0xbfb50334, 0xbfb50338, 0xbfb5033c, 0xbfb50340, 0xbfb50344, 0xbfb50348, 0xbfb5034c, 0xbfb50350, 0xbfb50354, 0xbfb50358, 0xbfb5035c, 0xbfb50360, 0xbfb50364, 0xbfb50368, 0xbfb50370, 0xbfb50378, 0xbfb50380, 0xbfb50388, 0xbfb5038c, 0xbfb50390, 0xbfb50394, 0xbfb50398, 0xbfb5039c, 0xbfb503a0, 0xbfb503a4, 0xbfb503a8, 0xbfb503ac, 0xbfb503b0, 0xbfb503b4, 0xbfb503b8, 0xbfb503bc, 0xbfb503c0, 0xbfb503c4, 0xbfb503c8, 0xbfb503cc, 0xbfb503d0, 0xbfb503d4, 0xbfb503f0, 0xbfb503f4, 0xbfb503f8, 0xbfb503fc, 0xbfb50400, 0xbfb50404, 0xbfb50408, 0xbfb5040c, 0xbfb50410, 0xbfb50414, 0xbfb50418, 0xbfb5041c, 0xbfb50500, 0xbfb50504, 0xbfb50508, 0xbfb5050c, 0xbfb50510, 0xbfb50514, 0xbfb50518, 0xbfb5051c, 0xbfb50520, 0xbfb50524, 0xbfb50528, 0xbfb5052c, 0xbfb50540, 0xbfb50544, 0xbfb50548, 0xbfb50570, 0xbfb50574, 0xbfb50580, 0xbfb5058c, 0xbfb50590, 0xbfb50594, 0xbfb50598, 0xbfb505a0, 0xbfb505a4, 0xbfb505a8, 0xbfb505b0, 0xbfb505b4, 0xbfb505c4, 0xbfb505c8, 0xbfb505cc, 0xbfb505d0, 0xbfb505d4, 0xbfb505f0, 0xbfb50600, 0xbfb50604, 0xbfb50608, 0xbfb5060c, 0xbfb50648, 0xbfb5064c, 0xbfb50650, 0xbfb50654, 0xbfb50658, 0xbfb5065c, 0xbfb5073c, 0xbfb50740, 0xbfb50744, 0xbfb50748, 0xbfb5074c, 0xbfb50750, 0xbfb50754, 0xbfb50758, 0xbfb5075c, 0xbfb50760, 0xbfb50764, 0xbfb50768, 0xbfb5076c, 0xbfb50780, 0xbfb51100, 0xbfb51104, 0xbfb51114, 0xbfb511c4, 0xbfb511c8, 0xbfb511cc, 0xbfb511f4, 0xbfb51200, 0xbfb51204, 0xbfb51208, 0xbfb5120c, 0xbfb51210, 0xbfb51214, 0xbfb51218, 0xbfb5121c, 0xbfb51220, 0xbfb51224, 0xbfb51228, 0xbfb5122c, 0xbfb51230, 0xbfb51234, 0xbfb51238, 0xbfb5123c, 0xbfb51240, 0xbfb51244, 0xbfb51248, 0xbfb5124c, 0xbfb51250, 0xbfb51254, 0xbfb51258, 0xbfb5125c, 0xbfb51260, 0xbfb51264, 0xbfb51268, 0xbfb5126c, 0xbfb51270, 0xbfb51274, 0xbfb51278, 0xbfb5127c, 0xbfb51280, 0xbfb51284, 0xbfb51288, 0xbfb5128c, 0xbfb51290, 0xbfb51294, 0xbfb51298, 0xbfb5129c, 0xbfb512a0, 0xbfb512a4, 0xbfb5133c, 0xbfb51340, 0xbfb51344, 0xbfb51348, 0xbfb5134c, 0xbfb51350, 0xbfb51354, 0xbfb51358, 0xbfb5135c, 0xbfb51360, 0xbfb51364, 0xbfb51368, 0xbfb5136c, 0xbfb51380, 0xbfb51384, 0xbfb51388, 0xbfb5138c, 0xbfb51390, 0xbfb51394, 0xbfb51398, 0xbfb5139c, 0xbfb513a0, 0xbfb513a4, 0xbfb513a8, 0xbfb513ac, 0xbfb513b0, 0xbfb513b4, 0xbfb513b8, 0xbfb513bc, 0xbfb513c0, 0xbfb513c4, 0xbfb513c8, 0xbfb513cc, 0xbfb513d0, 0xbfb513d4, 0xbfb513d8, 0xbfb513dc, 0xbfb513e0, 0xbfb513e4, 0xbfb513e8, 0xbfb513ec, 0xbfb513f0, 0xbfb513f4, 0xbfb513f8, 0xbfb513fc, 0xbfb51400, 0xbfb51404, 0xbfb51408, 0xbfb5140c, 0xbfb51410, 0xbfb51414, 0xbfb51418, 0xbfb5141c, 0xbfb514fc, 0xbfb51500, 0xbfb51504, 0xbfb51508, 0xbfb5150c, 0xbfb51510, 0xbfb51514, 0xbfb51518, 0xbfb5151c, 0xbfb51520, 0xbfb51524, 0xbfb51528, 0xbfb51530, 0xbfb51534, 0xbfb51538, 0xbfb5153c, 0xbfb5154c, 0xbfb5156c, 0xbfb51570, 0xbfb51574, 0xbfb51580, 0xbfb5158c, 0xbfb51590, 0xbfb51594, 0xbfb51598, 0xbfb515a0, 0xbfb515a4, 0xbfb515a8, 0xbfb515b0, 0xbfb515b4, 0xbfb515c4, 0xbfb515c8, 0xbfb515cc, 0xbfb515d0, 0xbfb515d4, 0xbfb515f0, 0xbfb51600, 0xbfb51604, 0xbfb51608, 0xbfb5160c, 0xbfb51610, 0xbfb51614, 0xbfb51618, 0xbfb5161c, 0xbfb51620, 0xbfb51624, 0xbfb51628, 0xbfb5162c, 0xbfb51630, 0xbfb51634, 0xbfb51638, 0xbfb5163c, 0xbfb51640, 0xbfb51648, 0xbfb5164c, 0xbfb51650, 0xbfb51654, 0xbfb51658, 0xbfb5165c, 0xbfb51660, 0xbfb51664, 0xbfb51668, 0xbfb5166c, 0xbfb51670, 0xbfb51674, 0xbfb51678, 0xbfb5167c, 0xbfb51680, 0xbfb51684, 0xbfb51688, 0xbfb5168c, 0xbfb51690, 0xbfb51694, 0xbfb51698, 0xbfb5169c, 0xbfb516b0, 0xbfb516b4, 0xbfb5173c, 0xbfb51740, 0xbfb51744, 0xbfb51748, 0xbfb5174c, 0xbfb51750, 0xbfb51754, 0xbfb51758, 0xbfb5175c, 0xbfb51760, 0xbfb51764, 0xbfb51768, 0xbfb5176c, 0xbfb51780, 0xbfb51788, 0xbfb5178c, 0xbfb51790, 0xbfb51794, 0xbfb51798, 0xbfb5179c, 0xbfb517b8, 0xbfb517bc, 0xbfb517c0, 0xbfb517c4, 0xbfb517c8, 0xbfb517cc, 0xbfb517e8, 0xbfb517ec, 0xbfb517f0, 0xbfb517f4, 0xbfb517f8, 0xbfb517fc, 0xbfb51ab0, 0xbfb51ab4, 0xbfb52100, 0xbfb52104, 0xbfb52108, 0xbfb52388, 0xbfb540ac, 0xbfb540f0, 0xbfb55004, 0xbfb550f0, 0xbfb5b600
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x11, 0)`, `(0x12, 0)`, `(0x14, 0)`, `(0x17, 0)`, `(0x19, 0)`, `(0x34, 0)`
- **Proc/Debug Entries:** `echo aging [0~3] > /proc/tc3162/mbi_unlock`, `echo retire [0~32] > /proc/tc3162/mbi_unlock`, `echo set sptagtpid [tpid(hex)]  >/proc/tc3162/gdm3_sptag `, `echo terminate > /proc/tc3162/mbi_unlock`, `tc3162/channel_retire`, `tc3162/cwmp_port_config`, `tc3162/down_stream_traffic_ratelimit`, `tc3162/dyn_qdma_txq_cngst_threshold`, `tc3162/fe_acnt0_mapping`, `tc3162/fe_acnt1_mapping`, `tc3162/fe_acnt2_mapping`, `tc3162/fe_debug_reg`, `tc3162/fe_default_wan_itf`, `tc3162/fe_dyn_qdma_wan_txq_cngst`, `tc3162/fe_oq_cnt`

## `eth_ko.c` (582 named functions)

- **MMIO Registers (96 unique):**
All unique MMIO addresses: 0x1f000000, 0xbfa2015c, 0xbfb00064, 0xbfb000f8, 0xbfb00834, 0xbfb50400, 0xbfb50500, 0xbfb50510, 0xbfb50540, 0xbfb505a4, 0xbfb51500, 0xbfb58000, 0xbfb5800c, 0xbfb58010, 0xbfb5801c, 0xbfb58020, 0xbfb58024, 0xbfb58044, 0xbfb58048, 0xbfb5804c, 0xbfb58050, 0xbfb58054, 0xbfb58074, 0xbfb58078, 0xbfb5807c, 0xbfb58080, 0xbfb58084, 0xbfb58088, 0xbfb5808c, 0xbfb58090, 0xbfb58094, 0xbfb58098, 0xbfb580a0, 0xbfb580a4, 0xbfb590e0, 0xbfb59f60, 0xbfb59f68, 0xbfb59f70, 0xbfb59f78, 0xbfb59f90, 0xbfb59f98, 0xbfb59f9c, 0xbfb59fa0, 0xbfb59fa8, 0xbfb59fac, 0xbfb59fe0, 0xbfb59fe4, 0xbfb59ff0, 0xbfb5a004, 0xbfb5a010, 0xbfb5a504, 0xbfb5a50c, 0xbfb5a510, 0xbfb5a604, 0xbfb5a60c, 0xbfb5a610, 0xbfb5b000, 0xbfb5b008, 0xbfb5b0e0, 0xbfb5b0ec, 0xbfb5b0f0, 0xbfb5b404, 0xbfb5b500, 0xbfb5b600, 0xbfb5c000, 0xbfb5c008, 0xbfb5c00c, 0xbfb5c014, 0xbfb5c048, 0xbfb5c060, 0xbfb5c068, 0xbfb5c06c, 0xbfb5c074, 0xbfb5c078, 0xbfb5c07c, 0xbfb5c080, 0xbfb5c084, 0xbfb5c0a8, 0xbfb5c648, 0xbfb5c64c, 0xbfb5c66c, 0xbfb5c6a8, 0xbfb5c6ac, 0xbfb5cfe0, 0xbfb5f018, 0xbfb5f01c, 0xbfb5f804, 0xbfb5f808, 0xbfb5f830, 0xbfb5f840, 0xbfb5fa00, 0xbfb5fa40, 0xbfb5fd04, 0xbfb5fd10, 0xbfb5fd14, 0xbfb5fd18, 0xbfb5fffc, 0xbfffffff
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x11, 0)`, `(0x12, 0)`, `(0x13, 0)`, `(0x14, 0)`, `(0x18, 0)`, `(0x1d, 0)`, `(0x1d, 1)`, `(0x1d, 2)`, `(0x1d, 3)`, `(0x1d, 4)`, `(0x1d, 5)`, `(0x1d, 6)`, `(0x1e, 0)`, `(0x24, 0)`, `(0x3c, 0)`, `(0x42, 1)`
- **Proc/Debug Entries:** `/proc/tcconsole.tmp`, `tc3162/7516bt_init`, `tc3162/acl_rule`, `tc3162/dyn_qdma1_txq_cngst_threshold`, `tc3162/eth1_qoswrr`, `tc3162/eth1_tcqos_disc`, `tc3162/eth_force_destq`, `tc3162/eth_link_st`, `tc3162/eth_mac_default_queuemask`, `tc3162/eth_pausetime_for_test`, `tc3162/eth_port_status`, `tc3162/eth_portmap`, `tc3162/eth_rx_packet_number`, `tc3162/eth_stats`, `tc3162/eth_sync_mactable`

## `eth_ephy_ko.c` (137 named functions)

- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x17, 0)`

## `qdma_lan_ko.c` (463 named functions)

- **MMIO Registers (5 unique):**
  `0x1fb54000`, `0xbfb00070`, `0xbfb50e00`, `0xbfb50f18`, `0xbfb5a610`
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x13, 0)`, `(0x17, 0)`, `(0x34, 0)`
- **Proc/Debug Entries:** ` > /proc/%s`, `echo [1~5] > /proc/%s`, `echo [chnlId:0~31] sp > /proc/%s`, `echo [chnlId:0~31] wrr w0 w1 w2 w3 w4 w5 w6 w7 > /proc/%s`, `echo [chnlId:0~31] wrr2 w0 w1 > /proc/%s`, `echo [chnlId:0~31] wrr3 w0 w1 w2 > /proc/%s`, `echo [chnlId:0~31] wrr4 w0 w1 w2 w3 > /proc/%s`, `echo [chnlId:0~31] wrr5 w0 w1 w2 w3 w4 > /proc/%s`, `echo [chnlId:0~31] wrr6 w0 w1 w2 w3 w4 w5 > /proc/%s`, `echo [chnlId:0~31] wrr7 w0 w1 w2 w3 w4 w5 w6 > /proc/%s`, `echo mode [tx_mode] [fport] [wifi_bit] > /proc/%s`, `tc3162/lan_tx`

## `qdma_wan_ko.c` (438 named functions)

- **MMIO Registers (3 unique):**
  `0x1fb56000`, `0xbfb00070`, `0xbfb50e00`
- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x13, 0)`, `(0x17, 0)`
- **Proc/Debug Entries:** ` > /proc/%s`, `echo [chnlId:0~31] sp > /proc/%s`, `echo [chnlId:0~31] wrr w0 w1 w2 w3 w4 w5 w6 w7 > /proc/%s`, `echo [chnlId:0~31] wrr2 w0 w1 > /proc/%s`, `echo [chnlId:0~31] wrr3 w0 w1 w2 > /proc/%s`, `echo [chnlId:0~31] wrr4 w0 w1 w2 w3 > /proc/%s`, `echo [chnlId:0~31] wrr5 w0 w1 w2 w3 w4 > /proc/%s`, `echo [chnlId:0~31] wrr6 w0 w1 w2 w3 w4 w5 > /proc/%s`, `echo [chnlId:0~31] wrr7 w0 w1 w2 w3 w4 w5 w6 > /proc/%s`

## `npu_ko.c` (22 named functions)


## `ponmacfilter_ko.c` (21 named functions)


## `xpon_igmp_ko.c` (284 named functions)

- **ECNT Hooks (`__ECNT_HOOK(group, id)`):** `(0x17, 0)`, `(0x1d, 0)`, `(0x1d, 1)`, `(0x1d, 2)`, `(0x1d, 3)`, `(0x1d, 4)`, `(0x1d, 5)`, `(0x1d, 6)`, `(0x2b, 0)`
- **Proc/Debug Entries:** `Debug info, func: %s, line:%d\t  xpon_hwnat_learn_flow.`, `ERROR! xpon_init_dev,create chrdev xpon_igmp fail`, ` <========xpon_ani_incoming_handle: free skb`, ` <========xpon_uni_incoming_handle`, ` <========xpon_uni_incoming_handle: free skb`, ` ========>xpon_hwnat_add_drop(): tpye = %x`, ` ========>xpon_igmp_ioctl():cmd = %d`, ` ========>xpon_uni_incoming_handle`, ` initilize xpon igmp module....`, ` xpon_igmp_add_fwdentry(): %d %d %d`, ` xpon_igmp_add_whitelist():list = %d`, ` xpon_igmp_del_fwdentry(): %d %d %d`, ` xpon_igmp_set_ioctl:port = %d,val = %d`, ` xpon_pass_rate_limit(): maxrate = %d port = %d diff = %d`, ` xpon_switch_add_vid(): port = %d, idx = %d, vid = %d`

## `ecnthook_ko.c` (18 named functions)

- **Proc/Debug Entries:** `ecnt_hook_register_init, create ecnt_hook proc fail`

## `sif_ko.c` (80 named functions)

- **Proc/Debug Entries:** `tc3162/sifm_log_lever`


## `/dev/pon` 133-Ioctl UAPI (`ecnt_pon_ioctl.h`)

```c
/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Auto-extracted from GW040-NS xpon.ko (EcoNet EN7523) */
#ifndef _ECNT_PON_IOCTL_H_
#define _ECNT_PON_IOCTL_H_

#include <linux/ioctl.h>

/* PHY commands (magic 0xd7) - 7 ioctls */
#define ECNT_PHY_IOW_0x01_4  0x4004d701  /* _IOW(0xd7, 0x01, 4) */
#define ECNT_PHY_IOW_0x03_4  0x4004d703  /* _IOW(0xd7, 0x03, 4) */
#define ECNT_PHY_IOW_0x04_4  0x4004d704  /* _IOW(0xd7, 0x04, 4) */
#define ECNT_PHY_IOR_0x01_4  0x8004d701  /* _IOR(0xd7, 0x01, 4) */ /* FUN_0003f800 */
#define ECNT_PHY_IOR_0x02_4  0x8004d702  /* _IOR(0xd7, 0x02, 4) */
#define ECNT_PHY_IOR_0x04_4  0x8004d704  /* _IOR(0xd7, 0x04, 4) */ /* __ECNT_HOOK */
#define ECNT_PHY_IOR_0x07_4  0x8004d707  /* _IOR(0xd7, 0x07, 4) */ /* FUN_0003fa50 */

/* EPON commands (magic 0xd8) - 0 ioctls */

/* GPON commands (magic 0xd9) - 97 ioctls */
#define ECNT_GPON_IOW_0x23_1  0x4001d923  /* _IOW(0xd9, 0x23, 1) */
#define ECNT_GPON_IOW_0x24_1  0x4001d924  /* _IOW(0xd9, 0x24, 1) */
#define ECNT_GPON_IOW_0x25_1  0x4001d925  /* _IOW(0xd9, 0x25, 1) */ /* gpon_dvt_eqd_adjustment */
#define ECNT_GPON_IOW_0x35_1  0x4001d935  /* _IOW(0xd9, 0x35, 1) */ /* gponDevSetInternalDelayFineTune */
#define ECNT_GPON_IOW_0x0C_2  0x4002d90c  /* _IOW(0xd9, 0x0c, 2) */ /* gponDevSetIdleGemThreshold */
#define ECNT_GPON_IOW_0x11_2  0x4002d911  /* _IOW(0xd9, 0x11, 2) */ /* gponDevSetDBABlockSize */
#define ECNT_GPON_IOW_0x30_2  0x4002d930  /* _IOW(0xd9, 0x30, 2) */ /* gponDevClearGemPortCounter */
#define ECNT_GPON_IOW_0x34_2  0x4002d934  /* _IOW(0xd9, 0x34, 2) */ /* gponDevSetResponseTime */
#define ECNT_GPON_IOW_0x46_2  0x4002d946  /* _IOW(0xd9, 0x46, 2) */ /* gponDevSetDbaSlightModifyTotal */
#define ECNT_GPON_IOW_0x47_2  0x4002d947  /* _IOW(0xd9, 0x47, 2) */ /* gponDevClearGemPortCounter */
#define ECNT_GPON_IOW_0x48_2  0x4002d948  /* _IOW(0xd9, 0x48, 2) */ /* gponDevSetDbaSlightModifyYellow */
#define ECNT_GPON_IOW_0x01_4  0x4004d901  /* _IOW(0xd9, 0x01, 4) */
#define ECNT_GPON_IOW_0x02_4  0x4004d902  /* _IOW(0xd9, 0x02, 4) */ /* gponDevSetDBABlockSize */
#define ECNT_GPON_IOW_0x03_4  0x4004d903  /* _IOW(0xd9, 0x03, 4) */
#define ECNT_GPON_IOW_0x04_4  0x4004d904  /* _IOW(0xd9, 0x04, 4) */ /* gpon_act_change_gpon_state */
#define ECNT_GPON_IOW_0x05_4  0x4004d905  /* _IOW(0xd9, 0x05, 4) */
#define ECNT_GPON_IOW_0x06_4  0x4004d906  /* _IOW(0xd9, 0x06, 4) */
#define ECNT_GPON_IOW_0x07_4  0x4004d907  /* _IOW(0xd9, 0x07, 4) */
#define ECNT_GPON_IOW_0x12_4  0x4004d912  /* _IOW(0xd9, 0x12, 4) */
#define ECNT_GPON_IOW_0x13_4  0x4004d913  /* _IOW(0xd9, 0x13, 4) */
#define ECNT_GPON_IOW_0x15_4  0x4004d915  /* _IOW(0xd9, 0x15, 4) */
#define ECNT_GPON_IOW_0x16_4  0x4004d916  /* _IOW(0xd9, 0x16, 4) */
#define ECNT_GPON_IOW_0x20_4  0x4004d920  /* _IOW(0xd9, 0x20, 4) */
#define ECNT_GPON_IOW_0x33_4  0x4004d933  /* _IOW(0xd9, 0x33, 4) */ /* gponDevSetCounterType */
#define ECNT_GPON_IOW_0x36_4  0x4004d936  /* _IOW(0xd9, 0x36, 4) */
#define ECNT_GPON_IOW_0x37_4  0x4004d937  /* _IOW(0xd9, 0x37, 4) */
#define ECNT_GPON_IOW_0x38_4  0x4004d938  /* _IOW(0xd9, 0x38, 4) */ /* gponDevSetKeySwithTime */
#define ECNT_GPON_IOW_0x39_4  0x4004d939  /* _IOW(0xd9, 0x39, 4) */
#define ECNT_GPON_IOW_0x3A_4  0x4004d93a  /* _IOW(0xd9, 0x3a, 4) */ /* gponDevClearHwCounter */
#define ECNT_GPON_IOW_0x3B_4  0x4004d93b  /* _IOW(0xd9, 0x3b, 4) */ /* gponDevSetDyingGaspNum */
#define ECNT_GPON_IOW_0x3C_4  0x4004d93c  /* _IOW(0xd9, 0x3c, 4) */
#define ECNT_GPON_IOW_0x3D_4  0x4004d93d  /* _IOW(0xd9, 0x3d, 4) */
#define ECNT_GPON_IOW_0x3E_4  0x4004d93e  /* _IOW(0xd9, 0x3e, 4) */ /* gponDevSetFilterExtBurstLengthPLOAM */
#define ECNT_GPON_IOW_0x3F_4  0x4004d93f  /* _IOW(0xd9, 0x3f, 4) */ /* gponDevSetFilterUpstreamOverheadPLOAM */
#define ECNT_GPON_IOW_0x40_4  0x4004d940  /* _IOW(0xd9, 0x40, 4) */
#define ECNT_GPON_IOW_0x41_4  0x4004d941  /* _IOW(0xd9, 0x41, 4) */ /* gponDevSetDbaBackdoor */
#define ECNT_GPON_IOW_0x42_4  0x4004d942  /* _IOW(0xd9, 0x42, 4) */ /* gponDevSetDbaBackdoorTotal */
#define ECNT_GPON_IOW_0x43_4  0x4004d943  /* _IOW(0xd9, 0x43, 4) */
#define ECNT_GPON_IOW_0x44_4  0x4004d944  /* _IOW(0xd9, 0x44, 4) */ /* gponDevSetDbaBackdoorYellow */
#define ECNT_GPON_IOW_0x45_4  0x4004d945  /* _IOW(0xd9, 0x45, 4) */ /* gponDevSetDbaSlightModify */
#define ECNT_GPON_IOW_0x49_4  0x4004d949  /* _IOW(0xd9, 0x49, 4) */ /* gponDevSetO3O4PloamCtrl */
#define ECNT_GPON_IOW_0x4B_4  0x4004d94b  /* _IOW(0xd9, 0x4b, 4) */ /* gpon_dvt_aes_key_switch_by_sw */
#define ECNT_GPON_IOW_0x4C_4  0x4004d94c  /* _IOW(0xd9, 0x4c, 4) */ /* gpon_dvt_sw_reset */
#define ECNT_GPON_IOW_0x4D_4  0x4004d94d  /* _IOW(0xd9, 0x4d, 4) */ /* gponDevSetDbaSlightModify */
#define ECNT_GPON_IOW_0x4E_4  0x4004d94e  /* _IOW(0xd9, 0x4e, 4) */ /* while */
#define ECNT_GPON_IOW_0x50_4  0x4004d950  /* _IOW(0xd9, 0x50, 4) */ /* ploam_send_sleep_request_msg */
#define ECNT_GPON_IOW_0x52_4  0x4004d952  /* _IOW(0xd9, 0x52, 4) */ /* ploam_send_dying_gasp */
#define ECNT_GPON_IOW_0x53_4  0x4004d953  /* _IOW(0xd9, 0x53, 4) */ /* gpon_dvt_tod */
#define ECNT_GPON_IOW_0x57_4  0x4004d957  /* _IOW(0xd9, 0x57, 4) */
#define ECNT_GPON_IOW_0x5A_4  0x4004d95a  /* _IOW(0xd9, 0x5a, 4) */ /* stop_omci_oam_monitor */
#define ECNT_GPON_IOW_0x60_4  0x4004d960  /* _IOW(0xd9, 0x60, 4) */ /* GET_HIR */
#define ECNT_GPON_IOW_0x62_4  0x4004d962  /* _IOW(0xd9, 0x62, 4) */ /* GET_HIR */
#define ECNT_GPON_IOW_0x64_4  0x4004d964  /* _IOW(0xd9, 0x64, 4) */ /* gponDevSetDbaShiftModify */
#define ECNT_GPON_IOW_0x65_4  0x4004d965  /* _IOW(0xd9, 0x65, 4) */
#define ECNT_GPON_IOW_0x66_4  0x4004d966  /* _IOW(0xd9, 0x66, 4) */
#define ECNT_GPON_IOW_0x67_4  0x4004d967  /* _IOW(0xd9, 0x67, 4) */ /* GET_HIR */
#define ECNT_GPON_IOW_0x6A_4  0x4004d96a  /* _IOW(0xd9, 0x6a, 4) */ /* gponDevSetDyingGaspIntvl */
#define ECNT_GPON_IOW_0x6B_4  0x4004d96b  /* _IOW(0xd9, 0x6b, 4) */
#define ECNT_GPON_IOR_0x08_4  0x8004d908  /* _IOR(0xd9, 0x08, 4) */ /* gponDevDumpCsr */
#define ECNT_GPON_IOR_0x09_4  0x8004d909  /* _IOR(0xd9, 0x09, 4) */ /* gponDevGetIntMask */
#define ECNT_GPON_IOR_0x0A_4  0x8004d90a  /* _IOR(0xd9, 0x0a, 4) */ /* gponDevDumpGemInfo */
#define ECNT_GPON_IOR_0x0B_4  0x8004d90b  /* _IOR(0xd9, 0x0b, 4) */
#define ECNT_GPON_IOR_0x0D_4  0x8004d90d  /* _IOR(0xd9, 0x0d, 4) */
#define ECNT_GPON_IOR_0x10_4  0x8004d910  /* _IOR(0xd9, 0x10, 4) */ /* memset */
#define ECNT_GPON_IOR_0x11_4  0x8004d911  /* _IOR(0xd9, 0x11, 4) */ /* gponDevDumpTcontInfo */
#define ECNT_GPON_IOR_0x14_4  0x8004d914  /* _IOR(0xd9, 0x14, 4) */
#define ECNT_GPON_IOR_0x15_4  0x8004d915  /* _IOR(0xd9, 0x15, 4) */
#define ECNT_GPON_IOR_0x17_4  0x8004d917  /* _IOR(0xd9, 0x17, 4) */
#define ECNT_GPON_IOR_0x20_4  0x8004d920  /* _IOR(0xd9, 0x20, 4) */
#define ECNT_GPON_IOR_0x21_4  0x8004d921  /* _IOR(0xd9, 0x21, 4) */
#define ECNT_GPON_IOR_0x23_4  0x8004d923  /* _IOR(0xd9, 0x23, 4) */
#define ECNT_GPON_IOR_0x30_4  0x8004d930  /* _IOR(0xd9, 0x30, 4) */
#define ECNT_GPON_IOR_0x31_4  0x8004d931  /* _IOR(0xd9, 0x31, 4) */
#define ECNT_GPON_IOR_0x32_4  0x8004d932  /* _IOR(0xd9, 0x32, 4) */ /* gponDevDumpGemInfo */
#define ECNT_GPON_IOR_0x33_4  0x8004d933  /* _IOR(0xd9, 0x33, 4) */ /* gponDevGetCounterType */
#define ECNT_GPON_IOR_0x34_4  0x8004d934  /* _IOR(0xd9, 0x34, 4) */ /* gponDevGetResponseTime */
#define ECNT_GPON_IOR_0x35_4  0x8004d935  /* _IOR(0xd9, 0x35, 4) */ /* gponDevGetSuperframe */
#define ECNT_GPON_IOR_0x36_4  0x8004d936  /* _IOR(0xd9, 0x36, 4) */
#define ECNT_GPON_IOR_0x39_4  0x8004d939  /* _IOR(0xd9, 0x39, 4) */
#define ECNT_GPON_IOR_0x3A_4  0x8004d93a  /* _IOR(0xd9, 0x3a, 4) */ /* gponDevGetResponseTime */
#define ECNT_GPON_IOR_0x3B_4  0x8004d93b  /* _IOR(0xd9, 0x3b, 4) */ /* gponDevGetDyingGaspNum */
#define ECNT_GPON_IOR_0x3C_4  0x8004d93c  /* _IOR(0xd9, 0x3c, 4) */
#define ECNT_GPON_IOR_0x3D_4  0x8004d93d  /* _IOR(0xd9, 0x3d, 4) */ /* gponDevGetDyingGaspMode */
#define ECNT_GPON_IOR_0x3E_4  0x8004d93e  /* _IOR(0xd9, 0x3e, 4) */ /* gponDevGetFilterExtBurstLengthPLOAM */
#define ECNT_GPON_IOR_0x3F_4  0x8004d93f  /* _IOR(0xd9, 0x3f, 4) */ /* gponDevGetFilterUpstreamOverheadPLOAM */
#define ECNT_GPON_IOR_0x40_4  0x8004d940  /* _IOR(0xd9, 0x40, 4) */
#define ECNT_GPON_IOR_0x41_4  0x8004d941  /* _IOR(0xd9, 0x41, 4) */
#define ECNT_GPON_IOR_0x45_4  0x8004d945  /* _IOR(0xd9, 0x45, 4) */
#define ECNT_GPON_IOR_0x49_4  0x8004d949  /* _IOR(0xd9, 0x49, 4) */ /* gponDevGetO3O4PloamCtrl */
#define ECNT_GPON_IOR_0x4A_4  0x8004d94a  /* _IOR(0xd9, 0x4a, 4) */ /* gponDevGetTxSyncOffset */
#define ECNT_GPON_IOR_0x54_4  0x8004d954  /* _IOR(0xd9, 0x54, 4) */
#define ECNT_GPON_IOR_0x55_4  0x8004d955  /* _IOR(0xd9, 0x55, 4) */
#define ECNT_GPON_IOR_0x61_4  0x8004d961  /* _IOR(0xd9, 0x61, 4) */ /* GET_HIR */
#define ECNT_GPON_IOR_0x63_4  0x8004d963  /* _IOR(0xd9, 0x63, 4) */ /* GET_HIR */
#define ECNT_GPON_IOR_0x6A_4  0x8004d96a  /* _IOR(0xd9, 0x6a, 4) */ /* gponDevGetDyingGaspIntvl */
#define ECNT_GPON_IOR_0x6C_4  0x8004d96c  /* _IOR(0xd9, 0x6c, 4) */
#define ECNT_GPON_IOR_0x6D_4  0x8004d96d  /* _IOR(0xd9, 0x6d, 4) */

/* IF commands (magic 0xda) - 25 ioctls */
#define ECNT_IF_IOW_0x2B_1  0x4001da2b  /* _IOW(0xda, 0x2b, 1) */ /* xmcs_set_rogue_state */
#define ECNT_IF_IOW_0x50_2  0x4002da50  /* _IOW(0xda, 0x50, 2) */ /* xmcs_check_allocid_exist */
#define ECNT_IF_IOW_0x01_4  0x4004da01  /* _IOW(0xda, 0x01, 4) */
#define ECNT_IF_IOW_0x03_4  0x4004da03  /* _IOW(0xda, 0x03, 4) */
#define ECNT_IF_IOW_0x05_4  0x4004da05  /* _IOW(0xda, 0x05, 4) */
#define ECNT_IF_IOW_0x06_4  0x4004da06  /* _IOW(0xda, 0x06, 4) */
#define ECNT_IF_IOW_0x08_4  0x4004da08  /* _IOW(0xda, 0x08, 4) */
#define ECNT_IF_IOW_0x0A_4  0x4004da0a  /* _IOW(0xda, 0x0a, 4) */
#define ECNT_IF_IOW_0x0B_4  0x4004da0b  /* _IOW(0xda, 0x0b, 4) */
#define ECNT_IF_IOW_0x0C_4  0x4004da0c  /* _IOW(0xda, 0x0c, 4) */
#define ECNT_IF_IOW_0x20_4  0x4004da20  /* _IOW(0xda, 0x20, 4) */ /* FUN_0003b7b4 */
#define ECNT_IF_IOW_0x21_4  0x4004da21  /* _IOW(0xda, 0x21, 4) */ /* xmcs_set_link_detection */
#define ECNT_IF_IOW_0x24_4  0x4004da24  /* _IOW(0xda, 0x24, 4) */ /* xmcs_set_wan_cnt_stats */
#define ECNT_IF_IOW_0x25_4  0x4004da25  /* _IOW(0xda, 0x25, 4) */
#define ECNT_IF_IOW_0x29_4  0x4004da29  /* _IOW(0xda, 0x29, 4) */
#define ECNT_IF_IOW_0x42_4  0x4004da42  /* _IOW(0xda, 0x42, 4) */
#define ECNT_IF_IOW_0x43_4  0x4004da43  /* _IOW(0xda, 0x43, 4) */
#define ECNT_IF_IOW_0x45_4  0x4004da45  /* _IOW(0xda, 0x45, 4) */
#define ECNT_IF_IOW_0x47_4  0x4004da47  /* _IOW(0xda, 0x47, 4) */
#define ECNT_IF_IOW_0x4A_4  0x4004da4a  /* _IOW(0xda, 0x4a, 4) */
#define ECNT_IF_IOW_0x4B_4  0x4004da4b  /* _IOW(0xda, 0x4b, 4) */ /* xmcs_remove_tcont_info */
#define ECNT_IF_IOW_0x4F_4  0x4004da4f  /* _IOW(0xda, 0x4f, 4) */ /* gpon_stop_silence */
#define ECNT_IF_IOW_0x81_4  0x4004da81  /* _IOW(0xda, 0x81, 4) */
#define ECNT_IF_IOW_0x83_4  0x4004da83  /* _IOW(0xda, 0x83, 4) */
#define ECNT_IF_IOW_0x84_4  0x4004da84  /* _IOW(0xda, 0x84, 4) */

/* FDET commands (magic 0xdb) - 4 ioctls */
#define ECNT_FDET_IOW_0x03_4  0x4004db03  /* _IOW(0xdb, 0x03, 4) */
#define ECNT_FDET_IOR_0x01_4  0x8004db01  /* _IOR(0xdb, 0x01, 4) */ /* FUN_0003f324 */
#define ECNT_FDET_IOR_0x02_4  0x8004db02  /* _IOR(0xdb, 0x02, 4) */
#define ECNT_FDET_IOR_0x03_4  0x8004db03  /* _IOR(0xdb, 0x03, 4) */ /* _raw_spin_lock_irqsave */

#endif /* _ECNT_PON_IOCTL_H_ */

```