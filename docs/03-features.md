# 03 主要功能

## 功能地图

| 能力 | 说明 | 在哪里用 |
| --- | --- | --- |
| 路由底座 | x86/64 固件、IPv6、防火墙、DDNS、常用网络工具 | 「网络」菜单 |
| 界面主题 | Quiet Intelligence 主题，明暗双套、高密度数据布局 | 「系统 → 语言与界面」 |
| 内容中心 | WrtAfterAI Hub 三页，内容在线更新、离线回退 | LuCI 菜单「WrtAfterAI」 |
| AI 控制面 | `wrtafterai-mcp`：55 个工具（35 只读 / 20 受控写），令牌授权 + 审计 | 「系统 → 管理权 → MCP 授权」 |
| 网络调度 | 动态流量走向图、全链路连接回溯审计（设备 / 域名 / DNS / 分流 / 出口 / 时间段流量）、统计图与初始化向导；「流量调度」页支持 CAKE 全局整形与按 IP 临时 / 长期限速 | 「网络 → 网络调度」 |
| AI 网关 | 「服务 → AI 网关」一页式向导：独立数据分区、密钥、New API 容器与统一 Base URL，失败自动回滚 | 「服务 → AI 网关」 |
| 远程访问 | Tailscale 官方组合，出口节点 + 子网路由 | 「服务 → Tailscale」 |
| 容器与监控 | Docker / Dockerman、Netdata | 对应服务菜单 |
| 硬盘管理 | Disk Man、SMART、分区与文件系统工具 | 「系统 → Disk Man」等 |
| 诊断工具 | ethtool、iperf3、mtr、vnstat、iftop、nmap 等 | SSH 命令行 / 对应 LuCI 页 |

## 自有项目

以下项目由 WrtAfterAI 自己维护，都放在 [插件仓库](https://github.com/gitHardie/wrtafterai-package)，可单独选用或升级（版本唯一源在固件仓 `tools/versions.json`）：

| 项目 | 版本 | 作用 |
| --- | --- | --- |
| `luci-app-wrtafterai-netsched` | 0.2.4 | 「网络 → 网络调度」流量面板、全链路回溯审计与流量调度（全局整形 + 按 IP 限流），见 [08 网络调度](08-network-scheduler.md) |
| `luci-app-wrtafterai-aigw` | 0.1.18 | 「服务 → AI 网关」一页式部署向导，独立分区 + 回滚 |
| `wrtafterai-mcp` | 0.3.0 | MCP 服务与多平台通用 Skill 包，见 [07 MCP 与 Skill](07-mcp-skill.md) |
| `luci-theme-wrtafterai` | 0.3.7 | Quiet Intelligence 可选 LuCI 主题，见 [05 主题与界面](05-theme.md) |

此外还有 `wrtafterai-settings`（首启默认配置）与 WrtAfterAI Hub（三页内容中心），随固件编译内置。插件仓库还同步治理了一批第三方插件，可按需安装，例如 SoftEtherVPN 用 `apk add luci-app-softethervpn`。

## 边界

- 只支持 `x86/64` generic
- AI 网关只监听 LAN、不放行 WAN；模型 API Key 在 New API 后台管理，固件不代存
- MCP 不提供 shell、任意 UCI 写入、重启、格式化或软件包增删；写操作需二次确认并自动备份
- 「流量调度」的两层调控仅作用于真实 WAN 出口：CAKE 全局整形与按 IP 限速；页面直接设置，写前备份、失败回滚、全程审计；上网行为日志只存本地
- 默认不预置任何 MCP 密钥
