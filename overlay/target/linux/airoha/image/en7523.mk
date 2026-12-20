# SPDX-License-Identifier: GPL-2.0-only
define Target/Description
	Build firmware images for Airoha EN7523 ARM based boards.
endef

define Device/airoha_en7523-evb
  DEVICE_VENDOR := Airoha
  DEVICE_MODEL := EN7523 Evaluation Board
  DEVICE_DTS := en7523-evb
endef
TARGET_DEVICES += airoha_en7523-evb

# ---------------------------------------------------------------------------
# VNPT iGate GW040-NS -- GPON ONU / AX3000 Wi-Fi 6 on Airoha EN7523
#
# Full-featured build: UART console, 128 MiB SPI-NAND dual-slot A/B map
# (slot B tclinux_slave = 30 MiB), internal MT7530 4x GbE DSA switch,
# MT7916 DBDC Wi-Fi 6 (reservearea EEPROM @ 0x4c000), 5 LEDs + 2 buttons,
# EN7571 BoB @ I2C 0x70 (reservearea cal @ 0x140477), GPIO 16 active-high
# TX-disable, full native EN7523 GPON/OMCI stack + LuCI OMCI.
#
# Stock U-Boot (mtd0.bin, G040E500000003) boot requirements verified by
# disassembly:
#   1. 256-byte HDR2 header at partition offset 0x0 (imgread skips +0x100;
#      TFTP recovery verifies FIT SHA-1 + HDR2 inverted CRC32).
#   2. FIT subimage names MUST be fdt@1, kernel@1, filesystem@1, conf@1.
#   3. SquashFS follows at 128 KiB eraseblock boundary; mtdsplit_fit locates
#      the FIT via openwrt,fit-offset = <0x100> and splits kernel/rootfs/overlay.
# ---------------------------------------------------------------------------
define Build/vnpt-gw040ns-fit
	python3 -c 'import os,sys,subprocess; k,dtb,out=sys.argv[1:4]; d=out+".dummyfs"; open(d,"wb").write(b"\x00\x00\x00\x00"); its=out+".its"; open(its,"w").write(f"""/dts-v1/;\n/ {{\n\tdescription = "OpenWrt VNPT GW040-NS FIT";\n\t#address-cells = <1>;\n\timages {{\n\t\tfdt@1 {{\n\t\t\tdescription = "VNPT GW040-NS Device Tree";\n\t\t\tdata = /incbin/("{dtb}");\n\t\t\ttype = "flat_dt";\n\t\t\tarch = "arm";\n\t\t\tcompression = "none";\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t\tkernel@1 {{\n\t\t\tdescription = "OpenWrt Linux Kernel";\n\t\t\tdata = /incbin/("{k}");\n\t\t\ttype = "kernel";\n\t\t\tarch = "arm";\n\t\t\tos = "linux";\n\t\t\tcompression = "lzma";\n\t\t\tload = <$(KERNEL_LOADADDR)>;\n\t\t\tentry = <$(KERNEL_LOADADDR)>;\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t\tfilesystem@1 {{\n\t\t\tdescription = "OpenWrt RootFS Marker";\n\t\t\tdata = /incbin/("{d}");\n\t\t\ttype = "filesystem";\n\t\t\tarch = "arm";\n\t\t\tos = "linux";\n\t\t\tcompression = "none";\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t}};\n\tconfigurations {{\n\t\tdefault = "conf@1";\n\t\tconf@1 {{\n\t\t\tdescription = "OpenWrt GW040-NS";\n\t\t\tfdt = "fdt@1";\n\t\t\tkernel = "kernel@1";\n\t\t\tfilesystem = "filesystem@1";\n\t\t}};\n\t}};\n}};\n"""); subprocess.check_call(["$(STAGING_DIR_HOST)/bin/mkimage","-f",its,out+".new"]); os.replace(out+".new",out); os.remove(d); os.remove(its)' $@ $(KDIR)/image-$(firstword $(DEVICE_DTS)).dtb $@
endef

define Build/vnpt-hdr2-prefix
	python3 -c 'import sys; open(sys.argv[1],"wb").write(b"HDR2"+b"\x00"*252)' $@.hdr2
	cat $@.hdr2 $@ > $@.new
	mv $@.new $@
	rm -f $@.hdr2
