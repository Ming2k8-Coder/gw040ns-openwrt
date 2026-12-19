# SPDX-License-Identifier: GPL-2.0-only

OTHER_MENU:=Other modules


define KernelPackage/pwm-airoha
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Airoha AN7581 and AN7583 PWM
  DEPENDS:=@TARGET_airoha_an7581||TARGET_airoha_an7583
  KCONFIG:= \
        CONFIG_PWM=y \
        CONFIG_PWM_AIROHA=y \
        CONFIG_PWM_SYSFS=y
  FILES:= \
        $(LINUX_DIR)/drivers/pwm/pwm-airoha.ko
  AUTOLOAD:=$(call AutoProbe,pwm-airoha)
endef

define KernelPackage/pwm-airoha/description
 Kernel module to use the PWM channel on Airoha SoC
endef

$(eval $(call KernelPackage,pwm-airoha))


# ---------------------------------------------------------------------------
# Econet vGP-42X6V1 (EN7523) -- kmod package for the SoC I2C controller
#
# OpenWrt does NOT auto-generate a kmod package for every kernel symbol set to
# =m: only symbols declared in package/kernel/linux/modules/*.mk (or in a
# target's modules.mk, as here) become a kmod-* package.  Without the block
# below, CONFIG_I2C_MT7621=m only produces i2c-mt7621.ko inside the kernel tree
# and no package installs it into the rootfs -- the same trap as
# CONFIG_PACKAGE_*=m, and the build still reports success.  Checked 2026-10-08:
# tmp/.config-package.in listed kmod-pwm-airoha (from this file) but not
# kmod-i2c-mt7621, and the rootfs held only i2c-core.ko + i2c-dev.ko.
#
# Select it with CONFIG_PACKAGE_kmod-i2c-mt7621=y (scripts/packages.append).
# kmod-i2c-core ships both i2c-core.ko and i2c-dev.ko, which is what provides
# /dev/i2c-N for i2cdetect.
# ---------------------------------------------------------------------------

define KernelPackage/i2c-mt7621
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Airoha EN7523 SoC I2C controller
  DEPENDS:=+kmod-i2c-core
  KCONFIG:=CONFIG_I2C_MT7621
  FILES:=$(LINUX_DIR)/drivers/i2c/busses/i2c-mt7621.ko
  AUTOLOAD:=$(call AutoProbe,i2c-mt7621)
endef

define KernelPackage/i2c-mt7621/description
 I2C controller driver for the Airoha EN7523 SoC (MT7621-compatible block).
 Needs patch 930-52 for the "airoha,en7523-i2c" compatible string.
endef

$(eval $(call KernelPackage,i2c-mt7621))

# ---------------------------------------------------------------------------
# Optical frontend (M3 step 2): kmod packages for the framework + EN7571 driver
#
# airoha_lddla.ko bundles airoha_lddla_core.o with en7571_{main,ddmi,txrx,adcloop}.o
# (see drivers/net/optical/airoha/Makefile in the overlay) and registers itself
# with the optical frontend framework.  It does not depend on xPON or airoha_eth,
# so it can be brought up on its own -- which is why M3 step 2 comes before the
# MAC and PCS work of step 3.
# optical_frontend.ko also contains hwmon.c, because OPTICAL_FRONTEND_HWMON is a
# bool, so that package needs +kmod-hwmon-core.
# ---------------------------------------------------------------------------

define KernelPackage/optical-frontend
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Generic optical frontend core (xPON optics)
  DEPENDS:=+kmod-hwmon-core
  KCONFIG:=CONFIG_OPTICAL_FRONTEND
  FILES:=$(LINUX_DIR)/drivers/net/optical/optical_frontend.ko
  AUTOLOAD:=$(call AutoProbe,optical_frontend)
endef

define KernelPackage/optical-frontend/description
 Generic provider/consumer framework for soldered optical frontends (laser-diode
 drivers, limiting amplifiers, APD controllers) used by PON ports. The source
 comes from the project overlay target/linux/airoha/files/drivers/net/optical/,
 hooked in by patches 930-53 (Kconfig) and 930-54 (Makefile).
endef

$(eval $(call KernelPackage,optical-frontend))

define KernelPackage/airoha-lddla
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Airoha EN757x xPON optical frontend (LDDLA) driver
  DEPENDS:=+kmod-optical-frontend +kmod-i2c-core
  KCONFIG:=CONFIG_AIROHA_LDDLA_PHY
  FILES:=$(LINUX_DIR)/drivers/net/optical/airoha/airoha_lddla.ko
  AUTOLOAD:=$(call AutoProbe,airoha_lddla)
endef

