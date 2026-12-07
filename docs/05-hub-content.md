# 05 Hub 与内容

> 内置位置（2026-12-06 起）：`~/wrtafterai/files/` 构建期覆盖层，**不是独立 apk 包**，不可卸载。原 `luci-app-wrtafterai` 包目录已删除。
> 2026-12-07 起 Hub 是**独立设计岛**：自带 `hub-*` 原语、自有配色令牌与作用域 reset，不依赖任何 LuCI 主题；四页文案全部外置到 `content.json`。

## 1. 四个页面

菜单定义 `files/usr/share/luci/menu.d/luci-app-wrtafterai.json`：

| 路径 | 标题 | order | action |
| --- | --- | --- | --- |
| `admin/wrtafterai` | WrtAfterAI（父菜单） | 90 | — |
| `admin/wrtafterai/about` | 关于 | 10 | template `wrtafterai/hub` |
| `admin/wrtafterai/tools` | AI 工具 | 20 | template `wrtafterai/hub` |
| `admin/wrtafterai/skills` | 技能库 | 30 | template `wrtafterai/hub` |
| `admin/wrtafterai/releases` | 版本与更新 | 40 | template `wrtafterai/hub` |

四页共用**同一套** `files/usr/share/ucode/luci/template/wrtafterai/hub.ut`，按 `ctx.request_path[1]` 切换骨架；共享 `files/www/luci-static/wrtafterai/` 下的 `hub.css` / `hub.js` / `logo.svg` / `data/*.json`。ACL 组名沿用 `luci-app-wrtafterai`（历史命名，不再是包名）。

**资产路径必须是固定的 `/luci-static/wrtafterai/...`**：`{{ media }}` 随 `luci.main.mediaurlbase` 变化、`{{ resource }}` 随 `resourcebase` 变化，二者都是主题相关值。历史版本误用 `{{ resource }}/wrtafterai/hub.css`，实际文件在 `/luci-static/wrtafterai/`，导致 hub.css/js/logo 全部 404、任何主题下都是纯文本。

## 2. 内容风格（属于设计定义）

- 关于页：一段式产品介绍 + 列表化功能清单 + 维护说明，不做过度卡片化
- 系统信息读 ubus + `/proc`，不硬编码；只有值来自 ucode，标签与文案来自 JSON
- 推广位保持中性：不写「来自 AfterAI」，不暗示所有内容同源
- **OpenClash 不做公开宣传**（安装可保留，公开文案已清理）

## 3. 数据文件

`files/www/luci-static/wrtafterai/data/*.json`（8 个），**与 gh-pages 分支 `data/*.json` 逐字节一致**：

| 文件 | 顶层字段 | 用途 |
| --- | --- | --- |
| `content.json` | `brand` / `nav` / `badges` / `labels` / `metrics` / `pages` | **全部静态文案**：品牌、导航、页标题/副标题/导语、小节标题、维护卡、接入步骤、安全边界、项目链接、页脚 |
| `features.json` | `items[{category,desc,status,url,action}]` | 关于页功能清单 |
| `tools.json` | `items[{id,kind,title,summary,description,version,status,source,source_url,url,action,tags}]` | AI 工具页 |
| `skills.json` | `items[{id,title,summary,description,version,status,source,source_url,download,platforms,tags}]` | 技能库页 |
| `changelog.json` | `versions[{version,date,changes[]}]` | 版本与更新时间线 |
| `announcement.json` | `items[{title,date,body}]` | 公告（关于页 / 版本页共用） |
| `quick-links.json` | `links[{name,url,icon,external}]` | 快捷入口磁贴 |
| `promotion.json` | `_schema` + `items[]` | 推荐与发现（**空 items 时整块自动隐藏**） |

`content.json` 通过 `data-hub-text="pages.about.title"` 这类路径与骨架绑定，`hub.js` 的 `applyText()` 用 `textContent` 注入；数组型内容（维护卡、步骤、边界要点、项目链接）由对应渲染函数从 JSON 生成。**改文案、增删条目、调整顺序只改 JSON**，版式由 `hub.css` 固定，新增条目自动套用同一原语；新增页面或改版式才需要动 `hub.ut` / `hub.js` / `hub.css`。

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

三级数据源顺序固定为「官网 → GitHub raw → 固件内 JSON」，全部走 **JSON 动态加载 + Hub 自有原语渲染**，不使用 iframe（避免跨源框中框、主题变量不共享、明暗不同步、离线空白）。**更新内容的流程是：改 gh-pages 分支 `data/*.json` → 提交 → 推送 → 6 小时内自动生效**，无需重编固件；官网未启用或离线时自动回退到固件内置 JSON。`content.json` 也走同一条链，因此页面文案同样可远程更新。

