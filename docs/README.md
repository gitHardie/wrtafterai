# WrtAfterAI 设计文档

> 一套文档，回答「这个固件到底是什么、定义在哪里、怎么改、怎么发」。
> 整理日期：2026-12-05 ｜ 依据：两仓工作树实测 + 合并上游后完整编译日志 + 上游 `immortalwrt/openwrt-25.12` @ `7e9c221aed`
> 当前代码状态（2026-12-07）：主题 `0.3.2`、MCP `0.2.0`、Hub 独立设计体系 + 内容外置。`main` 已收敛为项目本体（`a3a684c`），官网与本文档在 `gh-pages` 分支（`0ca344f`），package 仓 `9b7ce16`；**三处均已推送、两仓已公开，首个版本 `v26Q4` 已发布**。结构调整后 `--clean` 完整编译（`c9e627e…`）、首启设置修复的增量复验（`4cf81d4c…`）与 Hub 独立设计后的增量复验（`82922414…`，覆盖层 15/15）**均已成功（EXIT=0）**，当前 `82922414…` 为最终可测基线。

## 为什么要有这套文档

个性化设计不是零散补丁，而是一组必须长期守住的定义：默认 IP、主机名、主题、Hub、MCP、构建流程、发布链路都属于「设计」。凡是只存在于某次编译的工作树、或只存在于对话里的约定，都会在下次合并上游 / 换机器 / 交给 CI 时丢失。本套文档把定义、实现位置、验证方式、已知不一致一次性写清。

## 三条铁律

1. **定义必须落在仓库里**。构建树 `~/openwrt` 里的任何改动都是可再生产物，合并上游前可以安全丢弃；真正的设计定义只能在 `wrtafterai` / `wrtafterai-package` 两个仓库。
2. **`tools/wrtafterai.conf` 是配置的唯一源**（但有已知例外，见 `01`）。改配置走 `bash tools/gen-config.sh`，不要手改生成物。
3. **没推送到 GitHub 的改动不会进 CI 固件**。CI 用 `src-git` 拉取远端仓库，本地 `src-link` 只对本地编译生效。

## 阅读顺序

| 文档 | 回答什么问题 |
| --- | --- |
| [01 产品定义与不可变基线](01-product-baseline.md) | 哪些值不能变、定义在哪、怎么验证；已知不一致清单 |
| [02 仓库架构与发布链路](02-repository-architecture.md) | 两个仓库各放什么、feed 怎么挂、CI 与官网、同步流水线 |
| [03 构建系统](03-build-system.md) | 一键编译七步、上游怎么合并、有哪些坑、刷机回滚怎么排查 |
| [04 主题设计体系](04-theme-design-system.md) | 原语体系、CSS 分层、标记器、新页面怎么接入 |
| [05 Hub 与内容](05-hub-content.md) | 四个页面、`hub-*` 独立设计体系、`content.json` 与 JSON 数据源、缓存与安全规则 |
| [06 MCP 与 Skill](06-mcp-skill.md) | 44 工具、token 闭环、安全边界、Skill 包 |
| [07 发布、验收与维护](07-release-maintenance.md) | 版本规则、GitHub 推送、官网、实机验收、隐患分级总表 |

## 文档维护约定

- 设计变更顺序：**先改 `tools/wrtafterai.conf` / 源码 → 跑 `gen-config.sh` → 更新对应文档 → 提交并推送**。
- `docs/` 属于主仓 `wrtafterai`，随代码一起推 GitHub；官网 `wrt.afterai.tech` 以本目录为文档源。
- 文档中标注「规划 / 未实现」的条目不要当作现状引用。
- 每轮实机验收后更新 `07` 的验收清单与已修复项。

## 一眼看懂现状