define KernelPackage/airoha-lddla/description
 Airoha EN7571 laser-diode driver / limiting amplifier as a provider of the
 optical frontend framework. It loads the board BOB calibration from an nvmem
 cell named "calibration", or from the firmware file named by the firmware-name
 property (default airoha/en7571_bob.bin) when no such cell exists.
endef

$(eval $(call KernelPackage,airoha-lddla))

# ---------------------------------------------------------------------------
# Route A xPON stack (M5+, 2026-10-11): five kmod packages for the modules
# added by patches 930-55..60 + 940-01..06.
#
# OpenWrt generates a kmod-* package only for symbols declared in a KernelPackage
# block; without these, the CONFIG_*=m symbols compile the .ko files but no
# package installs them into the rootfs -- the same trap documented for
# kmod-i2c-mt7621 in 0005.  DEPENDS values below were read from the modinfo of
# the actually built modules, not guessed.
# ---------------------------------------------------------------------------

define KernelPackage/xpon
  SUBMENU:=$(OTHER_MENU)
  TITLE:=xPON subsystem core (sysfs/genl/LED)
  KCONFIG:=CONFIG_XPON
  FILES:=$(LINUX_DIR)/net/xpon/xpon.ko
  AUTOLOAD:=$(call AutoProbe,xpon)
endef

define KernelPackage/xpon/description
 Core of the in-kernel xPON subsystem: device model plus the sysfs and
 generic-netlink interfaces that LuCI reads (/sys/class/xpon/*).
endef

$(eval $(call KernelPackage,xpon))

define KernelPackage/xpon-omci
  SUBMENU:=$(OTHER_MENU)
  TITLE:=xPON OMCI agent (G.988 ME stack)
  DEPENDS:=+kmod-xpon
  KCONFIG:=CONFIG_XPON_OMCI
  FILES:=$(LINUX_DIR)/net/xpon/omci/omci.ko
  AUTOLOAD:=$(call AutoProbe,omci)
endef

define KernelPackage/xpon-omci/description
 OMCI (ITU-T G.988) management stack for xPON: managed-entity database,
 profiles, identity and the OMCI generic-netlink family used by
 omci-agent/luci-app-omci.
endef

$(eval $(call KernelPackage,xpon-omci))

define KernelPackage/xpon-oam
  SUBMENU:=$(OTHER_MENU)
  TITLE:=xPON IEEE 802.3ah OAM (EPON)
  DEPENDS:=+kmod-xpon
  KCONFIG:=CONFIG_XPON_OAM
  FILES:=$(LINUX_DIR)/net/xpon/oam/xpon-oam.ko
  AUTOLOAD:=$(call AutoProbe,xpon-oam)
endef

define KernelPackage/xpon-oam/description
 IEEE 802.3ah (EFM) OAM for the EPON mode of the xPON subsystem.  Needs patch
 930-60: the community branch ships no MODULE_LICENSE in net/xpon/oam/*, so
 without it a modular build fails at modpost.
endef

$(eval $(call KernelPackage,xpon-oam))

define KernelPackage/phy-airoha-xpon
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Airoha EN7523 xPON PHY (GPON/EPON SERDES)
  KCONFIG:=CONFIG_PHY_AIROHA_XPON
  FILES:=$(LINUX_DIR)/drivers/phy/airoha/phy-airoha-xpon.ko
  AUTOLOAD:=$(call AutoProbe,phy-airoha-xpon)
endef

define KernelPackage/phy-airoha-xpon/description
 PHY driver for the EN7523 PON SERDES: GPON overhead/bit-delay/BIP, TX
 calibration and link state.  Exposes the airoha_xpon_phy_* symbols consumed
 by the airoha-xpon MAC driver.
endef

$(eval $(call KernelPackage,phy-airoha-xpon))

define KernelPackage/airoha-xpon
  SUBMENU:=$(OTHER_MENU)
  TITLE:=Airoha EN7523 xPON MAC (GPON/EPON + PLOAM + OMCI)
  DEPENDS:=+kmod-xpon +kmod-xpon-omci +kmod-xpon-oam +kmod-phy-airoha-xpon +kmod-optical-frontend
  KCONFIG:=CONFIG_AIROHA_XPON_V1
  FILES:=$(LINUX_DIR)/drivers/net/ethernet/airoha/airoha-xpon.ko
  AUTOLOAD:=$(call AutoProbe,airoha-xpon)
endef

define KernelPackage/airoha-xpon/description
 EN7523 xPON MAC driver: GPON/EPON state machines, PLOAM, GEM/T-CONT service
 table and the GPON OMCI transport.  Requires the route-A hooks in airoha_eth
 (patches 940-01..05); it probes from a device-tree node, so it stays idle
 until a PON node exists.
endef

$(eval $(call KernelPackage,airoha-xpon))
