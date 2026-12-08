# 06 Hub 内容更新

LuCI 菜单「WrtAfterAI」下的四个页面，内容与版式是分开的：**版式由固件内的样式原语固定，内容全部来自 JSON**。因此日常更新公告、工具、技能或更新日志，改数据文件即可，不需要重编固件、也不需要改页面模板。

## 页面与数据文件对应

官网 `gh-pages` 分支的 `data/` 是内容主源；固件里 `files/www/luci-static/wrtafterai/data/` 是逐份一致的离线回退副本。

| 页面 | 版式 | 用到的数据 |
| --- | --- | --- |
| 关于 | 六格实时状态 + 功能列表 + 维护说明卡 + 快捷磁贴 + 公告 + 项目按钮 | `content.json`、`features.json`、`promotion.json`、`quick-links.json`、`announcement.json` |
| AI 工具 | 双列工具卡 + 三步接入 | `content.json`、`tools.json` |
| 技能库 | 技能卡 + 安全边界要点 | `content.json`、`skills.json` |
| 版本与更新 | 季度系列标签 + 最近两次发版时间线 + GitHub 完整历史入口 + 公告 | `content.json`、`changelog.json`、`announcement.json` |

`content.json` 承载品牌信息、页内导航、四页的标题/副标题/导语、小节标题、维护卡、接入步骤、安全边界、项目链接、页脚与通用标签。页面模板里只有骨架和运行时读取的系统状态（CPU、内存、存储、运行时间、内核、主机名），静态文案一律通过 `data-hub-text` 从 JSON 注入。

## 版本与更新日志

版本分两层，不要混用：

| 层 | 格式 | 例子 | 用途 |
| --- | --- | --- | --- |
| 季度代号 `quarter` | `YYQn` | `26Q4` | 版本系列，进固件文件名（`wrtafterai-26q4-...`）与 GitHub Release 标签 |
| 发版号 `version` | `YYMMDD` | `261208` | 一次具体构建的日期，同一季度内可多次发版 |

`changelog.json` 顶层字段：

| 字段 | 含义 |
| --- | --- |
| `quarter` | 当前季度代号，作为时间线上方的系列标签 |
| `recent` | Hub 默认展示的最近发版条数，当前为 `2` |
| `series_label` | 系列标签旁的说明文案 |
| `archive_url` / `archive_label` | 完整历史外链地址与按钮文案 |
| `versions[]` | 全量发版记录，倒序；每条含 `version`（YYMMDD）、`quarter`、`date`、`changes[]` |

Hub 只渲染最近 `recent` 条，完整历史通过 `archive_url` 指向 GitHub 的 [CHANGELOG.md](../CHANGELOG.md)。**JSON 保留全量历史**，固件内置副本与官网主源逐字节一致，展示条数由渲染层统一控制——这样离线回退与在线内容不会不一致。追加新发版时，往 `versions` 头部插入一条即可，同时更新 `CHANGELOG.md`。一个季度发多个版本是预期行为，不要再拿季度代号当具体版本号。

## 数据链路

```
固件内 /luci-static/wrtafterai/data  →  官网 wrt.afterai.tech/data  →  GitHub raw(gh-pages/data)
```

默认是**固件内本地优先**（秒开、不依赖外网），命中后写入浏览器 localStorage 缓存 6 小时；后台每日最多一次向官网同步，官网不可达时回退到 GitHub raw。访问页面时追加 `?wa_refresh=1` 可强制从官网刷新一次并覆盖缓存。离线或域名未生效时始终有固件内置内容兜底，不会出现空白页。

## 怎么更新内容

1. 打开官网仓库 `gh-pages` 分支的 `data/`，编辑对应 JSON。
2. 同步一份到固件仓库 `files/www/luci-static/wrtafterai/data/`（保持逐字节一致，作为离线回退）。
3. 推送 `gh-pages`，在线设备后台每日同步后自动显示新内容；想立刻看可在浏览器开发者工具里清掉 `wrtafterai.hub.*` 的 localStorage 键，或用 `?wa_refresh=1`。

**改条目不用改版式**：往 `items` / `links` / `versions` 里加一项就自动多一张卡或一条时间线节点；数组清空时对应整块自动隐藏。`changelog.json` 按时间倒序，最新在前，只记录正式发版，版本号用 YYMMDD 发版号。`promotion.json` 是推荐位预留，`items` 为空时整块不显示，填入后可用 `source` / `source_url` 标明独立来源。

## 版式原语

Hub 自带 `--hub-*` 设计令牌与 `hub-*` 版式原语，明暗两套成对定义，不依赖任何 LuCI 主题：

`hub-grid` / `hub-card` / `hub-feed` / `hub-timeline` / `hub-metrics` / `hub-tiles` / `hub-steps` / `hub-points` / `hub-badge` / `hub-btn` / `hub-tag`

设计岛内用 `div` + `role` 作容器并显式声明背景，避免被不同主题的标签选择器污染；资源路径固定为 `/luci-static/wrtafterai/`。因此切换主题、卸载主题、或自定义编译不带主题，四页看起来都一样。

## 安全约定

- 文案用 `textContent` 注入，链接只接受 `https://` 或站内绝对路径
- 外链带 `rel="noopener noreferrer"`
- 第三方工具保留原始来源链接，不由固件项目代为背书

## 验收

改完在一台已刷固件的设备上依次打开四页，确认：导航高亮与当前页一致、新增条目自动套用版式、空数组整块隐藏、明暗与窄屏下无横向溢出；再断开外网验证 offline 回退内容是否完整。
