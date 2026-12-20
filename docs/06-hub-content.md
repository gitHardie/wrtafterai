# 06 Hub 内容更新

> 本篇面向维护者。普通用户无需关心——Hub 内容会在线更新，固件内置副本作离线兜底。

LuCI 菜单「WrtAfterAI」下的三页（关于 / AI 工具 / 版本与更新），**版式固定、内容全部来自 JSON**。更新公告、工具、技能或更新日志只需改数据文件，不必重编固件。

## 数据在哪

| 页面 | 用到的数据 |
| --- | --- |
| 关于 | `content.json`、`features.json`、`promotion.json`、`quick-links.json`、`announcement.json`、`versions.json` |
| AI 工具 | `content.json`、`tools.json` |
| 版本与更新 | `content.json`、`changelog.json`、`announcement.json` |

官网 `gh-pages` 分支的 `data/` 是内容主源；固件 `files/www/luci-static/wrtafterai/data/` 是逐字节一致的离线回退副本。

数据链路：**固件内本地优先**（秒开、不依赖外网）→ 浏览器缓存 6 小时 → 后台每日最多一次向官网同步 → 官网不可达时回退 GitHub raw。访问页面时加 `?wa_refresh=1` 可强制从官网刷新。离线时始终有固件内置内容兜底。

## 怎么更新内容

1. 编辑官网 `gh-pages` 分支 `data/` 里的对应 JSON。
2. 同步一份到固件 `files/www/luci-static/wrtafterai/data/`（保持一致，作离线回退）。
3. 推送 `gh-pages`，在线设备后台同步后自动显示；想立刻看用 `?wa_refresh=1`。

往 `items` / `links` / `versions` 加一项就自动多一张卡或一条时间线节点；数组清空时对应整块自动隐藏。

## 唯一版本源

所有版本号与工具数量只写在固件仓 `tools/versions.json` 一处：季度代号、发版号、各包版本、Skill 包版本与文件名、工具总数 / 只读数 / 受控写数。Hub「关于」页的「版本一览」运行时读取它渲染，页面模板与 `content.json` 不写死版本号。

版本分两层：季度代号 `YYQn`（如 `26Q4`，进镜像文件名与 Release 标签）和发版号 `YYMMDD`（一次具体构建，同季度可多次）。追加发版时在 `changelog.json` 的 `versions` 头部插入一条，同时更新 [CHANGELOG.md](../CHANGELOG.md)。

```bash
python3 tools/check-versions.py --sync     # 生成运行期版本文件 + 改写机械可推导的版本点
python3 tools/check-versions.py --check    # 校验各文件版本口径是否漂移
```

`scripts/build-local.sh` 与 CI 都会调用 `--check`，不一致直接失败。改版本时先改 `tools/versions.json` 再跑 `--sync`。

## 安全约定

文案用 `textContent` 注入，链接只接受 `https://` 或站内绝对路径，外链带 `rel="noopener noreferrer"`；第三方工具保留原始来源链接，不由固件项目背书。
