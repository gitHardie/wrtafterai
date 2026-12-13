#!/bin/bash
# ============================================================
# gen-config.sh — 从 tools/wrtafterai.conf 生成构建配置三件套
#
# 生成:
#   1. .config.seed
#   2. files/etc/banner
#   3. package/wrtafterai/wrtafterai-settings/files/zzz-default-settings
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
for var in DIST_NAME DISPLAY_NAME GITHUB_USER BASE_BRANCH LAN_IP HOSTNAME DOMAIN DEFAULT_THEME DEFAULT_THEME_MEDIAURL; do
    [ -n "${!var:-}" ] || { echo "错误: $var 未配置 ($CONF)"; exit 1; }
done

# ---- 版本代号：YYQn（按编译日期自动算季度，如 2026-12 → 26Q4）----
# write/check 用同一算法，保证 CI 漂移检查与本地生成一致
calc_version_tag() {
    if [ "${VERSION_TAG_MODE:-auto}" = "manual" ] && [ -n "${VERSION_TAG_OVERRIDE:-}" ]; then
        printf '%s' "$VERSION_TAG_OVERRIDE"
    else
        local yy quarter
        yy=$(date +%y)
        quarter=$(( ($(date +%m) - 1) / 3 + 1 ))
        printf '%sQ%s' "$yy" "$quarter"
    fi
}
VERSION_TAG=$(calc_version_tag)

# ---- 包清单展开（变量在 wrtafterai.conf 中维护）----
pkg_lines() {
    local p
    for p in $1; do
        printf 'CONFIG_PACKAGE_%s=y\n' "$p"
    done
}
FEED_PLUGIN_BLOCK=$(pkg_lines "${FEED_PLUGINS:-}")
DISK_TOOL_BLOCK=$(pkg_lines "${DISK_TOOLS:-}")
NET_TOOL_BLOCK=$(pkg_lines "${NET_TOOLS:-}")
LOG_TOOL_BLOCK=$(pkg_lines "${LOG_TOOLS:-}")
BASE_NET_TOOL_BLOCK=$(pkg_lines "${BASE_NET_TOOLS:-}")
THEME_BLOCK=$(pkg_lines "${THEMES:-}")

# 默认主题必须是真实会编进固件的包，否则 LuCI 会指向不存在的静态资源目录。
# luci-theme-bootstrap 由 luci-base 提供，不需要出现在 THEMES 里。
case " ${THEMES:-} luci-theme-bootstrap " in
    *" ${DEFAULT_THEME} "*) ;;
    *) echo "错误: DEFAULT_THEME=${DEFAULT_THEME} 不在 THEMES 中，也不是 luci-theme-bootstrap ($CONF)"; exit 1 ;;
esac

SEED="$REPO_ROOT/.config.seed"
BANNER="$REPO_ROOT/files/etc/banner"
ZZZ="$REPO_ROOT/package/wrtafterai/wrtafterai-settings/files/zzz-default-settings"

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
# 注意：ImmortalWrt 25.12 中这些符号有依赖链 IMAGEOPT → PREINITOPT/VERSIONOPT，
# 必须全部开启，否则 make defconfig 会静默丢弃，导致仍显示 ImmortalWrt 默认值
CONFIG_IMAGEOPT=y
CONFIG_PREINITOPT=y
CONFIG_TARGET_PREINIT_IP="${LAN_IP}"
CONFIG_VERSIONOPT=y
CONFIG_VERSION_DIST="${DIST_NAME}"
CONFIG_VERSION_MANUFACTURER="${MANUFACTURER}"
CONFIG_VERSION_PRODUCT="${DISPLAY_NAME}"
CONFIG_VERSION_HOME_URL="https://${DOMAIN}"
CONFIG_VERSION_REPO="${VERSION_REPO}"
CONFIG_VERSION_BUG_URL="https://github.com/${GITHUB_USER}/${DIST_NAME}/issues"

# ---------- 版本代号（进文件名，如 wrtafterai-26Q4-x86-64-...）----------
# VERSION_NUMBER 填季度代号；关掉 revision 进文件名，只保留代号
CONFIG_VERSION_NUMBER="${VERSION_TAG}"
CONFIG_VERSION_FILENAMES=y
CONFIG_VERSION_CODE_FILENAMES=n

# ---------- 包管理（25.12 原生 apk） ----------
CONFIG_USE_APK=y

# ---------- WrtAfterAI 自有包 ----------
# Hub（WrtAfterAI 菜单四页）不是独立 apk 包，由 files/ 覆盖层在构建期直接内置：
#   ucode 模板 / menu.d / rpcd ACL / 静态资源与 data/*.json → files/ 对应路径
# 因此这里只保留首启配置包，避免生成可卸载的 luci-app-* 包与 i18n 子包。
CONFIG_PACKAGE_wrtafterai-settings=y

