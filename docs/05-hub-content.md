# 05 Hub 与内容

> 内置位置（2026-12-06 起）：`~/wrtafterai/files/` 构建期覆盖层，**不是独立 apk 包**，不可卸载。原 `luci-app-wrtafterai` 包目录已删除。

## 1. 四个页面

菜单定义 `files/usr/share/luci/menu.d/luci-app-wrtafterai.json`：

| 路径 | 标题 | order | action |
| --- | --- | --- | --- |
| `admin/wrtafterai` | WrtAfterAI（父菜单） | 90 | — |
| `admin/wrtafterai/about` | 关于 | 10 | template `wrtafterai/hub` |
| `admin/wrtafterai/tools` | AI 工具 | 20 | template `wrtafterai/hub` |
| `admin/wrtafterai/skills` | 技能库 | 30 | template `wrtafterai/hub` |
| `admin/wrtafterai/releases` | 版本与更新 | 40 | template `wrtafterai/hub` |

四页共用**同一套** `files/usr/share/ucode/luci/template/wrtafterai/hub.ut`，按 `ctx.request_path[1]` 切换内容；共享 `files/www/luci-static/wrtafterai/` 下的 `hub.js` / `hub.css`。ACL 组名沿用 `luci-app-wrtafterai`（历史命名，不再是包名）。

## 2. 内容风格（属于设计定义）

- 关于页：**一段式产品介绍 + 列表化功能清单 + 维护说明**，不做过度卡片化
- 系统信息读 ubus + `/proc`，不硬编码
- 推广位保持中性：不写「来自 AfterAI」，不暗示所有内容同源
- **OpenClash 不做公开宣传**（安装可保留，公开文案已清理）

## 3. 数据文件

`htdocs/luci-static/wrtafterai/data/*.json`（7 个）：

| 文件 | 顶层字段 | 用途 |
| --- | --- | --- |
| `features.json` | `items[{category,desc,status}]` | 关于页功能清单 |
| `tools.json` | `items[{id,kind,title,summary,description,...}]` | AI 工具页 |
| `skills.json` | `items[{id,title,summary,description,...}]` | 技能库页 |
| `changelog.json` | `versions[{version,date,changes[]}]` | 版本与更新 |
| `announcement.json` | `items[{title,date,body}]` | 公告 |
| `quick-links.json` | `links[{name,url,icon,external}]` | 快捷入口 |
| `promotion.json` | `_schema` + `items[]` | 推荐与发现（**空 items 时整块自动隐藏**） |

`promotion.json` 的 item 结构：`title / body / url / cta / tag / source / source_url`。`source` 与 `source_url` 用于标注真实来源，避免把不同来源的内容冒充成同一出处。

## 4. 数据链路

```
官网 `https://wrt.afterai.tech/data`（gh-pages 分支 `data/*.json`，主源）→ GitHub raw `main/files/www/luci-static/wrtafterai/data`（次选）
   │  失败
   ▼
固件内 `/luci-static/wrtafterai/data/*.json`（最终 fallback，离线可用）
   │
   ▼
localStorage 缓存 6 小时（key 前缀 wrtafterai.hub.）
```

三级数据源顺序固定为「官网 → GitHub raw → 固件内 JSON」，全部走 **JSON 动态加载 + 主题原语渲染**，不使用 iframe（避免跨源框中框、主题变量不共享、明暗不同步、离线空白）。**更新内容的流程是：改 gh-pages 分支 `data/*.json` → 提交 → 推送 → 6 小时内自动生效**，无需重编固件；官网未启用或离线时自动回退。

### 可配置开关（`hub.js` 顶部 `window.*`）

| 开关 | 用途 |
| --- | --- |
| `WA_HUB_OFFLINE` | 强制离线，只走本地数据（样本验证 / 未公开前） |
| `WA_HUB_DATA_ROOT` | 覆盖本地数据根路径（静态样本用） |
| `WA_HUB_REMOTE` | 覆盖远程根地址 |
| `WA_HUB_PAGE` | 指定页面（样本用） |

## 5. 安全规则

- 所有动态字段统一 `escapeHtml`
- `safeUrl()` 只放行 `http(s)` 与站内根路径，防止 JSON 被篡改后注入 `javascript:` 链接
- 远程失败静默回退，不把错误堆栈暴露到页面

## 6. 与主题的关系（0.3.0 起）

Hub 曾使用独立的 `--hub-*` 变量和 `1040px` 窄栏，与主体割裂。现已**删除独立变量与窄栏**，全部改用主题原语与令牌：

| 区块 | 原语 |
| --- | --- |
| 品牌头 | `wa-cluster` |
| 状态条 | `wa-metric` |
| 功能清单 | `wa-feed` |
| 维护者 / 推荐 | `wa-object` grid |
| 更新日志 | `wa-timeline` |
| 快捷入口 | `wa-object` 变体 |

`hub.js` 的渲染函数直接输出原语 class，因此 Hub 与状态页、表单页视觉一致；主题换肤时 Hub 自动跟随。

## 7. Makefile 覆盖规则

新增 JSON / CSS / JS 必须在 `Makefile` 的安装列表里显式声明，否则 rootfs 缺文件（历史上新增 `features.json` 等时踩过）。新增数据文件后要一并检查 Makefile。

## 8. 验收清单

- 四页面均可打开、菜单顺序与标题正确
- 在线时远程数据生效、离线时本地 fallback 生效、6h 缓存生效
- `promotion.json` 空 items 时整块不渲染
- 所有链接符合 `safeUrl`，动态内容无 HTML 注入
- 明暗主题、1440 / 390 宽度下与主体风格一致
