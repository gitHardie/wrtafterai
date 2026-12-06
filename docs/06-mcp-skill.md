# 06 MCP 与 Skill

> 包位置：`~/wrtafterai-package/wrtafterai-mcp/`，Go 实现，当前版本 **0.2.0**；配套 Skill `wrtafterai-mcp-skill-0.2.0.zip`。

## 1. 定位

让**本地 Agent**（WorkBuddy / Claude Code / Coze / 通用 MCP 客户端）通过配套 Skill 查询路由器状态，并在授权范围内执行常用管理操作。服务跑在路由器本体，不依赖外部云。

## 2. 服务与首启默认

`files/wrtafterai-mcp.uci-defaults`：

| 项 | 默认值 |
| --- | --- |
| 监听 | `0.0.0.0:8443`，TLS 关 |
| 域名 | `wrt.afterai`（含裸域 `wrt`），由 dnsmasq `address` 自动解析到 LAN IP |
| 审计 | `/tmp/wrtafterai-mcp/audit.jsonl` |
| 密钥 | **默认不预生成任何 token** |

另有 `files/wrtafterai-mcp.config`（server 段默认）、`files/wrtafterai-mcp.init`（init 脚本）、`root/`（LuCI 面板、rpcd ACL 等）、`htdocs/`（Skill 下载页资源）。

## 3. 工具集：44 个

| 类别 | 数量 | 说明 |
| --- | --- | --- |
| 只读查询 | 29 | 系统状态、网络、无线、客户端、连接数、流量、DHCP 租约、日志、磁盘等；0.2.0 新增 `disk_list` / `disk_smart` / `log_search` / `log_stats` |
| 受控写 | 15 | 服务、网络/WiFi、静态租约、MAC 拉黑、端口转发、DNS、主机名、UCI 白名单、磁盘挂载/卸载、配置回滚 |

完整清单见 `skill/src/references/tools.md`（与 zip 内一致，为 44 工具新版；旧 25 工具只存在于已删除的 0.1.0 包）。

## 4. 安全模型

- 注册时声明 `Spec{name, level, risk}`；`Guard.AddTool[In, Out]` 在调用前**真正执行** `policy.Allowed()`（历史上 `Allowed()` 定义了却从未被调用）
- 写工具统一三段式：**dry-run → `change_id` → `confirm=true`**；`change_id` 5 分钟有效且单次
- UCI 写入前备份 `/etc/config/<pkg>`，支持回滚
- 白名单限定可操作的 UCI 路径
- **不提供** shell、任意 UCI、reboot、格式化、apk 增删

## 5. Token 授权闭环（设计定义）

| 规则 | 行为 |
| --- | --- |
| 默认 | 无密钥 |
| 命名 | `^[A-Za-z0-9_]{1,32}$`，留空自动生成 `agent_xxxxxxxx`（UCI 节名不允许短横线） |
| 生成 | 写 UCI、即时生效、刷新可见；完整密钥**仅显示一次**且可一键复制 |
| 默认级别 | `write`（可选 `readonly`） |
| 吊销 | 即时失效 |
| 面板 | 「系统 → 管理权 → MCP 授权」；同页可下载随固件打包的多平台通用 Skill 包 |
| CLI | `wrtafterai-mcp token add/list/revoke`，新增/吊销同样即时生效 |

### 历史上修过的根因（避免回归）

1. UCI 节名短横线导致 `uci set` 直接 `Invalid argument`，实际没落库
2. `exec.Command("uci", ..., "key='hex'")` 传字面引号，密钥被存进值里 → 客户端认证失败
3. Go 服务只在启动时 `config.Load()`，token 增删不生效 → 新增 SIGHUP 热重载（`policy.ReplaceTokens` 加锁）
4. `pidof wrtafterai-mcp` 把执行 CLI 的自身 PID 一起返回，`Kill(self, SIGHUP)` 自杀 → 退出码 129，前端显示失败但 UCI 已写入；`daemonPids(out, self)` 排除自身
5. rpcd ucode 模块级 `const uci = cursor()` 缓存旧配置 → 改由 Go CLI `token list --json` 每次新进程读 UCI
6. `server.audit='1'` 被当路径 → 配置与 uci-defaults 统一改为 `/tmp/wrtafterai-mcp/audit.jsonl`，并兼容旧值

端到端验收标准：`before=401 → add → 405（已认证）→ revoke → 401`，`token list --json` 脱敏正确。

## 6. Skill 包（0.2.0）

`skill/` 目录：

```
build.sh / manifest.json
src/SKILL.md, README.md
src/config/{workbuddy.json, claude-code.mcp.json, coze.md, generic.json}
src/references/{tools.md, security.md}
src/scripts/configure.sh
wrtafterai-mcp-skill-0.2.0.zip      ← 随固件打包，LuCI 内下载
```

- 定位「仅固件 LuCI 内置下载，多平台通用包」，不做独立下载站
- `security.md` 已删除过期的「首启生成 `/root/wrtafterai-mcp-token.txt`」描述
- 新增工具时同步更新 `references/tools.md`、manifest、zip

## 7. 与主题 / Hub 的关系

- Hub 的「AI 工具」「技能库」两页从 `tools.json` / `skills.json` 读取介绍，指向 MCP 与 Skill
- MCP 授权面板在「系统 → 管理权」，快捷入口在 Hub 的 `quick-links.json`
- Skill 下载页属于固件内置能力，不依赖官网

## 8. 验收清单

- 首启无预置 token，UCI 中 `server` 段默认值正确，`wrt.afterai` 可解析
- 面板生成 → 复制完整密钥 → 客户端带 Bearer 认证成功 → 刷新可见脱敏记录 → 吊销后 401
- readonly / write 级别策略真正生效
- 写工具 dry-run / change_id / confirm 闭环，UCI 备份存在
- 审计日志写到 `/tmp/wrtafterai-mcp/audit.jsonl`
- Skill zip 内工具清单与代码注册一致（44）
