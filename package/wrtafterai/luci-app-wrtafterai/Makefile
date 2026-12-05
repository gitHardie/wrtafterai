#
# WrtAfterAI About Page - LuCI module Makefile
#

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-wrtafterai
PKG_VERSION:=1.1.0
PKG_RELEASE:=1

PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=AfterAI

LUCI_TITLE:=WrtAfterAI Hub
LUCI_DESCRIPTION:=WrtAfterAI firmware information, AI tools, skills and releases
LUCI_DEPENDS:=+luci-base +luci-compat
LUCI_PKGARCH:=all

include $(TOPDIR)/feeds/luci/luci.mk

# 说明：翻译由 luci.mk 依据 po/* 自动生成 luci-i18n-wrtafterai-<lang> 子包，
# 需在 .config.seed 中启用 luci-i18n-wrtafterai-zh-cn 才会打进固件。

define Package/$(PKG_NAME)/install
	# Ucode template（include header/footer，融入 LuCI 统一框架与主题菜单）
	$(INSTALL_DIR) $(1)/usr/share/ucode/luci/template/wrtafterai
	$(INSTALL_DATA) ./ucode/template/wrtafterai/hub.ut $(1)/usr/share/ucode/luci/template/wrtafterai/

	# Menu registration（25.12 menu.d，取代旧 Lua controller）
	$(INSTALL_DIR) $(1)/usr/share/luci/menu.d
	$(INSTALL_DATA) ./root/usr/share/luci/menu.d/luci-app-wrtafterai.json $(1)/usr/share/luci/menu.d/

	# rpcd ACL（menu.d 的 depends.acl 需要此组存在，否则菜单隐藏）
	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/luci-app-wrtafterai.json $(1)/usr/share/rpcd/acl.d/

	# Static resources
	$(INSTALL_DIR) $(1)/www/luci-static/wrtafterai
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/hub.css $(1)/www/luci-static/wrtafterai/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/hub.js $(1)/www/luci-static/wrtafterai/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/logo.svg $(1)/www/luci-static/wrtafterai/

	# Local data files (fallback)
	$(INSTALL_DIR) $(1)/www/luci-static/wrtafterai/data
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/announcement.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/quick-links.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/changelog.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/promotion.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/features.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/tools.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/skills.json $(1)/www/luci-static/wrtafterai/data/
endef

$(eval $(call BuildPackage,$(PKG_NAME)))
