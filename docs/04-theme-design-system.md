# 04 主题设计体系

> 包位置：`~/wrtafterai-package/luci-theme-wrtafterai/`，当前版本 **0.3.1**，包名 `luci-theme-wrtafterai`。

## 1. 设计哲学（不要退回逐页补丁）

主题不是「一堆页面 CSS」，而是**一套数据容器语法**：

- 先定义布局与内容原语，页面只负责落进语法里
- 按**内容形状**分类（键值 / 同类对象 / 数据记录 / 文本流），不按页面名堆规则
- 遇到没设计过的结构，**加一个 `data-wa-primitive` / class 标记**即可继承，不写新页面 CSS
- 页面级选择器只允许作为最后一薄层，不能成为主要设计手段

演进路径：`0.1.0` Quiet Intelligence 卡片风 → `0.2.0` 六层拆分 + 高密度运维台 + 白名单 DOM 规范化 → `0.3.0` 完整原语体系 + Hub 接入 → `0.3.1` 实机 6 项反馈的 5 类根因修复 → `0.3.2` 无标题 CBI 字段的单列守卫（修掉 OpenClash 日志 / vlmcsd 编辑框的 200px 塌缩）。

> **适用边界**：本套 `wa-*` 原语只覆盖 LuCI 原生视图（状态页、表单、表格、日志）。**WrtAfterAI Hub 不复用它**——Hub 是自定义页面，其它主题下没有 `--wa-*` 令牌与 `wa-*` 类，复用会导致页面退化成无样式文本。Hub 自带 `hub-*` 设计体系（见 `05` 第 6 节），两者只共享四色品牌色板。

## 2. 文件分层

`htdocs/luci-static/wrtafterai/`：

| 文件 | 职责 | 是否唯一源 |
| --- | --- | --- |
| `css/tokens.css` | 全部设计令牌（颜色、间距、圆角、控件尺寸、表格内边距、原语最小宽、控制台高度、浮层宽度） | 是 |
| `css/shell.css` | 页面外壳、侧栏、顶栏、页脚、登录页、抽屉 | — |
| `css/primitives.css` | **唯一的布局词汇**：所有原语定义 | **是** |
| `css/patterns.css` | 已知 LuCI 视图 → 原语组合的薄适配（状态 6 轨网格、日志工具栏、进程动作列） | — |
| `css/luci-compat.css` | 原生 LuCI class → 原语的映射，不重复布局定义 | — |
| `css/responsive.css` | 断点与降级（含窄屏浮层不裁切） | — |
| `css/cascade.css` | 只按顺序 `@import` 上面六层 | — |
| `theme.js` | 通用原语标记器（白名单、幂等） | — |
| `ucode/template/themes/wrtafterai/{header,footer,sysauth}.ut` | LuCI 主题契约 | — |
| `htdocs/luci-static/resources/{menu,status}-wrtafterai.js` | 菜单搜索（Ctrl/Cmd+K）、状态指示 | — |
| `root/etc/uci-defaults/30_luci-theme-wrtafterai` | 注册 `luci.themes.WrtAfterAI=/luci-static/wrtafterai`；仅全新安装时设 `luci.main.mediaurlbase` 为默认，`PKG_UPGRADE` 不覆盖用户选择 | 主仓首启脚本不重复设置，保证主题始终是可选包 |
| `root/usr/share/rpcd/acl.d/luci-theme-wrtafterai.json` | ACL | — |

## 3. 原语清单

| 类别 | 原语 | 用途 |
| --- | --- | --- |
| 布局 | `wa-grid` / `wa-stack` / `wa-cluster` / `wa-split` | 网格、纵向堆叠、横向成组、双栏 |
| 内容 | `wa-panel` / `wa-kv` / `wa-object` / `wa-table` / `wa-field` / `wa-console` | 面板、键值、对象卡、数据表、字段、日志控制台 |
| 内容（扩展） | `wa-metric` / `wa-feed` / `wa-timeline` / `wa-notice` | 指标条、清单、时间线、通知 |
| 控件 | `wa-toolbar` / `wa-actions` / `wa-badge` / `wa-progress` / `wa-overlay` | 工具栏、动作簇、徽章、进度、浮层 |
| 修饰 | `data-wa-span` / `data-wa-cols` / `data-wa-density` / `data-wa-primitive` / `data-wa-align` / `data-wa-height` | 通栏、列数、密度、原语标注 |

关键令牌：`--wa-sidebar-width`、`--wa-content-padding`、`--wa-gap`、`--wa-card-pad`、`--wa-row-pad`、`--wa-label-col`、`--wa-min-card`、`--wa-min-object`（0.3.1 起 360px）、`--wa-control-w`、`--wa-console-h`、`--wa-table-cell-padding`、`--wa-overlay-w`，以及明暗成对的前景色 `--wa-text` / `--wa-muted` / `--wa-accent-ink`。

