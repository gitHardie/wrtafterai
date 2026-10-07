#!/bin/bash
# ============================================================
# WrtAfterAI DIY Part 2（下载后、编译前）
#
# 原则（25.12 现代化基座）:
#   - 发行版信息由 .config.seed 的 CONFIG_VERSION_* 原生生成，不再 sed openwrt_release
#   - 主机名/时区/NTP/主题默认值由 wrtafterai-settings 包的 zzz-default-settings 首启设置
#   - 本脚本只做必须发生在构建期的系统级修改（config_generate 默认值）
# ============================================================

set -e

# 1) 默认 LAN IP（preinit 与首启用）：192.168.1.1 -> 192.168.31.100
CONFIG_GENERATE="package/base-files/files/bin/config_generate"
if [ -f "$CONFIG_GENERATE" ]; then
    sed -i 's/192\.168\.1\.1/192.168.31.100/g' "$CONFIG_GENERATE"
    echo "[OK] 默认 IP = 192.168.31.100"
else
    echo "[WARN] 未找到 config_generate，跳过 IP 修改"
fi

# 2) 默认主题如需构建期固化（默认关闭，由 zzz-default-settings 首启设置）
# sed -i 's/+luci-theme-bootstrap/+luci-theme-glass/g' feeds/luci/collections/luci/Makefile

# 3) 删除冲突包（按需）
# rm -rf feeds/packages/net/{xray-core,v2ray-core,v2ray-plugin}

echo "DIY Part 2 completed"
