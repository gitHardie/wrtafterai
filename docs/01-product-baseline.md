# 01 产品定义与不可变基线

> 本页所有「值」都来自 2026-12-05 实测，不是规划。改这里等于改产品定义。

## 1. 产品定位

- **名称**：WrtAfterAI（发行版 ID `wrtafterai`），厂商 `AfterAI`
- **一句话**：基于 ImmortalWrt 25.12 的 x86/64 家庭智能路由器固件，集成独立 LuCI 主题、内容 Hub、MCP 智能体接入与 Tailscale 远程访问
- **基座**：`immortalwrt/immortalwrt` 分支 `openwrt-25.12`，**apk 原生包管理**（opkg 已被上游移除）
- **目标平台**：仅 `x86/64` generic；不考虑其他架构
- **文件系统 / 引导**：squashfs + GRUB（同时产出 EFI 与非 EFI 镜像）
- **许可**：GPLv2，源码开放
- **主页**：`https://wrt.afterai.tech`

## 2. 不可变设计基线（改前必须先改文档）

| # | 项目 | 值 | 定义位置 | 验证方式 |
| --- | --- | --- | --- | --- |
| 1 | 默认 LAN / preinit IP | `192.168.31.100` | **唯一源**：`tools/wrtafterai.conf` → `LAN_IP`。`gen-config.sh` 写入 `.config.seed` 的 `CONFIG_TARGET_PREINIT_IP`；`diy-part2.sh` 从同一 conf 读取后注入 `config_generate` | 编译日志 `[OK] 默认 IP = 192.168.31.100（来源 tools/wrtafterai.conf）`；`grep "lan) ipad" ~/openwrt/package/base-files/files/bin/config_generate` |
| 2 | 主机名 | `wrtafterai` | `wrtafterai-settings/files/zzz-default-settings`（由 `gen-config.sh` 生成） | 首启 `uci get system.@system[0].hostname` |
| 3 | root 密码 | **空**（上游默认） | 未设置；README 有安全提示 | 首次登录 LuCI / SSH 无需密码 |
| 4 | SSH | 仅 LAN 监听，端口 22 | `zzz-default-settings` → `dropbear.@dropbear[0].Interface='lan'` | `uci get dropbear.@dropbear[0].Interface` |
| 5 | 时区 / NTP | `CST-8` / `Asia/Shanghai`；`ntp1.aliyun.com`、`ntp.tencent.com`、`ntp.ntsc.ac.cn`、`time.apple.com` | `wrtafterai.conf` → `TIMEZONE/ZONENAME/NTP_SERVERS` → `zzz-default-settings` | `uci show system.ntp` |
| 6 | 默认主题 | `luci-theme-wrtafterai`，`mediaurlbase=/luci-static/wrtafterai` | `wrtafterai.conf` → `DEFAULT_THEME/THEME_MEDIAURL`（设计定义）→ 主题包 `30_luci-theme-wrtafterai` 的 uci-defaults 注册 `luci.themes.WrtAfterAI` 并在全新安装时设为默认（`PKG_UPGRADE` 不覆盖用户选择）；**`zzz-default-settings` 不参与** | `uci get luci.main.mediaurlbase`；`uci get luci.themes.WrtAfterAI` |
| 7 | 回退主题 | `luci-theme-glass`（可选/回退；其设置页只在 Glass 激活时显示） | `wrtafterai.conf` → `THEMES`；Glass 菜单 `depends.uci` | 切换主题后看菜单显隐 |
| 8 | 版本代号 | `YYQn`（如 `26Q4`），按编译日期自动算，进文件名 | `wrtafterai.conf` → `VERSION_TAG_MODE=auto`；`tools/gen-config.sh` → `CONFIG_VERSION_NUMBER`；`scripts/version.sh` | 镜像文件名 `wrtafterai-26q4-...` |
| 9 | 分区 | kernel 256 MB / rootfs 4096 MB | `wrtafterai.conf` → `KERNEL_PARTSIZE/ROOTFS_PARTSIZE` | `.config` 中 `CONFIG_TARGET_*_PARTSIZE` |
| 10 | 镜像 | `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz` | `CONFIG_VERSION_FILENAMES=y` + GRUB EFI | `bin/targets/x86/64/` |
| 11 | 远程访问 | Tailscale 官方组合，**默认关闭**；exit node + subnet router 由用户在 LuCI 配置 | `wrtafterai.conf` → `TS_ACCEPT_DNS=0`；`zzz-default-settings` → `fw_mode=nftables / accept_dns=0` | 「服务 → Tailscale」 |
| 12 | MCP | 默认**无密钥**；`0.0.0.0:8443`、TLS 关、域名 `wrt.afterai`、审计开 | `wrtafterai-mcp/files/wrtafterai-mcp.uci-defaults` | 「系统 → 管理权 → MCP 授权」 |
| 13 | 默认插件集 | 见 `wrtafterai.conf` 的 `FEED_PLUGINS / DISK_TOOLS / NET_TOOLS / LOG_TOOLS / BASE_NET_TOOLS` | 唯一源 | `gen-config.sh --check` |
| 14 | SoftEtherVPN | **不默认安装**，仅保留在 feed 供 `apk add` | `wrtafterai.conf` 注释 + `SYNC_LIST` | rootfs 无该包 |
| 15 | OpenClash | 安装保留，**公开内容不宣传** | Hub 数据与 README 已清理 | 搜索 Hub/README 无 OpenClash 介绍 |

