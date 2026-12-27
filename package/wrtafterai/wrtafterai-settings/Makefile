#
# wrtafterai-settings — WrtAfterAI 首启默认配置包
# 机制: 安装 zzz-default-settings 到 /etc/uci-defaults/，首启最后执行（zz 排序兜底）
# 参考: ImmortalWrt package/emortal/default-settings 的规范化做法
#

include $(TOPDIR)/rules.mk

PKG_NAME:=wrtafterai-settings
PKG_VERSION:=1.0.6
PKG_RELEASE:=1

PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=AfterAI

PKGARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/wrtafterai-settings
  SECTION:=base
  CATEGORY:=Base system
  TITLE:=WrtAfterAI default settings
  DEPENDS:=
endef

define Package/wrtafterai-settings/description
  WrtAfterAI firmware first-boot defaults:
  hostname, timezone, NTP, default theme, SSH LAN-only baseline, default password and first-boot data partition.
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef

define Build/Compile
	true
endef

define Package/wrtafterai-settings/install
	$(INSTALL_DIR) $(1)/etc/uci-defaults $(1)/etc/init.d $(1)/etc/rc.d $(1)/usr/libexec/wrtafterai
	$(INSTALL_BIN) ./files/zzz-default-settings $(1)/etc/uci-defaults/zzz-default-settings
	$(INSTALL_BIN) ./files/firstboot-data.sh $(1)/usr/libexec/wrtafterai/firstboot-data.sh
	$(INSTALL_BIN) ./files/dns-guard.sh $(1)/usr/libexec/wrtafterai/dns-guard.sh
	$(INSTALL_BIN) ./files/wrtafterai-data.init $(1)/etc/init.d/wrtafterai-data
	$(INSTALL_BIN) ./files/wrtafterai-dns.init $(1)/etc/init.d/wrtafterai-dns
	ln -sf ../init.d/wrtafterai-data $(1)/etc/rc.d/S18wrtafterai-data
	ln -sf ../init.d/wrtafterai-dns $(1)/etc/rc.d/S20wrtafterai-dns
endef

$(eval $(call BuildPackage,wrtafterai-settings))
