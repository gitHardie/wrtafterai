# 07 发布、验收与维护

## 1. 版本规则

| 项 | 规则 | 生成位置 |
| --- | --- | --- |
| `VERSION_NUMBER` | 季度代号 `YYQn`（如 `26Q4`），按编译日期自动算 | `scripts/version.sh` / `gen-config.sh` 的 `calc_version_tag` |
| `VERSION_CODE` | 编译日期 `YYYYMMDD`，区分同季度多次构建 | `scripts/version.sh` |
| 镜像文件名 | `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`（`CONFIG_VERSION_FILENAMES=y`，大写被 OpenWrt 转小写） | `.config.seed` |
| Release tag | `v26Q4`（`build.yml` 用 `v${{ VERSION_NUMBER }}`，**大小写与文件名不同**） | `.github/workflows/build.yml` |
| Release 名 | `WrtAfterAI v26Q4 (20261205)` | 同上 |
| 手动指定季度 | `VERSION_TAG_MODE=manual` + `VERSION_TAG_OVERRIDE=27Q1` | `tools/wrtafterai.conf` |

## 2. 发布流程

- **本地**：`bash scripts/build-local.sh --clean` → 核对 rootfs → 记录 SHA256
- **CI**：`build.yml` 每月 1 / 15 日 02:00（北京）自动编译两次（约每两周一次，日期固定便于记忆），或手动触发（可选 clean build）；产出 Release + `sha256sums.txt` + `version.txt`，`delete-older-releases` 保留最近 10 个
- **package 仓**：`build-test.yml` 做逐包编译测试与 apk 审计门禁；`sync.yml` 每周一 11:00 从上游同步插件（**见 P0 隐患，修复前不要触发**）

## 3. GitHub 推送与首版发布（2026-12-07 已执行）

已按顺序完成：