# ---------- 插件（wrtafterai-package feed，与 SYNC_LIST 对应） ----------
# SoftEtherVPN 保留在 feed 供按需安装，不在默认固件中
${FEED_PLUGIN_BLOCK}

# ---------- 主题与兼容层 ----------
${THEME_BLOCK}
CONFIG_PACKAGE_luci-compat=y

# ---------- MCP 智能体接入（wrtafterai-mcp，跑在路由器本体） ----------
CONFIG_PACKAGE_wrtafterai-mcp=y
CONFIG_PACKAGE_cloudflared=y
CONFIG_PACKAGE_nlbwmon=y

# ---------- 远程访问（Tailscale exit node + subnet router） ----------
# 用 ImmortalWrt 官方 tailscale + 官方 luci-app-tailscale-community（无文件冲突）
# 不用 kenzok8 版 luci-app-tailscale：它自带 config/init.d 会与官方包冲突
CONFIG_PACKAGE_tailscale=y
CONFIG_PACKAGE_luci-app-tailscale-community=y

# ---------- 硬盘管理工具 ----------
${DISK_TOOL_BLOCK}

# ---------- 网络工具（基础 + 增强） ----------
${NET_TOOL_BLOCK}

# ---------- 日志与系统工具 ----------
${LOG_TOOL_BLOCK}

# ---------- 上游基础网络能力 ----------
${BASE_NET_TOOL_BLOCK}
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

# 出厂默认 root 密码（仅当当前为空时设置，不覆盖升级后用户改过的密码）
if grep -q '^root::' /etc/shadow 2>/dev/null; then
	if (echo '${ROOT_PASSWORD}'; sleep 1; echo '${ROOT_PASSWORD}') | passwd root >/dev/null 2>&1; then
		# 记录出厂密码 hash：Hub 首启页据此判断用户是否已改密
		awk -F: '\$1=="root"{print \$2}' /etc/shadow > /etc/wrtafterai-default-password.hash 2>/dev/null || true
		logger -t ${DIST_NAME} 'default root password applied (change it on first login)'
	fi
fi

# 首启用系统盘尾部空闲空间自动建立 /mnt/data（幂等，失败不阻断启动）
# 本 uci-default 只在首次启动执行；保留配置刷机不触发，故另有
# /etc/init.d/wrtafterai-data 在每次开机执行同一幂等脚本兜底。
if [ -x /usr/libexec/wrtafterai/firstboot-data.sh ]; then
	/usr/libexec/wrtafterai/firstboot-data.sh || \
		logger -t ${DIST_NAME} 'first-boot data partition setup failed, boot continues'
fi

# LAN DNS 权威域与本地记录：LAN 域用 afterai，把 /afterai/ 声明为本地权威域，
# 并写一条 wrt 记录（wrt / wrt.afterai 都能解析）。记录落在 dnsmasq 的 hosts 层，
# 命中后不会再转发给上游（OpenClash），也就不会变成 fake-ip。
# 每次开机由 /etc/init.d/wrtafterai-dns 幂等重放，覆盖保留配置升级的情况。
if [ -x /usr/libexec/wrtafterai/dns-guard.sh ]; then
	/usr/libexec/wrtafterai/dns-guard.sh || \
		logger -t ${DIST_NAME} 'LAN DNS guard failed, boot continues'
fi

# 默认主题由 tools/wrtafterai.conf 的 DEFAULT_THEME / DEFAULT_THEME_MEDIAURL 决定。
# 主题包只负责注册 luci.themes.AfterAI=${DEFAULT_THEME_MEDIAURL}，不抢默认：
# 这样自定义编译可以用别的主题作默认，也不会在升级时覆盖用户已选的主题。
# 仅当该主题的静态资源确实存在时才设置，避免指向已被裁掉的主题目录。
if [ -d "/www${DEFAULT_THEME_MEDIAURL}" ]; then
	uci -q set luci.main.mediaurlbase='${DEFAULT_THEME_MEDIAURL}'
	uci -q commit luci
else
	logger -t ${DIST_NAME} "default theme not installed: ${DEFAULT_THEME_MEDIAURL}; keep upstream default"
fi

uci -q batch <<-UCIEOF
	set dropbear.@dropbear[0].Interface='lan'
UCIEOF
uci commit dropbear

# Tailscale 远程访问默认配置
# enabled 默认关闭：首次需在 LuCI（服务 → Tailscale）登录后启用
# 防火墙/NAT/出口配置由 luci-app-tailscale-community 的 setup_firewall 在 UI 操作时生成
uci -q batch <<-UCIEOF
	set tailscale.@settings[0].fw_mode='nftables'
	set tailscale.@settings[0].accept_dns='${TS_ACCEPT_DNS}'
UCIEOF
uci commit tailscale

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
