# 02 仓库架构与发布链路

## 1. 两个仓库

| 仓库 | Remote | 角色 | 主要内容 |
| --- | --- | --- | --- |
| `wrtafterai` | `https://github.com/gitHardie/wrtafterai.git` | **主仓 / 构建与内容** | `.config.seed`、`feeds.conf.default`、`tools/`、`scripts/`、`diy-part*.sh`、`files/`、`package/wrtafterai/`（Hub + settings）、`.github/workflows/build.yml`、`docs/` |
| `wrtafterai-package` | `https://github.com/gitHardie/wrtafterai-package.git` | **插件 / 主题 / MCP 仓** | `luci-theme-wrtafterai/`、`luci-theme-glass/`、`wrtafterai-mcp/`（含 Skill）、第三方插件适配（dockerman / netdata / openclash / softethervpn / vlmcsd）、`SYNC_LIST`、apk 兼容脚本、`.github/workflows/{build-test,sync}.yml` |

两仓是**同一个项目的两个仓库**，最终都会公开并持续维护。

## 2. feed 映射（最容易混淆的地方）

`feeds.conf.default`（主仓，唯一源）中：

| feed 名 | 本地编译（`build-local.sh`） | CI（`build.yml`） |
| --- | --- | --- |
| `wrtafterai` | `src-link wrtafterai ~/wrtafterai-package`（sed 替换 `src-git` 行） | `src-git wrtafterai https://github.com/gitHardie/wrtafterai-package.git` |
| `wrtafterai_local` | `src-link wrtafterai_local ~/wrtafterai/package/wrtafterai`（追加） | `src-link wrtafterai_local $GITHUB_WORKSPACE/package/wrtafterai`（追加） |
| `packages` / `luci` | `src-git ...;openwrt-25.12`（锁分支） | 同 |
| `routing` / `telephony` | `src-git ...;openwrt-25.12`（2026-12-05 起锁稳定分支） | 同 |
| `openclash` | `src-git ...^e553e82e...`（2026-12-05 起按 commit 绝对锁定 v0.48.002；上游只有 `master`） | 同 |

> **关键结论**：本地编译用 `src-link` 直接读工作树，**不要求提交**；CI 用 `src-git` 读 GitHub 远端，**只认已推送的提交**。2026-12-07 三处分支已推送、两仓已公开，因此主题 0.3.2、MCP 0.2.0、独立设计的新版 Hub 已进入 GitHub 远端；CI 目前受账号级 runner 分配限制（见 `07` 第 3 节），首个版本由发布 API 创建。

## 3. 文件归属规则（回应「需要同步的插件要更新到 package 仓库」）

| 内容类型 | 应放位置 |
| --- | --- |
| 构建配置、DIY 脚本、CI、banner、版本脚本、设计文档 | 主仓 `wrtafterai` |
| LuCI 主题（自研 / 回退）、MCP 服务与 Skill | `wrtafterai-package` |
| 从上游同步的第三方插件 + apk 兼容修复 | `wrtafterai-package`，由 `SYNC_LIST` + `sync-from-upstream.sh` 管理 |
| Hub 页面、ucode 模板、数据 JSON、首启 settings | 主仓 `package/wrtafterai/` |

**待收敛项（建议，未执行）**：目前自有包被拆成两个 feed（`wrtafterai` 与 `wrtafterai_local`）。长期可把 `package/wrtafterai/` 的 Hub/settings 也迁入 `wrtafterai-package`，统一成一个 `src-link wrtafterai`，减少一套索引与一套 CI 挂载逻辑。迁移时需同步改 `feeds.conf.default`、`build.yml`、`build-local.sh`、`.config.seed` 生成逻辑。

## 4. 三套 CI 工作流

| 工作流 | 仓库 | 触发 | 作用 |
| --- | --- | --- | --- |
| `build.yml` | 主仓 | 每月 1/15 日 02:00（北京）+ 手动（可选 clean） | 完整编译固件、生成 Release（`v26Q4`）、保留最近 10 个 Release |
| `build-test.yml` | package 仓 | push 到 main（Makefile / audit 脚本变更）+ 手动 | 逐包编译测试 `SYNC_LIST` 中的包，apk 审计门禁 |
| `sync.yml` | package 仓 | 每周一 11:00（北京）+ 手动 | 从 `kenzok8/small-package` 同步插件 → 清理移除包 → apk 自动修复 → 审计 → 提交推送 / 失败开 Issue |

`build.yml` 顺序：配置漂移检查 → 版本生成 → 环境 → 克隆 ImmortalWrt → 缓存 → 自定义 feeds → 配置 + 关键包校验 + `make download` + DIY_P2 + files → 编译 → Release。

## 5. ~~P0 隐患：同步流水线会删掉自研包~~（2026-12-05 已修复）

原 `sync.yml` 的 `Prune Removed Packages` 步骤定义了 `KEEP` 白名单却从未在循环里使用：

```bash
KEEP="SYNC_LIST:README.md:...:.github:.apk-whitelist"
for d in */; do
  pkg="${d%/}"
  if ! grep -qx "$pkg" SYNC_LIST; then
    rm -rf "$pkg"        # ← KEEP 定义了但循环里从未使用
  fi
done
```

`SYNC_LIST` 只列 6 个第三方包/主题，**`luci-theme-wrtafterai/`、`wrtafterai-mcp/` 不在其中，一旦 workflow 触发就会被 `rm -rf` 并可能自动提交删除**。本地 `sync-from-upstream.sh` 的 `PROTECT` 也只保护了 `wrtafterai-mcp` 一个。

