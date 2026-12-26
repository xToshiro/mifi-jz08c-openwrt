# SPDX-License-Identifier: GPL-3.0-or-later
include $(TOPDIR)/rules.mk

PKG_NAME:=mifi-jz08c
PKG_VERSION:=1.1.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-3.0-or-later Apache-2.0 GPL-2.0-only
PKG_BUILD_DEPENDS:=luci-base/host

include $(INCLUDE_DIR)/package.mk

define Package/mifi-jz08c
  SECTION:=luci
  CATEGORY:=LuCI
  TITLE:=Interface, LEDs e registro de sinal da MiFi JZ08C V40
  URL:=https://github.com/xToshiro/mifi-jz08c-openwrt
  PKGARCH:=all
  DEPENDS:=+luci-theme-bootstrap +luci-app-battery +msm89xx-scripts +ucode +ucode-mod-fs
endef

define Build/Prepare
endef

define Build/Compile
	po2lmo ./po/traducao-bateria.po $(PKG_BUILD_DIR)/battery.pt-br.lmo
endef

define Package/mifi-jz08c/install
	$(CP) ./raiz/. $(1)/
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/i18n
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/battery.pt-br.lmo $(1)/usr/lib/lua/luci/i18n/
	find $(1) -type d -exec chmod 755 {} +
	find $(1) -type f -exec chmod 644 {} +
	chmod 755 $(1)/usr/sbin/* $(1)/etc/init.d/* $(1)/etc/uci-defaults/*
	$(SED) 's/@VERSAO@/$(PKG_VERSION)/' $(1)/www/luci-static/resources/view/mifi/sobre.js
endef

$(eval $(call BuildPackage,mifi-jz08c))
