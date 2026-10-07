#
# WrtAfterAI About Page - LuCI module Makefile
#

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-wrtafterai
PKG_VERSION:=1.0.0
PKG_RELEASE:=1

PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=AfterAI

LUCI_TITLE:=WrtAfterAI About Page
LUCI_DESCRIPTION:=WrtAfterAI firmware information and about page for LuCI
LUCI_DEPENDS:=+luci-base +luci-compat
LUCI_PKGARCH:=all

include $(TOPDIR)/feeds/luci/luci.mk

define Package/$(PKG_NAME)/install
	# Controller
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) ./luasrc/controller/wrtafterai.lua $(1)/usr/lib/lua/luci/controller/

	# View template
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/view/wrtafterai
	$(INSTALL_DATA) ./luasrc/view/wrtafterai/about.htm $(1)/usr/lib/lua/luci/view/wrtafterai/

	# Static resources
	$(INSTALL_DIR) $(1)/www/luci-static/wrtafterai
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/about.css $(1)/www/luci-static/wrtafterai/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/about.js $(1)/www/luci-static/wrtafterai/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/logo.svg $(1)/www/luci-static/wrtafterai/

	# Local data files (fallback)
	$(INSTALL_DIR) $(1)/www/luci-static/wrtafterai/data
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/announcement.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/quick-links.json $(1)/www/luci-static/wrtafterai/data/
	$(INSTALL_DATA) ./htdocs/luci-static/wrtafterai/data/changelog.json $(1)/www/luci-static/wrtafterai/data/

	# i18n
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/i18n
endef

$(eval $(call BuildPackage,$(PKG_NAME)))
