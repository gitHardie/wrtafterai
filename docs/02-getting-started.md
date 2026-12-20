# 02 下载与首次上手

## 0. 先确认设备满足要求

只支持 `x86/64` generic + UEFI（非 EFI 设备请用 `...-combined.img.gz`），建议 ≥8 GB 启动盘、≥1 GB 内存、≥2 网口。
**想开启 AI 网关或跑容器，需另有 ≥64 GB 独立分区或第二块盘**：4G 系统分区只给系统本身，不存数据。

## 0.5 首次启动会自动做什么

全新刷机后首启会自动完成两件事，**无需手动分区**：① 把 root 密码设为出厂值 `afterai`（升级保留配置时不会覆盖你已改的密码）；② 检测系统盘尾部空闲空间（≥8GB），自动建立 `/mnt/data` 独立分区并挂载，把 Docker 数据目录指向它。4G 系统分区只给基础系统与 apk。完成后可在 LuCI「WrtAfterAI → 首次设置」查看结果；若仍在使用出厂密码，该页会持续提醒修改。

## 1. 下载哪个镜像

到 [官网下载页](https://wrt.afterai.tech/#download) 或 [GitHub Releases](https://github.com/gitHardie/wrtafterai/releases) 取最新版本。文件名形如：

```
wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz
```

| 文件 | 用途 |
| --- | --- |
| `*-squashfs-combined-efi.img.gz` | **主镜像**，UEFI 的 x86/64 软路由 / 小主机用这个 |
| `*-squashfs-combined.img.gz` | Legacy BIOS 设备用（非 EFI） |
| `*-squashfs-rootfs.img.gz` | 仅 rootfs，特殊场景才需要 |
| `sha256sums` | 校验值，下载后建议核对 |
| `version.txt` | 版本代号、构建日期与基座信息 |

文件名里的 `26q4` 是季度代号（2026 年第 4 季度），按编译日期自动生成；同一季度的多次构建由 Release 的构建日期区分。

## 2. 写入与升级

```bash
gunzip wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz
# 用 dd 或 balenaEtcher 把解压后的 .img 写到目标磁盘 / U 盘
```

新装机写盘后上电即可；已有系统可在 LuCI「系统 → 备份/升级」用 sysupgrade 升级。

> 从旧配置跨度较大的版本升级时，建议**不保留配置**。保留旧配置可能让界面样式、菜单与首启设置沿用旧值，出现"刷了新固件但看起来没变"的情况。强制刷新浏览器缓存（Ctrl+Shift+R）也能排除样式缓存的干扰。

## 3. 默认配置

| 项目 | 默认值 |
| --- | --- |
| 管理地址 | `http://192.168.31.100` |
| 主机名 | `wrtafterai` |
| LuCI 登录 | 用户名 `root`，出厂密码 `afterai`（首次登录请立即修改） |
| SSH | `ssh root@192.168.31.100`，端口 22，仅 LAN 侧监听 |
| 默认主题 | `luci-theme-wrtafterai`（可换，见 [05 主题与界面](05-theme.md)） |
| 时区 / NTP | `CST-8` / `Asia/Shanghai`；阿里云、腾讯、NTSC、Apple 四个 NTP |
| 分区 | kernel 256 MB / rootfs 4096 MB |
| 文件系统 | squashfs |
| 包管理 | apk |
| 版本代号 | `YYQn`，按编译季度自动算，进镜像文件名 |

想改默认的 IP、主机名、版本或包清单，见 [04 自定义编译](04-custom-build.md)，都在同一个配置文件里。

## 4. 第一次登录后必做

1. **设置 root 密码**：「系统 → 管理权」→ 设置密码并保存。设置前不要把设备接入不可信网络，也不要把 SSH / LuCI 暴露到 WAN。
2. **确认网络**：「网络 → 接口」检查 LAN / WAN 与 IPv6；需要改网段就在这里改。
3. **按需启用远程访问**：「服务 → Tailscale」登录 tailnet，勾选 Advertise exit node 让外网流量走家里路由器，填局域网段实现 subnet router，再到 Tailscale 管理后台批准出口节点。防火墙 / NAT 由插件自动生成。默认是关闭状态。
4. **按需接入本地 Agent**：到「系统 → 管理权 → MCP 授权」生成命名令牌，再把它填进客户端的 MCP 配置。详见 [07 MCP 与 Skill](07-mcp-skill.md)。
5. **按需查看流量、设置限速**：「网络 → 网络调度」首次打开走五步初始化向导，之后可用动态流向图与回溯审计排查谁在占带宽、某台设备访问过什么；「流量调度」页可点设备直接设置临时 / 长期限速，或给整条 WAN 出口开 CAKE 全局整形。详见 [08 网络调度](08-network-scheduler.md)。

## 5. 界面导览

LuCI 左侧的 **WrtAfterAI** 菜单下是内置的 Hub 三页：

| 页面 | 内容 |
| --- | --- |
| 关于 | 产品介绍、功能清单、CPU/内存/存储等实时状态、快捷入口、公告与项目链接 |
| AI 工具 | 配套工具与技能的清单、版本、来源与入口，以及三步接入说明 |
| 版本与更新 | 正式版本的更新日志与公告 |

Hub 的内容会在线更新并缓存 6 小时，离线时自动回退到固件内置的内容，不需要重刷固件。想改这些文案见 [06 Hub 内容更新](06-hub-content.md)。

LuCI「网络」菜单下另有内置的「网络调度」页（动态流向图 + 全链路回溯审计 + 流量调度），不依赖 Hub 数据，见 [08 网络调度](08-network-scheduler.md)。

## 6. 常见问题

| 现象 | 处理 |
| --- | --- |
| 刷完样式/菜单看起来不对 | 强制刷新浏览器缓存；跨度大的升级用「不保留配置」 |
| 访问不到管理页 | 确认设备与电脑在同一网段、IP 是否为 `192.168.31.100`；preinit 地址也是同一个 |
| 想换成别的界面主题 | 「系统 → 系统 → 语言与界面」切换；也可在编译时改默认主题 |
| 装软件用什么命令 | 包管理是 apk，用 `apk add <包名>`，如 `apk add luci-app-softethervpn` |
| 想撤销限速 | 「网络 → 网络调度 → 流量调度」里撤销对应策略；全局整形用「回滚」按钮 |