> **「个性化设计」的完整范围**：除上表外，还包括主题原语体系（`04`）、Hub 四页面与数据链路（`05`）、MCP 44 工具与 Skill（`06`）、Glass 菜单按主题隐藏、构建期 ucode 预检与关键包校验（`03`）。这些都不是可随意删减的补丁，属于设计定义。

## 3. 已知不一致（2026-12-05 收敛结果）

| 级别 | 现象 | 状态 | 处理 |
| --- | --- | --- | --- |
| P1 | `LAN_IP` 不是真正单一源 | ✅ **已修复** | `diy-part2.sh` 改为从 `tools/wrtafterai.conf` 读取 `LAN_IP`，按脚本自身位置定位 conf（本地/CI 调用路径都成立）；注入失败直接 `exit 1`，绝不出厂默认 IP 不对的固件。已实测：模拟上游 `192.168.1.1` → 注入成功、二次运行幂等、真实构建树通过 |
| P1 | 默认密码说明冲突 | ✅ **已修复** | `build.yml` Release body 统一为「默认密码为空，首次登录立即在『系统 → 管理权』设置 root 密码」，与 README 一致 |
| P1 | CI 关键包校验缺主题 | ✅ **已修复** | `build.yml` 校验列表补 `luci-theme-wrtafterai`，与 `build-local.sh` 的 6 项一致 |
| P2 | 「唯一配置源」实际有 3 条注入路径 | ✅ **已收敛为单一源** | conf → `.config.seed`（`CONFIG_TARGET_PREINIT_IP`）、conf → `zzz-default-settings`（首启 UCI）、conf → `diy-part2.sh` → `config_generate`（preinit 默认值）。三者都读同一个 `LAN_IP` |

> **关于「补丁目标（config_generate 的 192.168.1.1）已恢复」**：这句话里的 `config_generate` 是**构建树 `~/openwrt` 里的第三方上游文件**，不是本仓库的设计定义。合并上游时上游把它还原成原值 `192.168.1.1`，这是「可再生产物」的正常状态；真正的设计定义在 `tools/wrtafterai.conf` 与 `diy-part2.sh`，每次编译都会重新注入 `192.168.31.100`。合并后完整编译已验证注入成功（见 `03` 第 5 节）。**不要因为看到构建树里的 `192.168.1.1` 就以为设计定义丢了**。

## 4. 明确不做 / 边界

- 不做多架构（仅 x86/64）
- 不在公开文案里宣传 OpenClash
- 不默认安装 SoftEtherVPN
- MCP 不提供 shell、任意 UCI、reboot、格式化、apk 增删能力；所有写操作干跑 + 二次确认 + 备份
- 不预置 MCP 密钥，不把密钥写进镜像

## 5. 变更基线时的检查清单

1. 改 `tools/wrtafterai.conf`
2. `bash tools/gen-config.sh`（重新生成 `.config.seed` / `banner` / `zzz-default-settings`）
3. `bash tools/gen-config.sh --check`
4. 确认 `diy-part2.sh` 无需改动（它运行时自动读 conf 的 `LAN_IP`）
5. 更新本页表格与 README 的「默认配置与首次登录」
6. 完整编译一次，核对编译日志的 `[OK] 默认 IP` 与 rootfs
