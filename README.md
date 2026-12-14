# WrtAfterAI

AI 路由统一网关：一台放在网络出口的设备，同时管住网络、Token 与远程入口，并让本地 Agent 有边界地参与管理。基座 **ImmortalWrt 25.12**（OpenWrt 25.12 生态，**apk 原生包管理**，opkg 已被上游移除）。

> 主页: https://wrt.afterai.tech ｜ 插件仓库: [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package)
> wrtafterai, based on ImmortalWrt (OpenWrt). GPLv2, 源码开放。

## 为什么做这个

上游 ImmortalWrt 是很好的路由底座，但拿到通用 ROM 后还要自己挑插件、装远程访问、调界面、找工具排查问题，也很难在另一台机器上原样复现。WrtAfterAI 把这一段整理成一份开箱即用的固件：稳定的路由底座、远程访问、运维工具集、统一内容中心与可被本地 Agent 调用的管理接口，一起编译进同一个系统。

主定位是 **AI 路由统一网关**（网络控制面 + 远程访问入口 + AI 调用控制面 + Agent 读写接口）。它面向两类人：**下载镜像直接用**，或**改一个配置文件定制编译自己的版本**。所有默认配置都落在仓库里，谁都能照着重新编译出同样的结果；主题、插件、内容中心彼此独立，不锁死选择。设计理念与完整说明见[官网文档](https://wrt.afterai.tech/docs/)。

## 特性

- ImmortalWrt 25.12 基座，现代化 ucode/LuCI 栈，无 opkg 时代遗留
- 全 apk 包管理，自有 feed 审计流水线（同步 → 自动修复 → 审计门禁 → 编译测试）
- 集成 Docker、Netdata、VLMCSD 与 WrtAfterAI 主题；「服务 → AI 网关」一页式向导（New API + 独立数据分区 + watchdog 回滚）；硬盘/网络/日志工具齐备（SoftEtherVPN 可选安装）
- `wrtafterai-settings` 首启配置包 + `tools/wrtafterai.conf` 清单驱动配置（单一配置源）
- attendedsysupgrade 就绪（25.12 默认内置）
- 默认 LAN IP `192.168.31.100`，SSH 仅 LAN 监听

## 界面一览

| | |
| --- | --- |
| ![登录页](assets/screenshots/01-login.webp)<br>**登录页** · 品牌主题与 Quiet Intelligence 视觉 | ![AI 网关完成态](assets/screenshots/02-aigw-ready.webp)<br>**AI 网关** · 一页式向导完成态，交付统一 Base URL |
| ![Tailscale](assets/screenshots/03-vpn-tailscale.webp)<br>**远程访问** · Tailscale 出口节点与节点列表 | ![AI 工具](assets/screenshots/04-mcp-token.webp)<br>**Hub AI 工具** · MCP 接入与配套 Skill 下载入口 |

10 秒看完一页部署网关：

![AI 网关部署过程](assets/screenshots/05-aigw-deploy.gif)

## 系统要求

只支持 `x86/64` generic，主镜像 `squashfs-combined-efi` 需要 UEFI；数值为按实机基线推算的建议值，未在低配设备逐一实测。

| 档位 | 最低配置 | 能做什么 | 做不了什么 |
| --- | --- | --- | --- |
| 基础档 | x86/64 + UEFI、≥2 核、≥1 GB 内存、≥8 GB 启动盘、≥2 网口 | 路由 / WAN / DNS / 防火墙、LuCI 与 Hub 三页、Tailscale 远程访问与出口节点、MCP 工具、运维与诊断工具集 | 不跑容器、不跑 AI 网关 |
| 推荐档（AI 网关） | 4 核、≥4 GB 内存、**另有 ≥64 GB 独立分区或第二块盘** | 上述全部 + Docker + New API 网关、受控令牌 / 配额 / 用量看板、多容器与长期日志 | 不在路由器上跑模型推理 |
| 进阶档 | ≥8 GB 内存、≥128 GB NVMe 独立分区 | 多容器并存、接入局域网内的本地模型端点（Ollama 等部署在别的机器） | 不做 GPU 算力、集群、多租户 |

配套三条：① 镜像是 `squashfs-combined-efi`，需要 UEFI（Legacy BIOS 请用非 EFI 镜像）；② 启动盘建议 ≥8 GB，其中 kernel 256 MB + rootfs 4096 MB，余量给可写 overlay；**固件的 4G 系统分区只给基础系统与 apk 使用，镜像、数据库、日志等数据必须放在独立分区**；③ 只支持 `x86/64` generic，出厂 root 密码 `afterai`，首次登录请立即修改；④ 首启自动把系统盘尾部空闲空间建成 `/mnt/data` 并把 Docker 数据目录指向它。

> 以上数值按 x86/64 实机基线（4 核 / 8 GB / NVMe，overlay 3.9G 已用约 180 MB，Docker 已内置）推算，属**建议值，尚未在低配设备逐一实测**。配置不足时基础路由功能仍可用，只是不适合开启 AI 网关或运行容器。

## 默认配置与首次登录

> 下表是**当前编译参数**的真实值，来源为 `tools/wrtafterai.conf` 单一配置源
> （`.config.seed` / `banner` / `zzz-default-settings` 由 `gen-config.sh` 生成）。

### 访问信息

| 项目 | 默认值 | 说明 |
| --- | --- | --- |
| 管理地址 | `http://192.168.31.100` | LAN IP，首启与 preinit 均为该地址 |
| 主机名 | `wrtafterai` | `/etc/config/system` hostname |
| LuCI 登录 | 用户名 `root`，出厂密码 `afterai` | 首次登录请立即修改 |
| SSH | `ssh root@192.168.31.100`，端口 22 | 仅 LAN 侧监听，密码为出厂 `afterai` |

> ⚠️ **安全提示**：出厂 root 密码为 `afterai`，仅在全新刷机（`shadow` 中密码为空）时写入，
> 升级保留配置时不会覆盖你已改过的密码。首次登录请立即在「系统 → 管理权」修改；
> Hub「首次设置」页会在你仍使用出厂密码时持续提醒。
> 在设置密码前，**不要把设备接到不可信网络**，也不要把 SSH / LuCI 暴露到 WAN。

### 系统与本地化

| 项目 | 默认值 |
| --- | --- |
| 发行版 ID | `wrtafterai`（`DISTRIB_ID`） |
| 发行版描述 | `wrtafterai 26Q4 r0-b1088b5`（`DISTRIB_DESCRIPTION`，季度代号见下） |
| 产品名 / 厂商 | `WrtAfterAI` / `AfterAI`（`CONFIG_VERSION_PRODUCT` / `MANUFACTURER`） |
| 版本代号 | `26Q4` = 2026 年第 4 季度，**按编译日期自动生成**（YYQn），进固件文件名 |
| 时区 | `CST-8` / `Asia/Shanghai` |
| NTP | `ntp1.aliyun.com`、`ntp.tencent.com`、`ntp.ntsc.ac.cn`、`time.apple.com` |
| 默认主题 | `luci-theme-wrtafterai`（`/luci-static/wrtafterai`，Quiet Intelligence）；可选包，见下方「主题与界面」 |
| 首页 | `https://wrt.afterai.tech` |

### 分区与镜像

| 项目 | 默认值 |
| --- | --- |
| 目标平台 | `x86/64` generic（暂不支持其他平台） |
| 内核分区 | 256 MB |
| rootfs 分区 | 4096 MB（4 GB） |
| 文件系统 | squashfs（ext4 关闭） |
| 镜像 | `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`（含 GRUB EFI；OpenWrt 文件名规则会把大写转小写） |
| GRUB 标题 | `WrtAfterAI`，启动参数 `quiet` |
| 包管理 | apk（25.12 原生，opkg 已移除） |

> 版本代号规则：季度代号 YYQn 进文件名（`CONFIG_VERSION_NUMBER` + `VERSION_FILENAMES`），
> 编译日期 YYYYMMDD 用于 CI Release 标签区分同季度多次构建。都在 `tools/wrtafterai.conf` 的
> `VERSION_TAG_MODE=auto` 控制下，跨季度自动切换；如需固定可改 `manual` + `VERSION_TAG_OVERRIDE`。

### 内置插件

| 类别 | 包 |
| --- | --- |
| 自有包 | `wrtafterai-settings`（首启配置）、`luci-app-wrtafterai-aigw`（AI 网关向导）；WrtAfterAI Hub 不是可卸载包，由 `files/` 覆盖层在构建期直接内置 |
| 容器 / 服务 | `docker`、`dockerd`、`luci-app-dockerman` |
| 监控 / 服务 | `luci-app-netdata`、`luci-app-vlmcsd`；SoftEtherVPN 保留在 feed，可按需 `apk add luci-app-softethervpn` |
| 远程访问 | `tailscale` + `luci-app-tailscale-community`（官方组合） |
| MCP 接入 | `wrtafterai-mcp`、`cloudflared`、`nlbwmon` |
| 硬盘管理 | `luci-app-diskman`、`hdparm`、`smartmontools`、`parted`、`e2fsprogs`、`f2fs-tools`、`dosfstools`、`ntfs-3g`、`exfatprogs`、`usbutils`、`pciutils` |
| 网络工具 | `ip-full`、`ipv6helper`、`ddns-scripts`、`ddns-scripts-aliyun`、`ethtool`、`iperf3`、`mtr`、`vnstat`、`iftop`、`nload`、`bmon`、`nmap`、`arp-scan`、`lsof`、`sysstat` |
| 日志 / 系统 | `logrotate`、`rsyslog`、`htop` |

### 远程访问与 MCP 的首次使用

- **Tailscale**：固件内默认关闭。刷机后进 LuCI「服务 → Tailscale」登录 tailnet，
  再勾选 Advertise exit node（外网流量走家里路由器）、填写局域网段实现 subnet router，
  最后到 Tailscale 管理后台批准出口节点。防火墙/NAT 由插件 UI 自动生成。
- **wrtafterai-mcp**：首启监听 `0.0.0.0:8443`（TLS 关闭），域名 `wrt.afterai` 自动解析到 LAN IP，
  审计开启。**默认不预置密钥**；到 LuCI「系统 → 管理权 → MCP 授权」生成后写入 UCI，立即生效，
  刷新即可看到脱敏记录。生成时**默认 write**（可改为 readonly）；48 个工具中 31 个只读、
  17 个受控写（服务/网络/WiFi/租约/转发/DNS/主机名/UCI 白名单/磁盘挂载，全部干跑+二次确认+备份）。
  完整密钥仅在生成时显示一次，可一键复制。同页可下载随固件打包的多平台通用 Skill 包
  （WorkBuddy / Claude Code / Coze / 通用 MCP 客户端，含 SKILL.md、48 个工具清单、配置示例）。
  命令行等价操作为 `wrtafterai-mcp token add/list/revoke`，新增/吊销同样即时生效。
- **WrtAfterAI Hub**：LuCI 菜单「WrtAfterAI」下包含「关于 / AI 工具 / 版本与更新」三个页面，
  共用一套 ucode 模板、数据加载层与菜单结构，由 `files/` 覆盖层在构建期内置，不是可卸载包。
  关于页用一段式产品介绍 + 列表化功能清单，系统信息读 ubus + `/proc`；工具、技能、推荐与更新日志等
  内容走 JSON 动态加载：官网 `wrt.afterai.tech/data/` 主源 → GitHub raw 次选 → 固件内 JSON 回退，
  浏览器缓存 6 小时。要更新内容，改 `gh-pages` 分支的 `data/*.json` 并提交即可，无需重编固件。

## 目录结构

```
├── .config.seed                        # 编译配置（由 tools/gen-config.sh 生成）
├── feeds.conf.default                  # ImmortalWrt 25.12 生态 + 自有 feed
├── diy-part1.sh / diy-part2.sh         # 构建期自定义（仅限 config_generate 级系统修改）
├── files/                              # 构建期覆盖层，直接进 rootfs
│   ├── etc/banner                      # 登录横幅
│   ├── usr/share/ucode/luci/template/  # Hub 共用 ucode 模板（hub.ut）
│   ├── usr/share/luci/menu.d/          # Hub 菜单注册
│   ├── usr/share/rpcd/acl.d/           # Hub rpcd ACL
│   └── www/luci-static/wrtafterai/     # Hub 样式、加载器与 data/*.json 本地回退
├── package/wrtafterai/
│   └── wrtafterai-settings/            # 首启配置包（zzz-default-settings）
├── tools/
│   ├── wrtafterai.conf                 # 配置清单（唯一配置源）
│   └── gen-config.sh                   # 生成/校验 .config.seed + banner + zzz-default-settings
├── scripts/
│   ├── build-local.sh                  # 本地一键编译（src-link 指向两仓库）
│   ├── version.sh                      # 版本号 YY.ww
│   └── update-feeds.sh
└── .github/workflows/build.yml         # 每月 1/15 自动编译 + Release
```

官网与全部设计文档在同仓库的 `gh-pages` 分支（站点根 + `docs/`），采用 Pages 的
Deploy from a branch 发布，不在 `main` 分支内。

## 主题与界面

`luci-theme-wrtafterai` 是[插件仓库](https://github.com/gitHardie/wrtafterai-package)里的独立可选主题包，默认被选中并设为出厂默认主题，但不是捆绑关系：

- 编译开关 `CONFIG_PACKAGE_luci-theme-wrtafterai=y`；从 `THEMES` 里删掉不会让编译失败，Hub 仍正常
- 出厂默认主题由 `tools/wrtafterai.conf` 的 `DEFAULT_THEME` + `DEFAULT_THEME_MEDIAURL` 决定；主题包只注册 `luci.themes.WrtAfterAI`，不抢默认
- 想用 `luci-theme-glass` 或 `luci-theme-bootstrap` 作默认，改这两个值再跑 `gen-config.sh`
- 已装设备可在 LuCI「系统 → 系统 → 语言与界面」随时切换，升级不覆盖选择

WrtAfterAI Hub 自带样式，切换或卸载主题后三页版式不变。详见[官网文档 · 主题与界面](https://wrt.afterai.tech/docs/05-theme.md)。

## 修改配置的正确姿势

所有品牌/网络/分区/NTP/主题配置集中在 `tools/wrtafterai.conf`：

| 想改什么 | 改哪个变量 |
| --- | --- |
| 默认管理 / preinit IP | `LAN_IP` |
| 主机名 | `HOSTNAME` |
| 版本代号 | `VERSION_TAG_MODE` / `VERSION_TAG_OVERRIDE` |
| 内置软件 | `FEED_PLUGINS` / `DISK_TOOLS` / `NET_TOOLS` / `LOG_TOOLS` / `BASE_NET_TOOLS` |
| 主题与默认主题 | `THEMES` / `DEFAULT_THEME` / `DEFAULT_THEME_MEDIAURL` |
| 分区大小 | `KERNEL_PARTSIZE` / `ROOTFS_PARTSIZE` |
| 时区 / NTP | `TIMEZONE` / `ZONENAME` / `NTP_SERVERS` |

改完执行：

```bash
bash tools/gen-config.sh          # 重新生成 .config.seed / banner / zzz-default-settings
bash tools/gen-config.sh --check  # 校验是否漂移（CI 构建前也会自动校验）
```

直接手改 `.config.seed` 会被 CI 的漂移检查拦截。

## 构建

### 本地一键编译（已验证通过）

前提：两个仓库已 clone 到 `~/wrtafterai` 与 `~/wrtafterai-package`，编译依赖已安装。

```bash
cd ~/wrtafterai
bash scripts/build-local.sh                      # 完整编译（首次约 60 分钟）
bash scripts/build-local.sh --skip-download      # 源码已缓存时跳过下载
bash scripts/build-local.sh --skip-feeds         # 增量编译，网络不稳时跳过 feeds 更新
```

脚本会自动：克隆/复用 `~/openwrt` 基座 → src-link 挂两个本地仓库 → 载入 `.config.seed`
→ 校验关键包与 Hub 内置文件（缺一即失败，不出残缺固件）→ 打上游补丁 → 编译 → 列产物清单。

产物：`~/openwrt/bin/targets/x86/64/wrtafterai-<季度代号>-x86-64-generic-squashfs-combined-efi.img.gz`

首次编译需要 `make download -j8` 下齐源码（脚本已包含该步骤）；`--skip-download` 只在源码缓存完整时使用。

### CI

每月 1 / 15 日自动编译，产物发布到 GitHub Releases；也可手动触发 `workflow_dispatch` 并选择 `clean_build` 做全量重编。

## 商标与许可

wrtafterai 是独立发行版名称，基于 ImmortalWrt/OpenWrt 构建；不使用 OpenWrt 官方 logo。构建系统与组件遵循其原始许可证（GPLv2 等），固件源码全部开放。
