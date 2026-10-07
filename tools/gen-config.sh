#!/bin/bash
# ============================================================
# gen-config.sh — 从 tools/wrtafterai.conf 生成构建配置三件套
#
# 生成:
#   1. .config.seed
#   2. files/etc/banner
#   3. package/wrtafterai/default-settings/files/zzz-default-settings
#
# 用法:
#   bash tools/gen-config.sh            # 写入仓库（就地更新）
#   bash tools/gen-config.sh --check    # 只校验仓库文件与 conf 一致（CI 用）
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONF="$SCRIPT_DIR/wrtafterai.conf"

MODE="write"
[ "${1:-}" = "--check" ] && MODE="check"

# shellcheck source=/dev/null
source "$CONF"

# ---- 必填校验 ----
for var in DIST_NAME DISPLAY_NAME GITHUB_USER BASE_BRANCH LAN_IP HOSTNAME DOMAIN; do
    [ -n "${!var:-}" ] || { echo "错误: $var 未配置 ($CONF)"; exit 1; }
done

SEED="$REPO_ROOT/.config.seed"
BANNER="$REPO_ROOT/files/etc/banner"
ZZZ="$REPO_ROOT/package/wrtafterai/default-settings/files/zzz-default-settings"

# ---------- 生成 .config.seed ----------
read -r -d '' SEED_TMPL <<EOF || true
# ============================================================
# WrtAfterAI OpenWrt 编译配置（.config.seed）
# 本文件由 tools/gen-config.sh 依据 tools/wrtafterai.conf 生成，勿手改
# 基座: ImmortalWrt ${BASE_BRANCH}（apk 原生包管理）
# ============================================================

# ---------- 目标平台 ----------
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_x86_64_DEVICE_generic=y

# ---------- 文件系统与分区 ----------
CONFIG_TARGET_ROOTFS_SQUASHFS=y
CONFIG_TARGET_ROOTFS_EXT4FS=n
CONFIG_TARGET_KERNEL_PARTSIZE=${KERNEL_PARTSIZE}
CONFIG_TARGET_ROOTFS_PARTSIZE=${ROOTFS_PARTSIZE}

# ---------- GRUB ----------
CONFIG_GRUB_IMAGES=y
CONFIG_GRUB_EFI_IMAGES=y
CONFIG_GRUB_TITLE="${DISPLAY_NAME}"
CONFIG_GRUB_BOOTOPTS="quiet"

# ---------- 初始化与发行版信息 ----------
CONFIG_TARGET_PREINIT_IP="${LAN_IP}"
CONFIG_VERSION_DIST="${DIST_NAME}"
CONFIG_VERSION_MANUFACTURER="${MANUFACTURER}"
CONFIG_VERSION_PRODUCT="${DISPLAY_NAME}"
CONFIG_VERSION_HOME="https://${DOMAIN}"
CONFIG_VERSION_REPO="${VERSION_REPO}"
CONFIG_VERSION_BUG_URL="https://github.com/${GITHUB_USER}/${DIST_NAME}/issues"

# ---------- 包管理（25.12 原生 apk） ----------
CONFIG_USE_APK=y

# ---------- WrtAfterAI 自有包 ----------
CONFIG_PACKAGE_wrtafterai-settings=y
CONFIG_PACKAGE_luci-app-wrtafterai=y

# ---------- 插件（wrtafterai-package feed，与 SYNC_LIST 对应） ----------
CONFIG_PACKAGE_docker=y
CONFIG_PACKAGE_dockerd=y
CONFIG_PACKAGE_luci-app-dockerman=y
CONFIG_PACKAGE_luci-app-openclash=y
CONFIG_PACKAGE_luci-app-netdata=y
CONFIG_PACKAGE_luci-app-softethervpn=y
CONFIG_PACKAGE_luci-app-vlmcsd=y

# ---------- 主题与兼容层 ----------
CONFIG_PACKAGE_luci-theme-glass=y
CONFIG_PACKAGE_luci-compat=y

# ---------- MCP 智能体接入（wrtafterai-mcp，跑在路由器本体） ----------
CONFIG_PACKAGE_wrtafterai-mcp=y
CONFIG_PACKAGE_cloudflared=y
CONFIG_PACKAGE_nlbwmon=y

# ---------- 基础网络工具 ----------
CONFIG_PACKAGE_ip-full=y
CONFIG_PACKAGE_ipv6helper=y
CONFIG_PACKAGE_ddns-scripts=y
CONFIG_PACKAGE_ddns-scripts-aliyun=y
EOF

# ---------- 生成 banner ----------
read -r -d '' BANNER_TMPL <<EOF || true
============================================================
  ${DISPLAY_NAME} - AI-powered Home Router Firmware
  https://${DOMAIN}
  Based on ImmortalWrt (OpenWrt)  |  Package Manager: apk
 ------------------------------------------------------------
  %D %V %C
============================================================
EOF

# ---------- 生成 zzz-default-settings ----------
NTP_BLOCK=$(for n in $NTP_SERVERS; do printf "\tadd_list system.ntp.server='%s'\n" "$n"; done)

read -r -d '' ZZZ_TMPL <<EOF || true
#!/bin/sh
# WrtAfterAI 首启默认配置（由 tools/gen-config.sh 生成，勿手改）

uci -q batch <<-UCIEOF
	set system.@system[0].hostname='${HOSTNAME}'
	set system.@system[0].timezone='${TIMEZONE}'
	set system.@system[0].zonename='${ZONENAME}'
	delete system.ntp.server
${NTP_BLOCK}
UCIEOF
uci commit system

uci -q batch <<-UCIEOF
	set luci.main.mediaurlbase='${THEME_MEDIAURL}'
UCIEOF
uci commit luci

uci -q batch <<-UCIEOF
	set dropbear.@dropbear[0].Interface='lan'
UCIEOF
uci commit dropbear

logger -t ${DIST_NAME} "${DISPLAY_NAME} initialized (ImmortalWrt base, apk native)"
exit 0
EOF

gen_one() { # $1=目标 $2=模板
    local dest="$1" tmp
    tmp=$(mktemp)
    printf '%s' "$2" > "$tmp"
    # heredoc 生成的 zzz 需保留执行位
    if [ "$MODE" = "check" ]; then
        if diff -q "$tmp" "$dest" >/dev/null 2>&1; then
            echo "  [OK] $dest"
        else
            echo "  [漂移] $dest 与 conf 不一致（运行 bash tools/gen-config.sh 同步）"
            FAIL=1
        fi
    else
        mkdir -p "$(dirname "$dest")"
        cp "$tmp" "$dest"
        [ "$(basename "$dest")" = "zzz-default-settings" ] && chmod +x "$dest"
        echo "  [生成] $dest"
    fi
    rm -f "$tmp"
}

FAIL=0
echo "WrtAfterAI 配置生成 [$MODE]"
echo "配置源: $CONF"
echo
gen_one "$SEED" "$SEED_TMPL"
gen_one "$BANNER" "$BANNER_TMPL"
gen_one "$ZZZ" "$ZZZ_TMPL"
echo

if [ "$MODE" = "check" ]; then
    if [ "$FAIL" -eq 0 ]; then
        echo "✅ 仓库配置与 conf 一致"
        exit 0
    else
        echo "❌ 检测到配置漂移"
        exit 1
    fi
fi
echo "完成"
