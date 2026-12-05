# WrtAfterAI

AI 驱动的家庭智能路由器固件。基座 **ImmortalWrt 25.12**（OpenWrt 25.12 生态，**apk 原生包管理**，opkg 已被上游移除）。

> 主页: https://wrt.afterai.tech ｜ 插件仓库: [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package)
> wrtafterai, based on ImmortalWrt (OpenWrt). GPLv2, 源码开放。

## 特性

- ImmortalWrt 25.12 基座，现代化 ucode/LuCI 栈，无 opkg 时代遗留
- 全 apk 包管理，自有 feed 审计流水线（同步 → 自动修复 → 审计门禁 → 编译测试）
- 集成 Docker、Netdata、VLMCSD 与 WrtAfterAI 主题；硬盘/网络/日志工具齐备（SoftEtherVPN 可选安装）
- `wrtafterai-settings` 首启配置包 + `tools/wrtafterai.conf` 清单驱动配置（单一配置源）
- attendedsysupgrade 就绪（25.12 默认内置）
- 默认 LAN IP `192.168.31.100`，SSH 仅 LAN 监听

## 默认配置与首次登录

> 下表是**当前编译参数**的真实值，来源为 `tools/wrtafterai.conf` 单一配置源
> （`.config.seed` / `banner` / `zzz-default-settings` 由 `gen-config.sh` 生成）。

### 访问信息

| 项目 | 默认值 | 说明 |
| --- | --- | --- |
| 管理地址 | `http://192.168.31.100` | LAN IP，首启与 preinit 均为该地址 |
| 主机名 | `wrtafterai` | `/etc/config/system` hostname |
| LuCI 登录 | 用户名 `root`，**密码为空** | 见下方安全提示 |
| SSH | `ssh root@192.168.31.100`，端口 22 | 仅 LAN 侧监听，RootPasswordAuth=on |

> ⚠️ **安全提示**：ImmortalWrt 25.12 上游默认 root 无密码（`/etc/shadow` 中 `root` 密码字段为空），
> 当前固件**没有设置初始密码**。首次登录请立即在「系统 → 管理权」设置 root 密码；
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
| 默认主题 | `luci-theme-wrtafterai`（`/luci-static/wrtafterai`，Quiet Intelligence） |
| 首页 | `https://wrt.afterai.tech` |
| apk 源 | `https://wrt.afterai.tech/releases/25.12`（规划中，尚未开放） |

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
| 自有包 | `wrtafterai-settings`（首启配置）、`luci-app-wrtafterai`（Hub）、`luci-i18n-wrtafterai-zh-cn`（中文） |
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
  刷新即可看到脱敏记录。生成时**默认 write**（可改为 readonly）；44 个工具中 29 个只读、
  15 个受控写（服务/网络/WiFi/租约/转发/DNS/主机名/UCI 白名单/磁盘挂载，全部干跑+二次确认+备份）。
  完整密钥仅在生成时显示一次，可一键复制。同页可下载随固件打包的多平台通用 Skill 包
  （WorkBuddy / Claude Code / Coze / 通用 MCP 客户端，含 SKILL.md、44 个工具清单、配置示例）。
  命令行等价操作为 `wrtafterai-mcp token add/list/revoke`，新增/吊销同样即时生效。
- **WrtAfterAI Hub**：LuCI 菜单「WrtAfterAI」下包含「关于 / AI 工具 / 技能库 / 版本与更新」四个页面，
  共用一套 ucode 模板、数据加载层与菜单结构。关于页用一段式产品介绍 + 列表化功能清单，系统信息读
  ubus + `/proc`；工具、技能、推荐与更新日志等内容从 GitHub raw 拉取（仓库公开后生效），失败回退
  固件内 JSON，浏览器缓存 6 小时。要更新内容，改仓库 `htdocs/luci-static/wrtafterai/data/*.json` 并提交即可。

## 目录结构