### 可配置开关（`hub.js` 顶部 `window.*`）

| 开关 | 用途 |
| --- | --- |
| `WA_HUB_OFFLINE` | 强制离线，只走本地数据（样本验证 / 未公开前） |
| `WA_HUB_DATA_ROOT` | 覆盖本地数据根路径（静态样本用） |
| `WA_HUB_REMOTE` | 覆盖远程根地址 |
| `WA_HUB_SECONDARY` | 覆盖次选源 |
| `WA_HUB_PAGE` | 指定页面（样本用） |

## 5. 安全规则

- 所有动态字段统一 `escapeHtml`；文案用 `textContent` 注入，不解析 HTML
- `safeUrl()` 只放行 `http(s)` 与站内根路径，防止 JSON 被篡改后注入 `javascript:` 链接
- 远程失败静默回退，不把错误堆栈暴露到页面

## 6. 独立设计体系（0.3.2 起，取代原「主题原语化」方案）

Hub 是**其他主题没法适配**的自定义页面，因此不复用主题设计系统，只沿用四色公共色板：墨 `#0B0E14`、宣纸 `#F5F7FA`、余烬橙 `#FF7A29`、青蓝 `#2DD4FF`（其余色阶均为墨/宣纸的中性派生，无新色相、无绿色）。

| 层 | 位置 | 约定 |
| --- | --- | --- |
| 令牌 | `hub.css` 的 `.hub{}` / `.hub[data-hub-theme="dark"]{}` | `--hub-*` 自成一套，明暗成对定义，**禁止引用 `--wa-*`** |
| 作用域 reset | `.hub :where(...)` | 低特异性（0,1,0），只清掉其它主题对裸标签的影响，组件规则必定胜出 |
| 原语 | `.hub-*` | `hub-grid/-grid-2/-grid-3`、`hub-cards`、`hub-card`、`hub-feed(-item)`、`hub-timeline`、`hub-metrics`、`hub-tiles`、`hub-steps`、`hub-points`、`hub-badge`、`hub-btn`、`hub-tag` |
| 容器 | 全部 `div` + `role` | 不用 `header` / `footer` / `nav` / `section` / `article`：其它主题的标签选择器会命中并灌入背景/边框（实测 bootstrap 下品牌头变深墨块、文字不可读）；`masthead` / `nav` / `footer` / `section` 还显式声明 `background: transparent` |
| 明暗 | `hub.js` 的 `applyTheme()` | 读 `html[data-theme]`（wrtafterai 主题手动切换）/ 否则跟随 `prefers-color-scheme`，写 `.hub[data-hub-theme]`；MutationObserver 跟随主题切换 |
| 响应式 | `hub.css` 尾部 | 900 / 640 两个断点；窄屏指标条 2 列、磁贴自适应、卡片底部纵向排列，无横向溢出 |

版式分工：关于页用「状态条 + feed 行 + 3 列说明 + 磁贴 + 公告」；AI 工具页用「双列工具卡 + 3 步接入」；技能库页用「技能卡 + 安全边界要点」；版本与更新页用「左侧节点时间线 + 公告」。**版式不随内容变化**：新增 item 自动套版式，`items`/`links`/`versions` 为空时整块 `hidden`。

跨主题实测（Edge headless，8 套主题 CSS + 无主题 CSS，1440 与窄屏、明暗各一套）：品牌色、字号、导航高亮、指标列数、卡片/feed/磁贴/步骤/时间线数量与对齐全部一致，无横向溢出。

## 7. 覆盖层规则

Hub 全部文件由 `files/` 覆盖层在 mkfs 阶段注入（见 `03`），**不存在 Makefile 安装列表**；新增 JSON / CSS / JS 只需放进 `files/www/luci-static/wrtafterai/` 并同步 gh-pages 的 `data/`，不需要改 Makefile。构建脚本与 CI 的关键文件校验覆盖 5 个 Hub 内置文件（`hub.ut`、menu.d、ACL、`hub.js`、`data/content.json`）；新增必须存在的数据文件要同步加进 `build-local.sh` 与 `build.yml` 的校验列表。

## 8. 验收清单

- 四页面均可打开、菜单顺序与标题正确，页内导航当前项高亮
- 在线时远程数据生效、离线时本地 fallback 生效、6h 缓存生效
- `content.json` 文案填充完整，改 gh-pages JSON 后 6h 内页面文案变化
- `promotion.json` 空 items 时整块不渲染；其它空数组同样不渲染
- 所有链接符合 `safeUrl`，动态内容无 HTML 注入
- 切换 LuCI 主题（至少 bootstrap / openwrt2020 / 无主题）后 Hub 视觉不变
- 明暗两套、1440 / 窄屏下品牌色、字号、对齐一致且无横向溢出
