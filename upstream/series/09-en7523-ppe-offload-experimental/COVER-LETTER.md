# Series 09 — Experimental EN7523 PPE host offload (not for submission yet)

`950-40` brings up the EN7523 PPE without an NPU and programs LAN→GPON FOE
entries with the GEM port and T-CONT taken from the OMCI service table.

It stays out of upstream submission until:

1. it has been validated on GW040-NS hardware;
2. the GPON/OMCI stack it depends on (Series 08) is accepted.

The one part that is independently reusable is the `TB_CFG` entry-size fix:
64-byte entries need BIT(3)=0. It can be split out once it is confirmed on
hardware.

See [docs/en7523-hw-acceleration.md](../../../docs/en7523-hw-acceleration.md).
