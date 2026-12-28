# SPDX-License-Identifier: GPL-3.0-or-later
# So entra na imagem com VPN. Os programas vem dos feeds do OpenWrt; aqui fica o ajuste inicial.
include $(TOPDIR)/rules.mk

PKG_NAME:=mifi-vpn
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-3.0-or-later

include $(INCLUDE_DIR)/package.mk

define Package/mifi-vpn
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=VPN
  TITLE:=WireGuard e Tailscale, desligados ate o dono configurar
  PKGARCH:=all
  DEPENDS:=+luci-proto-wireguard +luci-app-tailscale-community
endef

define Build/Prepare
endef

define Build/Compile
endef

define Package/mifi-vpn/install
	$(INSTALL_DIR) $(1)/etc/uci-defaults $(1)/lib/upgrade/keep.d
	$(INSTALL_BIN) ./raiz/etc/uci-defaults/90-mifi-vpn $(1)/etc/uci-defaults/
	$(INSTALL_DATA) ./raiz/lib/upgrade/keep.d/mifi-vpn $(1)/lib/upgrade/keep.d/
endef

$(eval $(call BuildPackage,mifi-vpn))