## 4. `theme.js`：通用标记器

- `tagOnce(root, selector, primitive, handler)`：按内容形状幂等打 `data-wa-primitive`
- `mark()` 使用**按规则名的集合**标记（0.3.1 修复），避免同一节点被多条规则争用
- MutationObserver 只在新增**结构节点**时调度，且有「无变化短路」
- 自动归类：未知小两列表 → `wa-kv`；简单表单字段 → 两栏；复杂字段（嵌套 section/table/dynlist/dropdown）→ 通栏；日志筛选器 → 工具栏；宽表 / div 伪表格 → 包 `wa-table-scroll`
- 不改业务数据，只加标记与结构包装

**契约一致性检查**（改标记器后必跑）：比对 `theme.js` 里所有 `classList.add(...)` 的 class 与 CSS 中是否存在对应选择器，以及 `data-wa-*` 属性是否有 CSS 规则。0.3.1 曾一次性查出 3 处「标记器 ↔ CSS 断链」。

## 5. 明暗与响应式

- 明暗双主题，所有前景/背景**成对定义**，禁止只在暗色补一个颜色
- 断点：1920 / 1440 / 1024 / 900 / 768 / 640 / 390；≤900px 表单两栏转单列，状态卡转单列，侧栏变抽屉
- 表格与日志只在**自身容器**横向滚动，不让整页变形
- 浮层（`wa-overlay` / `.cbi-tooltip` / `ul.dropdown`）一律 `overflow:visible`，窄屏操作栏也不得用 `overflow-x:auto` 裁掉向上展开的菜单

## 6. 0.3.1 的五类根因修复（作为回归基线）

| 类 | 现象 | 根因 | 修法 |
| --- | --- | --- | --- |
| A | 日志页无限下拉、滚动条持续增长 | `mark()` 单值标记被两规则争用 → `normalizeLog()` 每轮重建并与 MutationObserver 自激 | 集合标记 + 结构节点才调度 + `#syslog` 固定 height / `resize:none` |
| B | `.ifacebox` 的 `cbi-tooltip` 被裁剪、图标放大 | 卡片 `overflow:hidden`、对象网格过窄、图标无固定尺寸 | 新增浮层原语、卡片 `overflow:visible`、`--wa-min-object=360px`、图标固定 24px |
| C | crontab 文本框太窄 | `textarea` 被套单行控件 `max-width` | 多行文本分型，`max-width:none` |
| D | 挂载点 / 磁盘页列宽 44px、文字竖排 | 数据表原语只认 `<table>`，漏掉 CBI 的 div 伪表格；单元格 `width:100%` + `word-break:break-word` | 识别 div 伪表格 + 统一滚动容器；单元格 `width:auto` + `min-width:96px`；`overflow-wrap:break-word` |
| E | 按钮下拉项对比度 1.18 | `color:inherit !important` 把墨黑强调色灌进 `ul.dropdown` | `> *:not(ul)` 去掉 `!important`，下拉项显式 `color:var(--wa-text)` |

修后实测：tooltip `188×120 visible`、图标 `24×24`、crontab 撑满、下拉项对比度 **15.25:1**、mount_option 单元格 `787×69`、日志轮询 tick 0→14 期间 `children=4 / toolbars=1 / bodies=1 / docH=1496` 恒定。

## 7. 新页面 / 新插件怎么接入

1. 尽量复用 LuCI 原生结构（`cbi-section`、`table`、`cbi-value`、`cbi-page-actions`）
2. 结构接近既有模式 → 标记器自动归类，无需写 CSS
3. 确实是新容器形态 → 在 `primitives.css` **新增一个原语**，并在 `theme.js` 加一条 `tagOnce` 映射
4. 只有当某页面组合特殊时，才在 `patterns.css` 加一条薄规则
5. 跑契约一致性检查 + 静态样本多分辨率验证

## 8. 验证方法

- 样本目录（Windows 工作区 `.workbuddy/cache/theme-preview/`）：`catalog.html`（原语目录）、`overview.html`、`logs.html`、`processes.html`、`forms.html`、`storage.html`、`hub/about.html`、`harness.html`
- `harness.html?page=<file>&theme=dark|light&w=1440` 可模拟指定宽度；`probe.js` 在页面内显示计算样式、尺寸、对比度
- 每轮至少验证 1920 / 1440 / 1024 / 768 / 390 五档 × 明暗，重点看：状态卡等高铺满、日志工具栏、表格列宽、浮层不裁切、按钮不换行
- 静态检查：7 个 CSS 括号配对、`node --check theme.js`、ucode `-c -T` 模板预检
