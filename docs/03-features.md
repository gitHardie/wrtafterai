# 03 主要功能

## 功能地图

| 能力 | 说明 | 在哪里用 |
| --- | --- | --- |
| 路由底座 | ImmortalWrt 25.12、原生 apk、IPv6、防火墙、完整网络配置、DDNS 脚本 | 「网络」菜单 |
| 界面主题 | Quiet Intelligence 主题，明暗双套、高密度数据布局；另有 Glass 可选 | 「系统 → 系统 → 语言与界面」 |
| 内容中心 | WrtAfterAI Hub 三页，内容在线更新、离线回退 | LuCI 菜单「WrtAfterAI」 |
| AI 控制面 | `wrtafterai-mcp`：48 个工具（31 只读 / 17 受控写），令牌授权 + 审计 | 「系统 → 管理权 → MCP 授权」 |
| AI 网关 | 「服务 → AI 网关」一页式向导：独立数据分区、LAN 端口、密钥、New API 容器与统一 Base URL，失败自动回滚 | 「服务 → AI 网关」 |
| 远程访问 | Tailscale 官方组合，出口节点 + 子网路由 | 「服务 → Tailscale」 |
| 容器与监控 | Docker / Dockerman、Netdata | 对应服务菜单 |
| 硬盘管理 | Disk Man、SMART、分区与文件系统工具、USB/PCI 工具 | 「系统 → Disk Man」等 |
| 网络诊断 | ethtool、iperf3、mtr、vnstat、iftop、nload、bmon、nmap、arp-scan、lsof、sysstat | SSH 命令行 / 对应 LuCI 页 |
| 日志与系统 | logrotate、rsyslog、htop | SSH 命令行 |

## 内置软件清单

这些由 `tools/wrtafterai.conf` 的包清单决定，编译时统一展开到 `.config.seed`，自定义时可增删（见 [04 自定义编译](04-custom-build.md)）。

| 类别 | 包 |
| --- | --- |
| 容器 / 服务 | `docker`、`dockerd`、`luci-app-dockerman`、`luci-app-wrtafterai-aigw` |
| 监控 / 服务 | `luci-app-netdata`、`luci-app-vlmcsd` |
| AI 网关 | 「服务 → AI 网关」一页式向导：独立数据分区、LAN 端口、密钥、New API 容器与统一 Base URL，失败自动回滚 | 「服务 → AI 网关」 |
| 远程访问 | `tailscale`、`luci-app-tailscale-community` |
| MCP 接入 | `wrtafterai-mcp`、`cloudflared`、`nlbwmon` |
| 硬盘管理 | `luci-app-diskman`、`hdparm`、`smartmontools`、`parted`、`e2fsprogs`、`f2fs-tools`、`dosfstools`、`ntfs-3g`、`exfatprogs`、`usbutils`、`pciutils` |
| 网络工具 | `ip-full`、`ipv6helper`、`ddns-scripts`、`ddns-scripts-aliyun`、`ethtool`、`iperf3`、`mtr`、`vnstat`、`iftop`、`nload`、`bmon`、`nmap`、`arp-scan`、`lsof`、`sysstat` |
| 日志 / 系统 | `logrotate`、`rsyslog`、`htop` |

**按需安装**：SoftEtherVPN 保留在插件仓库的 feed 里但**不默认安装**，需要时 `apk add luci-app-softethervpn`。插件仓库还同步治理了一批第三方插件，可自行挑选安装。

## 自有独立项目

固件的自建能力分散在两处，都是独立的小项目，可单独选用或升级：

| 项目 | 位置 | 作用 |
| --- | --- | --- |
| `luci-theme-wrtafterai` | [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package) | 可选 LuCI 主题（当前 0.3.7），见 [05 主题与界面](05-theme.md) |
| `luci-app-wrtafterai-aigw` | [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package) | 「服务 → AI 网关」一页式部署向导（0.1.18），独立数据分区 + watchdog 回滚 |
| `wrtafterai-mcp` | [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package) | MCP 服务与多平台通用 Skill 包（0.2.0），见 [07 MCP 与 Skill](07-mcp-skill.md) |
| `wrtafterai-settings` | [wrtafterai](https://github.com/gitHardie/wrtafterai) `package/wrtafterai/` | 首启默认配置包（主机名、时区、NTP、默认主题、SSH 范围） |
| WrtAfterAI Hub | [wrtafterai](https://github.com/gitHardie/wrtafterai) `files/` 覆盖层 | 三页内容中心，编译期直接内置，不是可卸载包 |

后续新增的自有插件包也会列在插件仓库里。

## 边界

- 只支持 `x86/64` generic
- 不默认安装 SoftEtherVPN
- Docker 是**编译期依赖**，AI 网关向导与 MCP 都不会在运行时 `apk add` 安装它；裁剪掉 Docker 后向导只给出提示
- AI 网关只监听 LAN、不放行 WAN；上游模型 API Key 在 New API 后台管理，固件不代存
- MCP 不提供 shell、任意 UCI 写入、重启、格式化或软件包增删；写操作需二次确认并自动备份
- 默认不预置任何 MCP 密钥
- 不在公开文案里宣传具体第三方代理类插件
