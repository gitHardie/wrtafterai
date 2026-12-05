#!/bin/bash
# ============================================================
# WrtAfterAI DIY Part 2（下载后、编译前）
#
# 原则（25.12 现代化基座）:
#   - 发行版信息由 .config.seed 的 CONFIG_VERSION_* 原生生成，不再 sed openwrt_release
#   - 默认 LAN IP 属于产品基线，唯一定义源是 tools/wrtafterai.conf 的 LAN_IP
#   - 主机名/时区/NTP/主题默认值由 wrtafterai-settings 包的 zzz-default-settings 首启设置
#   - 本脚本只做必须发生在构建期的系统级修改（config_generate 默认值）
# ============================================================

set -e

# ---- 设计定义唯一源 ------------------------------------------------
# LAN_IP 只允许在 tools/wrtafterai.conf 中定义一次（见 docs/01）。
# 本脚本被 build-local.sh（cd $BUILD_ROOT）与 CI build.yml（cd openwrt）
# 调用，故按「脚本自身所在仓库」定位 conf，不依赖调用时的工作目录。
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$SCRIPT_DIR/tools/wrtafterai.conf"
[ -f "$CONF" ] || { echo "[FAIL] 未找到设计定义 $CONF"; exit 1; }
# shellcheck source=/dev/null
source "$CONF"
: "${LAN_IP:?LAN_IP 未在 $CONF 中定义}"

# 1) 默认 LAN IP（preinit 与首启 config_generate）
#    上游写法：lan) ipad=${ipaddr:-"192.168.1.1"} ;;
#    只替换 ipad 默认值中的字面量 IP；动态表达式 192.168.$((...)).1 不动。
CONFIG_GENERATE="package/base-files/files/bin/config_generate"
if [ -f "$CONFIG_GENERATE" ]; then
    sed -i -E "s/(ipad=\\\$\{ipaddr:-\"?)[0-9]{1,3}(\.[0-9]{1,3}){3}(\"?\})/\1${LAN_IP}\3/" "$CONFIG_GENERATE"
    # 兜底：个别上游版本把默认值直接写成裸 192.168.1.1
    sed -i "s/192\.168\.1\.1/${LAN_IP}/g" "$CONFIG_GENERATE"
    # 校验：注入失败必须让编译失败，绝不出厂一个默认 IP 不对的固件
    if grep -qF "ipad=\${ipaddr:-\"${LAN_IP}\"}" "$CONFIG_GENERATE"; then
        echo "[OK] 默认 IP = ${LAN_IP}（来源 tools/wrtafterai.conf）"
    else
        echo "[FAIL] 默认 IP 注入未生效，期望 ${LAN_IP}："
        grep -n "ipad=" "$CONFIG_GENERATE" || true
        exit 1
    fi
else
    echo "[FAIL] 未找到 config_generate，无法注入设计定义 LAN_IP"
    exit 1
fi

# 2) 默认主题如需构建期固化（默认关闭，由 zzz-default-settings 首启设置）
# sed -i 's/+luci-theme-bootstrap/+luci-theme-glass/g' feeds/luci/collections/luci/Makefile

# 3) 删除冲突包（按需）
# rm -rf feeds/packages/net/{xray-core,v2ray-core,v2ray-plugin}

echo "DIY Part 2 completed"
