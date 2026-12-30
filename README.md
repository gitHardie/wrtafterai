# WrtAfterAI

AI 路由统一网关：一台放在网络出口的设备，管住网络、Token 与远程入口，并让本地 Agent 在授权边界内参与管理。x86/64 固件，开箱即用。

> 主页 https://wrt.afterai.tech ｜ 在线使用说明 https://wrt.afterai.tech/docs/ ｜ 插件仓库 [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package)

## 从这里开始

| 如果你想 | 那么请看 |
| --- | --- |
| **下载镜像直接用** | [主要功能](#主要功能) · [首次刷机与更新](#首次刷机与更新) · [在线使用说明](https://wrt.afterai.tech/docs/) |
| **自己编译 / 定制** | [自己编译](#自己编译) · [源码结构](#源码结构) · [插件仓库](#插件仓库) |

## 主要功能

- **路由底座**：x86/64 固件，LuCI 管理界面，IPv6、防火墙、DDNS 与常用网络工具齐备。
- **AI 网关**：「服务 → AI 网关」一页式向导，独立数据分区、密钥与统一 Base URL，失败自动回滚。
- **网络调度**：「网络 → 网络调度」动态流量走向图 + 全链路回溯审计，看得懂流量从哪台设备、经哪条路径、从哪个出口出去；「流量调度」页可直接设置 CAKE 全局整形与按 IP 临时 / 长期限速，配套 AI 诊断。
- **MCP 控制面**：`wrtafterai-mcp` 提供 55 个工具（35 只读 / 20 受控写），让本地 Agent 查状态、排查问题、在授权范围内做常用管理；写操作干跑预览、二次确认、配置备份与审计。
- **远程访问**：Tailscale 官方组合，可配置为出口节点与子网路由。
- **内容中心**：LuCI「WrtAfterAI」下「关于 / AI 工具 / 版本与更新」，随时关注固件更新和最新动态。
- **开箱即用**：默认地址、主机名、主题、时区与首启分区在首次启动时自动完成。

## 界面一览

| | |
| --- | --- |
| ![登录页](https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/assets/screenshots/01-login.webp)<br>**登录页** | ![AI 网关完成态](https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/assets/screenshots/02-aigw-ready.webp)<br>**AI 网关** · 一页式向导完成 |
| ![Tailscale](https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/assets/screenshots/03-vpn-tailscale.webp)<br>**远程访问** | ![网络调度](https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/assets/screenshots/04-network-netsched.webp)<br>**网络调度** · 实时流量路径与连接事件流 |

10 秒看完一页部署网关：

![AI 网关部署过程](https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/assets/screenshots/05-aigw-deploy.gif)

## 首次刷机与更新

**设备要求**：x86/64 + UEFI（Legacy BIOS 用非 EFI 镜像），≥2 核 / ≥1 GB 内存 / ≥8 GB 启动盘 / ≥2 网口。开启 AI 网关或跑容器需另有 ≥64 GB 独立分区或第二块盘。

**首次刷机**：

1. 到 [GitHub Releases](https://github.com/gitHardie/wrtafterai/releases) 取 `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`（Legacy BIOS 取非 `-efi` 版本）。
2. 解压后用 dd 或 balenaEtcher 写入启动盘，上电。
3. 浏览器打开 `http://192.168.31.100`，用户名 `root`，出厂密码 `afterai`——**首次登录立即修改**。
4. 在「系统 → 管理权」改密码，在「网络 → 接口」确认 LAN / WAN；首次启动会自动建立 `/mnt/data` 数据分区。

**更新固件**：LuCI「系统 → 备份/升级」用 sysupgrade 升级，保留配置即可。跨度大的版本建议不保留配置，并强制刷新浏览器缓存（Ctrl+Shift+R），避免旧界面残留。

详细步骤与常见问题见 [下载与首次上手](https://wrt.afterai.tech/docs/02-getting-started.md)。

## 自己编译

标准 OpenWrt 源码树，不需要额外脚本：

```bash
git clone https://github.com/gitHardie/wrtafterai.git
cd wrtafterai
./scripts/feeds update -a
./scripts/feeds install -a
make menuconfig
make -j$(nproc)
```

- 仓库已内建完整 `.config`，默认选中 WrtAfterAI 全部组件；`make menuconfig` 里按需增删即可，改完重新 `make`。
- 产物在 `bin/targets/x86/64/`，主镜像为 `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`。
- 编译环境：Linux（WSL 也可，需从 `PATH` 移除 Windows 目录），安装常规构建依赖（`build-essential flex bison gawk gettext libncurses-dev python3` 等），以普通用户执行，工作路径不含空格与中文。首次编译需下载工具链与源码包，耗时较长；后续增量编译直接 `make`。

### 源码结构

| 位置 | 作用 |
| --- | --- |
| `files/` | 覆盖层：Hub 运行时、默认 IP / 主机名 / banner、首启数据分区与本地 DNS 守卫 |
| `package/wrtafterai/wrtafterai-settings` | 随源码树原生扫描的固件设置包 |
| `.config` | 完整默认编译配置，`make menuconfig` 直接可改 |
| `feeds.conf.default` | 标准 feeds，末尾追加 WrtAfterAI 插件 feed |

> 源码基线为 25.12（每两周同步上游）；产品层全部通过上述目录内建，不与上游高频改动文件冲突。

### 同步上游

```bash
git remote add upstream https://github.com/immortalwrt/immortalwrt.git
git fetch upstream openwrt-25.12
git merge upstream/openwrt-25.12
./scripts/feeds update -a && ./scripts/feeds install -a
make defconfig && make
```

merge 而非 rebase，避免改写已发布的公共历史；所有产品改动集中在隔离目录，上游更新通常零冲突。

## 插件仓库

以下四个自有项目放在 [插件仓库](https://github.com/gitHardie/wrtafterai-package)，彼此独立，可单独选用或升级：

| 包 | 版本 | 作用 |
| --- | --- | --- |
| `luci-app-wrtafterai-netsched` | 0.2.4 | 「网络 → 网络调度」流量面板、全链路回溯审计与流量调度（全局 CAKE 整形 + 按 IP 限流） |
| `luci-app-wrtafterai-aigw` | 0.1.18 | 「服务 → AI 网关」一页式部署向导 |
| `wrtafterai-mcp` | 0.3.0 | MCP 服务与多平台通用 Skill 包（55 工具） |
| `luci-theme-wrtafterai` | 0.3.7 | Quiet Intelligence 可选 LuCI 主题 |

## 许可

独立发行版名称，源码开放，遵循 GPL-2.0-only 及组件原始许可证，不使用上游官方 logo。