- 基座：ImmortalWrt 25.12（`openwrt-25.12`），**apk 原生**，x86/64 generic，squashfs + GRUB EFI
- 默认管理地址：`http://192.168.31.100`，主机名 `wrtafterai`，root 密码为空
- 默认主题：`luci-theme-wrtafterai`（高密度运维台 / Quiet Intelligence 演进）
- 版本代号：`26Q4`（按编译季度自动生成，进镜像文件名）
- 自有能力：`wrtafterai-settings` 首启配置、WrtAfterAI Hub（`files/` 覆盖层内置）、`wrtafterai-mcp` + Skill、独立主题、Glass 回退
- 官网：`https://wrt.afterai.tech`（GitHub Pages，站点文件与本文档**均在主仓 `gh-pages` 分支**）

## 本轮（2026-12-05）已落地的两件实事

1. **默认 IP 收敛为唯一设计源**：`diy-part2.sh` 不再硬编码 `192.168.31.100`，改为运行期读取 `tools/wrtafterai.conf` 的 `LAN_IP`，注入失败即让编译失败。回答了「补丁目标 `config_generate` 的 `192.168.1.1` 已恢复」的困惑——那是**构建树里的上游可再生产物**，不是设计定义；设计定义在两个仓库里，每次编译重新注入，本次完整编译已验证产物仍为 `192.168.31.100`。
2. **推送前 P0/P1 加固**：修掉 `sync.yml` 会 `rm -rf` 自研包的致命缺陷、补齐 CI 关键包校验、统一默认密码文案。详见 `07` 第 7 节总表。
4. **三个第三方 feed 锁定**：`routing` / `telephony` 固定到 `openwrt-25.12` 分支，OpenClash 用 `^commit` 绝对锁定到 `v0.48.002`（与原 master HEAD 相同，零代码变更）；已用真实 `feeds update` 验证可拉取、HEAD 一致。
5. **结构收敛（2026-12-06）**：官网与全部设计文档迁入主仓 `gh-pages` 分支，`main` 只留项目本体 + 精简 README；Hub 由独立 apk 包改为 `files/` 覆盖层内置；自动编译改为每月 1/15 两次。详见 `02` 第 6 节与 `05`。

## 已完成 / 剩余外部动作

- ✅ 三处分支已推送、两仓已公开：主仓 `a3a684c`、package 仓 `9b7ce16`、官网 `gh-pages` `0ca344f`
- ✅ 首个版本已发布：[Release `v26Q4`](https://github.com/gitHardie/wrtafterai/releases/tag/v26Q4)，含 3 个固件镜像 + `sha256sums` + `version.txt`
- ✅ GitHub Pages 已启用（Deploy from a branch → `gh-pages` / root，`cname=wrt.afterai.tech`，状态 `built`）；用强制解析实测 `data/content.json` 为 HTTP 200、`content-type: application/json`、`access-control-allow-origin: *`
- ⬜ **DNS CNAME**：需在域名服务商把 `wrt.afterai.tech` 指向 `gitHardie.github.io`；未配置时官网主源不可达，Hub 自动回退 GitHub raw 与固件内置 JSON
- ⬜ **CI Actions 额度**：`build.yml` 多次触发均在 `Set up job` 阶段 6 秒内失败、日志为空（`ubuntu-22.04` 与 `ubuntu-24.04` 皆然），属账号级 runner 分配限制，需在 GitHub 账号 Billing / Actions 页面核查
- ⬜ **实机验收**：当前镜像 `82922414…` 需刷机验证（建议不保留旧配置），并确认主题切换/卸载后 Hub 仍完整、LuCI 仍正常
- ⬜ **自有包双 feed 收敛**（P2 建议）：settings 仍在 `wrtafterai_local` feed，涉及 4 处配置联动，需单独评估

## 阅读版（单文件 HTML）

`build-html.py` 会把本目录 8 篇 Markdown 生成一份单文件交互式 HTML（章节导航、明暗切换、全文搜索），便于离线阅读：

```bash
python3 docs/build-html.py docs/index.html
```

HTML 是**生成物**，Markdown 才是唯一源；改动文档后重跑一次即可，不要手改 HTML。