1. 推送 `wrtafterai-package` → `9b7ce16`（CI 用 `src-git` 拉它）
2. 推送 `wrtafterai/main` → `ff1a895`（中途一次 TLS 握手瞬时失败，重试成功；`gh-pages` 分支推送不受影响）
3. 推送 `gh-pages` → `0ca344f`（远端首个 gh-pages 分支，`-u origin gh-pages`）
4. 两个仓库由 private 改为 **public**（私有仓在 Free 计划下无法启用 Pages，且 CI 无凭据拉不到私有 package 仓）
5. 启用 GitHub Pages：`POST /repos/.../pages`，`source.branch=gh-pages`、`path=/`、`cname=wrt.afterai.tech`，状态 `built`；强制解析实测 `data/content.json` HTTP 200 + `access-control-allow-origin: *`
6. **发布首个版本**：因 CI 无法分配 runner（见下），改用发布 API 创建 [Release `v26Q4`](https://github.com/gitHardie/wrtafterai/releases/tag/v26Q4)（name `WrtAfterAI v26Q4 (20261207)`），上传 3 个固件镜像 + `sha256sums` + `version.txt`，共 5 个资产、约 384 MB，均 HTTP 201

### CI 现状（账号级限制，非代码缺陷）

`build.yml` 在公开前后多次 `workflow_dispatch` 触发，均在 **`Set up job` 阶段 6 秒内失败**、日志为空、`runner` 从未分配；`ubuntu-22.04` 与 `ubuntu-24.04` 两种标签相同，Actions 权限 `enabled=true`、`allowed_actions=all`，计费接口无查询权限。判断为账号级 Actions 额度 / runner 分配限制，需到 GitHub 账号 Billing → Actions 核查。已顺带把 runner 固定为 `ubuntu-24.04`（22.04 已进入弃用期）并补 `permissions: contents: write`（仓库默认 token 权限是 read，否则 Create Release 会失败）。

> 本地发布前置检查：`gen-config.sh --check`、CSS/JS/ucode/JSON 静态检查、增量编译 EXIT=0、squashfs 覆盖层 15/15 逐字节比对、真实 `feeds update` 拉取验证。

## 4. 长期维护节奏

| 频率 | 动作 |
| --- | --- |
| 每次设计变更 | 改 conf/源码 → `gen-config.sh` → 更新 `docs/` → 提交推送 |
| 内容更新 | 改 gh-pages 分支 `data/*.json`（文案在 `content.json`）→ 推 GitHub → 6h 内生效（无需重编固件）；Hub 版式独立，不随主题切换变化 |
| 每月 1/15 日 | CI 自动编译 |
| 每周一 11:00 | 自动同步插件（修复 P0 后） |
| 每月 / 上游有安全更新时 | `03` 的上游合并流程：fetch → 定性本地改动 → 清理可再生产物 → ff-only 合并 → `--clean` 完整编译 |
| 每季度 | 版本代号自动切换；核对 Release、官网下载页、apk 源 |

## 5. 实机验收清单（刷机后逐项）

- [ ] 默认管理地址 `http://192.168.31.100` 可访问，主机名 `wrtafterai`，root 密码为空
- [ ] 首次登录立即设置 root 密码；SSH 仅 LAN
- [ ] 默认主题为 `luci-theme-wrtafterai`，明暗切换正常
- [ ] 状态页（Overview）网络块、系统日志、进程列表、挂载点、磁盘页布局正常；tooltip 不被裁剪、按钮不换行
- [ ] Hub 四页面可打开，远程/本地数据、6h 缓存、空推广位隐藏正常
- [ ] Glass 设置页在默认主题下**不出现**，切到 Glass 才出现
- [ ] MCP 面板：无预置 token → 生成 → 客户端认证 → 吊销失效；Skill zip 可下载
- [ ] Tailscale 可登录并配置 exit node + subnet router
- [ ] 默认工具集齐全（diskman、SMART、nmap、rsyslog 等），SoftEther 未默认安装
- [ ] `sha256sums` 校验通过，sysupgrade 不回滚

## 6. 刷机失败 / 回滚（当前待解决问题）

2026-12-05 用户反馈新固件刷新失败回滚。已按 `03` 第 7 节执行一次「合并上游 + `--clean` 完整干净编译」，**编译成功（EXIT=0）**，新镜像 SHA256 `b1cea81c4e1700118f888bb5d69894f3522aa476c3ae5a495afbc7c6cb5e71a3`（131 MB，21:56）。这排除了增量残留与 apk 打包元数据不一致两类嫌疑。

2026-12-06 结构调整（Hub 内置化 + `main` 收敛）后再次 `--clean` 完整编译，**EXIT=0**，镜像 `c9e627e13926d09cda313234953b910f442f25fe61d03be254db8d186c7ebbf8`（131 MB，10:03）；`files/` 14 个覆盖层文件与镜像逐字节一致，独立 Hub apk 与 i18n 子包均为 0 个。

**仍需实机确认**：引导方式（EFI vs Legacy）、是否保留旧配置、目标磁盘容量与 4096 MB rootfs 分区、串口/控制台日志中的失败阶段。仅凭「回滚」无法定位到主题或业务代码，不要据此改动设计基线。建议先用**不保留配置**的全新写入方式验证新镜像。

## 7. 隐患与待办总表（2026-12-05 更新）

| 级别 | 项 | 状态 | 影响 / 下一步 |
| --- | --- | --- | --- |
| ~~P0~~ | `sync.yml` 的 Prune 步骤 `KEEP` 未生效，会 `rm -rf` 不在 `SYNC_LIST` 的自研包目录 | ✅ **已修复** | 改为 `MANAGED` 白名单机制，`sync.yml` 与 `sync-from-upstream.sh` 一致；只读模拟验证自研包安全 |
| ~~P0~~ | CI 用 `src-git` 拉 package 仓，~~两仓改动全部未推送~~ | ✅ **已推送并公开** | 主仓 `a3a684c`、package 仓 `9b7ce16`、`gh-pages` `0ca344f` 均已推送；两仓 `private=false`。首个版本 `v26Q4` 已由发布 API 发布（CI 受账号级 runner 限制，详见第 3 节） |
| ~~P1~~ | `LAN_IP` 在 `diy-part2.sh` 硬编码，未从 conf 读取 | ✅ **已修复** | 收敛为 `wrtafterai.conf` 单一源，注入失败即中止编译 |
| ~~P1~~ | README「密码为空」vs `build.yml` Release body「默认密码: password」 | ✅ **已修复** | 统一为「密码为空，首次登录立即设置」 |
| ~~P1~~ | `build.yml` 关键包校验缺 `luci-theme-wrtafterai` | ✅ **已修复** | 补齐为 6 项，与 `build-local.sh` 一致 |
| ~~P1~~ | `routing` / `telephony` / `openclash` feed 未锁分支 | ✅ **已锁定并验证** | `feeds.conf.default`：`routing`/`telephony` → `;openwrt-25.12`；OpenClash → `^e553e82e…`（v0.48.002，与原 master HEAD 相同）。真实 `feeds update` 拉取成功，HEAD 与锁定值一致 |
| ~~P2~~ | 官网 `wrt.afterai.tech` GitHub Pages 站点未建立 | ✅ **已启用，待 DNS CNAME** | 站点与文档在主仓 `gh-pages` 分支（含首页、`CNAME`、`.nojekyll`、`docs/index.html`、`data/*.json`），Deploy from a branch → `gh-pages` / root，状态 `built`、`cname=wrt.afterai.tech`；JSON 跨域头 `access-control-allow-origin: *` 已实测。仅余域名商侧 CNAME 指向 `gitHardie.github.io`；`releases/25.12` apk 源仍未开放 |
| P2 | 自有包分散在两个 feed（`wrtafterai` / `wrtafterai_local`） | ⬜ **待收敛（建议）** | Hub 已内置化，仅 `wrtafterai-settings` 仍挂 `wrtafterai_local`；迁入 package 仓可统一成一个 feed，涉及 4 处配置联动，需单独评估 |
| ~~P1~~ | `zzz-default-settings` 无条件写 `mediaurlbase`，与主题包 uci-defaults 冲突 | ✅ **已修复（`793d687`）** | 主题是可选包，硬写会在卸载主题后指向不存在的静态资源、且升级覆盖用户主题选择。改为由主题包 `30_luci-theme-wrtafterai` 单独负责（已注册 `luci.themes.WrtAfterAI` 且 `PKG_UPGRADE` 不覆盖） |
| P2 | `luci-app-xunlei` 残留 | ⬜ **保留未删** | 已从 `SYNC_LIST` 移除但目录仍在 package 仓；修复后的 prune 会正确处理它。本轮按文件同步规则只做只读模拟，未删除 |
| P2 | 主题 / MCP / Skill 版本号各自维护 | ⬜ **待办** | 发布前统一核对，必要时在 conf 中集中声明 |

**2026-12-07 追加**：主题 `0.3.2` 修掉无标题 CBI 字段的 200px 塌缩；Hub 建立独立 `hub-*` 设计体系（四色公共色板、自有原语、作用域 reset、div+role 容器、明暗与响应式），改用固定 `/luci-static/wrtafterai/` 资产路径，全部文案外置到 `content.json`；两端构建校验补该文件。Edge headless 跨 8 套主题 CSS + 无主题 CSS 实测版式一致；增量编译 EXIT=0，镜像 `82922414…`，覆盖层 15/15 逐字节一致。**首个版本发布前的本地验证已完成**，下一步按第 3 节顺序推送并由 `build.yml` 产出 `v26Q4` Release。

> 本轮（2026-12-05）已改 6 类；**2026-12-06 追加结构调整**：Hub 由独立包改为 `files/` 覆盖层内置（含 menu.d/ACL/ucode/静态资源）、`hub.js` 改为官网→GitHub raw→本地三级 JSON 加载、`gen-config.sh` 去掉两个包并重新生成三件套、两个构建脚本与 CI 增加 Hub 内置文件校验、官网与文档迁至 `gh-pages` 分支、`pages.yml` 删除、CI 改为每月 1/15 两次、README 精简、去掉 `zzz-default-settings` 的 `mediaurlbase` 硬写。**结构调整后的 `--clean` 完整编译（EXIT=0，`c9e627e…`，14/14 覆盖层进镜像）与 `793d687` 的增量复验（EXIT=0，`4cf81d4c…`）均已通过**，当前镜像为最终可测基线。**未做**：域名商侧 DNS CNAME、实机刷机验收、CI Actions 额度核查。

## 8. 文档维护约定

- 每轮实机验收后回来勾选第 5 节并更新已修复项
- 每次解决 P0/P1 后把对应行移到「已修复」并注明版本
- 新增设计能力时，先判断归属（产品基线 / 主题 / Hub / MCP / 构建），写到对应文档，再改代码
- `docs/` 与主仓代码一起推送，官网以本目录为唯一文档源