```
├── .config.seed                        # 编译配置（由 tools/gen-config.sh 生成）
├── feeds.conf.default                  # ImmortalWrt 25.12 生态 + 自有 feed
├── diy-part1.sh / diy-part2.sh         # 构建期自定义（仅限 config_generate 级系统修改）
├── files/
│   ├── etc/banner                      # 登录横幅
│   └── etc/apk/                        # （规划中）自有 apk 源与签名公钥
├── package/wrtafterai/
│   ├── wrtafterai-settings/            # wrtafterai-settings 首启配置包（zzz-default-settings）
│   │   └── files/zzz-default-settings  # 主机名/时区/NTP/主题/SSH/Tailscale 首启默认值
│   └── luci-app-wrtafterai/            # WrtAfterAI Hub（关于 / AI 工具 / 技能库 / 版本与更新）
│       ├── ucode/template/.../hub.ut   # 共用 ucode 模板，按菜单路径切换页面
│       ├── root/.../menu.d/            # 四项菜单注册 + rpcd ACL
│       └── htdocs/.../data/*.json      # 动态内容（GitHub raw 主源 + 本地 fallback，6h 缓存）
├── tools/
│   ├── wrtafterai.conf                 # 配置清单（唯一配置源）
│   └── gen-config.sh                   # 生成/校验 .config.seed + banner + zzz-default-settings
├── scripts/
│   ├── build-local.sh                  # 本地一键编译（src-link 指向两仓库）
│   ├── version.sh                      # 版本号 YY.ww
│   └── update-feeds.sh
└── .github/workflows/build.yml         # 每周自动编译 + Release
```

## 修改配置的正确姿势

所有品牌/网络/分区/NTP/主题配置集中在 `tools/wrtafterai.conf`，改完执行：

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
→ 校验 5 个关键包（缺一即失败，不出残缺固件）→ 打上游补丁 → 编译 → 列产物清单。

产物：`~/openwrt/bin/targets/x86/64/wrtafterai-25.12-...-squashfs-combined-efi.img.gz`

首次编译的三个坑（脚本已处理）：

1. 必须先 `make download -j8` 下齐源码，不能跳（否则镜像 403/404 导致失败）
2. 上游 rust 1.96.0 CI 制品 404 → `diy-part1.sh` 改为源码编译 LLVM
3. feed 名只能用下划线（`wrtafterai_local`），连字符会被 OpenWrt feeds 解析器拒绝

### CI

每周一自动编译，产物发布到 GitHub Releases（`vYY.ww`）。仓库公开后启用。

## 自有 apk feed（规划中）

25.12 路由器端包管理为 apk，自有源 = 仓库服务器 + 签名密钥：

1. 签名密钥：`openssl genrsa -out wrtafterai.pem 2048`；公钥放固件 `files/etc/apk/keys/wrtafterai.pub`，私钥存 CI secrets 与 feed 服务器
2. feed 源地址：`https://wrt.afterai.tech/releases/25.12`（写入 `CONFIG_VERSION_REPO`）
3. 路由器端自定义源：`/etc/apk/repositories.d/customfeeds.list`
4. 参考：OpenWrt [opkg-to-apk cheatsheet](https://openwrt.org/docs/guide-user/additional-software/opkg-to-apk-cheatsheet)

## 从 rclaw 迁移的变更（2026-10-07）

- 改名 rclaw → **wrtafterai**，与 AfterAI 品牌统一；域名 wrt.afterai.tech
- 基座 coolsnowwolf/lede → **ImmortalWrt 25.12**；发行版信息改由 `CONFIG_VERSION_*` 原生生成（废除 sed openwrt_release）
- 移除 `luci-app-xunlei`（闭源无维护，apk 下不可靠适配）
- luci-app-wrtafterai 移入 `package/` 构建树；新增 `+luci-compat` 依赖
- 旧 RClaw 设备升级：DISTRIB_ID 已变更，attendedsysupgrade 无法跨发行版识别，需手动刷机一次

## 商标与许可

wrtafterai 是独立发行版名称，基于 ImmortalWrt/OpenWrt 构建；不使用 OpenWrt 官方 logo。构建系统与组件遵循其原始许可证（GPLv2 等），固件源码全部开放。