endef

define Build/vnpt-hdr2-finalize
	python3 -c 'import struct,sys,zlib; p=sys.argv[1]; d=bytearray(open(p,"rb").read()); assert d[:4]==b"HDR2"; body=bytes(d[0x100:]); crc=(~zlib.crc32(body))&0xffffffff; hdr=bytearray(0x100); struct.pack_into("<4sIII",hdr,0,b"HDR2",0x100,len(d),crc); hdr[0x10:0x1f]=b"G040E5VN0T0203\n"; hdr[0x30:0x40]=b"000_010_000_000\n"; d[:0x100]=hdr; open(p,"wb").write(d)' $@
endef

define Build/vnpt-gw040ns-fit-ramboot
	$(call Image/BuildDTB,../dts/en7523-vnpt-gw040ns-ramboot.dts,$(KDIR)/image-en7523-vnpt-gw040ns-ramboot.dtb)
	python3 -c 'import os,sys,subprocess; k,dtb,out=sys.argv[1:4]; d=out+".dummyfs"; open(d,"wb").write(b"\x00\x00\x00\x00"); its=out+".its"; open(its,"w").write(f"""/dts-v1/;\n/ {{\n\tdescription = "OpenWrt VNPT GW040-NS Safe RAM-Boot FIT (All MTD Read-Only)";\n\t#address-cells = <1>;\n\timages {{\n\t\tfdt@1 {{\n\t\t\tdescription = "VNPT GW040-NS RAM-Boot Device Tree (All MTD Read-Only)";\n\t\t\tdata = /incbin/("{dtb}");\n\t\t\ttype = "flat_dt";\n\t\t\tarch = "arm";\n\t\t\tcompression = "none";\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t\tkernel@1 {{\n\t\t\tdescription = "OpenWrt Linux Kernel (Safe RAM-Boot)";\n\t\t\tdata = /incbin/("{k}");\n\t\t\ttype = "kernel";\n\t\t\tarch = "arm";\n\t\t\tos = "linux";\n\t\t\tcompression = "lzma";\n\t\t\tload = <$(KERNEL_LOADADDR)>;\n\t\t\tentry = <$(KERNEL_LOADADDR)>;\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t\tfilesystem@1 {{\n\t\t\tdescription = "OpenWrt RootFS Marker";\n\t\t\tdata = /incbin/("{d}");\n\t\t\ttype = "filesystem";\n\t\t\tarch = "arm";\n\t\t\tos = "linux";\n\t\t\tcompression = "none";\n\t\t\thash@1 {{ algo = "sha1"; }};\n\t\t}};\n\t}};\n\tconfigurations {{\n\t\tdefault = "conf@1";\n\t\tconf@1 {{\n\t\t\tdescription = "OpenWrt GW040-NS RAM-Boot";\n\t\t\tfdt = "fdt@1";\n\t\t\tkernel = "kernel@1";\n\t\t\tfilesystem = "filesystem@1";\n\t\t}};\n\t}};\n}};\n"""); subprocess.check_call(["$(STAGING_DIR_HOST)/bin/mkimage","-f",its,out+".new"]); os.replace(out+".new",out); os.remove(d); os.remove(its)' $@ $(KDIR)/image-en7523-vnpt-gw040ns-ramboot.dtb $@
endef

define Device/vnpt_gw040-ns
  DEVICE_VENDOR := VNPT
  DEVICE_MODEL := iGate GW040-NS
  DEVICE_DTS := en7523-vnpt-gw040ns
  SUPPORTED_DEVICES += vnpt,gw040-ns
  IMAGE_SIZE := 30720k
  KERNEL = kernel-bin | lzma | vnpt-gw040ns-fit
  KERNEL_INITRAMFS = kernel-bin | lzma | vnpt-gw040ns-fit-ramboot
  IMAGE/sysupgrade.bin := append-kernel | vnpt-hdr2-prefix | pad-to 128k | \
	append-rootfs | pad-rootfs | vnpt-hdr2-finalize | append-metadata
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7915-firmware kmod-mt7916-firmware \
	kmod-gpio-button-hotplug kmod-leds-gpio
endef
TARGET_DEVICES += vnpt_gw040-ns