**修复方式（本轮已改代码）**：两处统一改为「只 prune 明确登记在 `MANAGED` 中、且已从 `SYNC_LIST` 移除的同步包」，不再遍历删除所有目录。自研包与仓库基础设施不在 `MANAGED` 中，永远不会被误删。

```bash
MANAGED="luci-app-dockerman luci-app-netdata luci-app-openclash \
         luci-app-softethervpn luci-app-vlmcsd luci-theme-glass luci-app-xunlei"
for pkg in $MANAGED; do
  [ -d "$pkg" ] && ! grep -qx "$pkg" SYNC_LIST && rm -rf "$pkg"
done
```

只读模拟结果：唯一会被 prune 的是 `luci-app-xunlei`（它确实已从 SYNC_LIST 移除）；`luci-theme-wrtafterai`、`wrtafterai-mcp` 安全。按文件同步规则，本轮只做只读模拟、未删除任何目录；`luci-app-xunlei` 仍留在仓内，清单已列于 `07` 第 7 节。

## 6. 官网 `wrt.afterai.tech`（GitHub Pages）

- 定位：固件下载页 + 文档站 + Hub 动态内容主源；`CONFIG_VERSION_HOME_URL` 与 `CONFIG_VERSION_REPO` 指向它
- **现状（2026-12-06）**：站点与全部设计文档**都在主仓 `gh-pages` 分支**（orphan 分支，`bd44719`），`main` 分支已不含这些内容；**尚未推送、Pages 未启用**；`releases/25.12` apk 源仍未开放

| 文件（gh-pages 分支） | 作用 |
| --- | --- |
| `index.html` | 单文件首页：品牌 Hero、默认配置速查、能力矩阵、下载区、文档入口。明暗切换 + 记忆；品牌色墨 `#0B0E14` / 宣纸 `#F5F7FA` / 余烬橙 `#FF7A29` / 青蓝 `#2DD4FF` |
| `CNAME` | 自定义域名 `wrt.afterai.tech` |
| `.nojekyll` | 禁用 Jekyll，避免忽略静态资源 |
| `docs/*.md` + `docs/build-html.py` | 7 篇设计文档 + 索引 + 生成器（Markdown 是唯一源） |
| `docs/index.html` | 文档阅读版（生成物，因 Pages 采用分支部署必须入库） |
| `data/*.json` | 7 个 Hub 动态内容 JSON，**官网展示与 LuCI Hub 共用同一份** |

**部署方式**：采用 **Deploy from a branch（gh-pages / root）**，不使用 Actions 部署工作流（`pages.yml` 已删除）。内容不多，改 Markdown 后本地跑 `python3 docs/build-html.py docs/index.html` 再提交 gh-pages 即生效；改 `data/*.json` 直接提交即可，无需重编固件。

**下载区设计**：首页通过 GitHub Releases API 拉取最近 5 个 Release 的 `.img.gz` 资产；接口不可用或仓库尚未公开时回退为「前往 GitHub Releases」链接，不编造版本号。

**启用步骤（推送后）**：在仓库 Settings → Pages 选「Deploy from a branch → gh-pages / root」→ 配置 DNS：`wrt.afterai.tech` CNAME 指向 `gitHardie.github.io`。本地曾以静态服务验证 `/`、`/docs/`、`/CNAME`、`/.nojekyll` 均 200；**官网 JSON 的跨域响应头需 Pages 启用后实测**（固件内已有两级回退，不阻断使用）。

## 7. 当前未提交改动（稳定后必须推送）

**主仓（29 项）**：`.config.seed`、`README.md`、`diy-part1.sh`、`tools/*`、`scripts/version.sh`、`.github/workflows/build.yml`；Hub 大改（删除 `about.*`、`luasrc/*`，新增 `hub.css/hub.js`、`ucode/`、`root/`、4 个新 JSON）；删除旧 `default-settings/`，新增 `wrtafterai-settings/`；新增 `scripts/build-local.sh`。

**package 仓（31 项）**：MCP 大改（Go 源码 + 配置 + 新增 `disk.go/guard.go/write.go/logtools.go` 等）、新增 `wrtafterai-mcp/skill/` 与 `htdocs/`、Glass 菜单 `depends.uci`、新增整个 `luci-theme-wrtafterai/` 主题包、README/SYNC_LIST/审计脚本更新。

> 推送顺序建议：先推 `wrtafterai-package`（CI 用 `src-git` 拉它），再推 `wrtafterai`，最后手动触发一次 `build.yml` 验证 CI 产物与本地一致。

## 8. 「本地编译 → GitHub → CI → 官网」链路

```
本地工作树（两仓）
   │  git commit + push
   ▼
GitHub: gitHardie/wrtafterai + wrtafterai-package
   │  build.yml 用 src-git 拉 package 仓；src-link 挂主仓 package/wrtafterai
   ▼
GitHub Actions → 固件 / Release(v26Q4) / sha256sums
   │
   ▼
wrt.afterai.tech（Pages，待建）：下载页 + 文档 + apk 源
```

Hub 页面自身还走另一条内容链路：改 `data/*.json` → 推 GitHub → 固件内 Hub 从 GitHub raw 拉取（失败回退本地 JSON，缓存 6h），见 `05`。
