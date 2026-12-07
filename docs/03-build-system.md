# 03 构建系统

## 1. 一键编译：`scripts/build-local.sh`

本地编译入口，**不带参数即完整编译**。七个步骤及保护：

| 步骤 | 做什么 | 失败保护 |
| --- | --- | --- |
| 0 环境自检 | 检查两仓存在、打印 CPU/内存/磁盘 | 缺仓库直接退出 |
| 1 基座 | `~/openwrt` 不存在则 `git clone --depth 1 -b openwrt-25.12` | — |
| 2 feeds | 从主仓复制 `feeds.conf.default`，把 `src-git wrtafterai` 改成本地 `src-link`，追加 `wrtafterai_local`；`feeds update -a`（重试 3 次）+ `feeds install -a` | 更新失败重试 3 次后退出 |
| 3 配置 | 复制 `.config.seed` → `.config`，跑 `diy-part1.sh`，`make defconfig` | 缺依赖静默丢弃由步骤 4 兜住 |
| 4 关键包校验 | 逐个 `grep CONFIG_PACKAGE_<pkg>=y` | 任一缺失立即失败，不出残缺固件 |
| 5 ucode 预检 | 用 target ucode + musl 加载器编译两仓所有 `.ut`/`.uc` | 语法错误直接失败 |
| 6 构建期修改 | `diy-part2.sh`、`cp files/`、可选 `make clean` | — |
| 7 编译 | `make download -j8` → `make -j$(nproc)`，失败转 `make -j1 V=s` | 单线程输出详细日志 |

本地校验 5 个关键包（`luci-theme-wrtafterai`、`wrtafterai-settings`、`tailscale`、`luci-app-tailscale-community`、`wrtafterai-mcp`）＋ 4 个 Hub 覆盖层文件（ucode 模板、menu.d、rpcd ACL、`hub.js`）。Hub 自 2026-12-06 起不是包。

### 参数语义

| 参数 | 含义 | 使用时机 |
| --- | --- | --- |
| （无） | 完整编译：feeds 全量更新 + 全量 make | 首次、合并上游后、发布前 |
| `--skip-download` | 跳过 `make download`（`dl/` 已缓存） | 网络差但源码包齐全 |
| `--skip-feeds` | **跳过远程 feeds 更新**，只刷新两个本地 src-link 索引 | 快速增量迭代主题/Hub |
| `--clean` | 步骤 6 末尾 `make clean`，清 `build_dir/target-*` 与 `bin/` 后全量重编 | 怀疑增量残留、排查固件异常 |

> `--clean` 会删掉 `bin/` 里的旧镜像。**执行前先把现有镜像备份到构建树之外**（如 `~/firmware-backup/<日期>-<版本>/`）。`make clean` 不清 `staging_dir` / toolchain，需要更彻底时才用 `make dirclean`。

## 2. 单一配置源：三件套

`tools/wrtafterai.conf` → `bash tools/gen-config.sh` 生成：

| 生成物 | 作用 |
| --- | --- |
| `.config.seed` | 编译配置（目标平台、分区、版本代号、包清单、主题、MCP、Tailscale） |
| `files/etc/banner` | 登录 banner |
| `package/wrtafterai/wrtafterai-settings/files/zzz-default-settings` | 首启 UCI：主机名、时区/NTP、默认主题、dropbear 仅 LAN、Tailscale 默认值 |

- 三者头部都标注「由 `gen-config.sh` 生成，勿手改」
- `bash tools/gen-config.sh --check` 只校验一致性，CI 的 Config Drift Check 用它防手工漂移
- 版本算法：`scripts/version.sh` 与 `gen-config.sh` 的 `calc_version_tag` 保持一致，`VERSION_NUMBER=YYQn`、`VERSION_CODE=YYYYMMDD`

**已消除的例外**：`diy-part2.sh` 早期硬编码了默认 IP，2026-12-05 已改为运行期 `source tools/wrtafterai.conf` 读取 `LAN_IP`，三条注入路径现在共用同一个配置源；注入失败会让编译直接失败。

## 3. DIY 脚本职责边界

| 脚本 | 时机 | 允许修改 | 原则 |
| --- | --- | --- | --- |
| `diy-part1.sh` | feeds 更新后、`make defconfig` 前 | 上游 feed 的 Makefile（当前仅 rust 的 `llvm.download-ci-llvm=false`，规避 CI 制品 404） | 构建期补丁，不改自有仓库源码 |
| `diy-part2.sh` | 下载后、编译前 | `package/base-files/files/bin/config_generate` 的默认 LAN IP（值来自 `wrtafterai.conf`） | 只做必须发生在构建期的系统级修改；注入失败即中止编译；主机名/主题等交给 `zzz-default-settings` |

`files/` 目录当前只有 `etc/banner`，**不注入任何网络配置**——刷机后起不来的注入类风险为零。

## 4. ucode 预检为什么必须有

LuCI 的 `.ut` 模板在**浏览器请求时**才由 ucode 编译，固件编译期发现不了语法错误（历史上因 JS 的 `for...of` 与正则 `/m` 修饰符导致 About 页 500）。预检用 target 侧 `ucode` 二进制 + musl 加载器静态编译，并用 `pick_ucode()` 逐个 `-e 'print(1)'` 实测挑出可运行的那个（排除 `ipkg-*` 打包中间产物误报）。

## 5. 上游合并流程（2026-12-05 实操，可复用）

本地 `~/openwrt` 是 `--depth 1` 浅克隆，`origin/openwrt-25.12` 只是本地缓存引用，判断"上游有没有更新"必须先 fetch。

```
1) git -C ~/openwrt fetch origin openwrt-25.12
2) git rev-list --left-right --count HEAD...origin/openwrt-25.12   # 看是否落后
3) git status --porcelain                                          # 给本地改动定性
4) 可再生改动（feeds.conf.default / config_generate / uc.out）全部丢弃：
   git checkout -- <files>; rm -f uc.out
   —— 这些是 build-local.sh / diy-part2.sh 每次编译重新生成的，不是设计定义
5) git merge --ff-only origin/openwrt-25.12
6) 验证工作树干净、补丁目标恢复为上游原值（编译时会重新注入）
7) bash scripts/build-local.sh --clean                             # 完整干净编译
```

**绝不能丢的**：两个项目仓库里的任何未提交改动——它们才是设计定义。合并只发生在 `~/openwrt`（第三方基座），且只清理可再生产物。

本次合并 `b1088b5`(11-24) → `7e9c221aed`(12-03)，实际改动集中在 dnsmasq 一批 CVE 补丁、ppp 修复、`include/package-pack.mk`（apk 打包元数据），未触碰 `config_generate` / `feeds.conf.default`，因此零冲突。

### 合并后完整编译结果（2026-12-05 21:56，✅ 成功）

`bash scripts/build-local.sh --clean` 完整干净编译，**退出码 0**。日志：`~/WorkBuddy/.../.workbuddy/cache/build-0.3.1-full-upstream.log`。

| 项 | 结果 |
| --- | --- |
| 上游版本 | `7e9c221aed`（12-03） |
| DIY Part 2 / IP 注入 | `[OK] 默认 IP = 192.168.31.100`；构建树 `config_generate:166` 确认为 `192.168.31.100` |
| 关键包校验 | 6/6 通过（`luci-app-wrtafterai`、`luci-theme-wrtafterai`、`wrtafterai-settings`、`tailscale`、`luci-app-tailscale-community`、`wrtafterai-mcp`）——**结构调整前基线** |
| ucode 预检 | 10 个模板/脚本语法通过 |
| 主要镜像 | `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`，131 MB |
| SHA256 | `b1cea81c4e1700118f888bb5d69894f3522aa476c3ae5a495afbc7c6cb5e71a3` |
| 关键 apk | `luci-app-wrtafterai-1.1.0-r1`、`luci-theme-wrtafterai-0.3.1-r1`、`wrtafterai-settings-1.0.0-r1`、`tailscale-1.104.1-r1`、`wrtafterai-mcp-0.2.0-r1` 全部产出——**结构调整前基线**；新基线不再产出 `luci-app-wrtafterai` apk |

日志尾部大量 `WARNING: Makefile ... has a dependency on 'xxx', which does not exist`（batman-adv / olsr / bmx7 / mesa 等未选包）是 `feeds install -a` 的**常规噪音**，不阻断构建，见第 6 节坑清单。

> 这次编译回答了「补丁目标恢复」的疑问：构建树里的 `config_generate` 合并后确实是上游原值，但 diy-part2 在步骤 6 重新注入，产物与镜像中的默认 IP 均为 `192.168.31.100`。

### 结构调整后完整编译结果（2026-12-06 10:03，✅ 成功）

`bash scripts/build-local.sh --clean` 完整干净编译，**退出码 0**，耗时约 42 分钟。日志：`~/WorkBuddy/.../.workbuddy/cache/build-20261206-overlay.log`。

| 项 | 结果 |
| --- | --- |
| 关键包校验 | 5/5 通过（`luci-theme-wrtafterai`、`wrtafterai-settings`、`tailscale`、`luci-app-tailscale-community`、`wrtafterai-mcp`）＋ 4 个 Hub 覆盖层文件就位 |
| ucode 预检 | 10 个模板/脚本语法通过 |
| DIY Part 2 / IP 注入 | `[OK] 默认 IP = 192.168.31.100（来源 tools/wrtafterai.conf）`；镜像内 `config_generate:166` 一致 |
| 主要镜像 | `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`，131 MB |
| SHA256 | `c9e627e13926d09cda313234953b910f442f25fe61d03be254db8d186c7ebbf8` |
| 关键 apk | 5 个全部产出；**`luci-app-wrtafterai` 与 `luci-i18n-wrtafterai-zh-cn` 均为 0 个**，Hub 已不再是包 |
| 覆盖层进镜像 | `files/` 14 个文件与 squashfs 镜像内**逐字节一致（14/14）**，含 `hub.ut`、menu.d、rpcd ACL、`hub.css/js/logo.svg` 与 7 个 JSON |

> ⚠️ **覆盖层必须比镜像，不能比 `staging_dir/target-*/root-x86`**。
> `include/image.mk:423` 的 `$(call prepare_rootfs,$(mkfs_cur_target_dir),$(TOPDIR)/files)` 说明 `files/` 是在 **mkfs 生成镜像阶段**才注入的；`staging_dir/root-x86` 只含 apk 安装内容，比它会得到「14/14 缺失」的假阴性。
> 正确做法：`gzip -dc <squashfs-rootfs.img.gz> > /tmp/rootfs.img` → `unsquashfs -q -f -d /tmp/x /tmp/rootfs.img` → 逐一 `cmp` 与 `files/` 比对。注意 `unsquashfs` 对设备节点等常返回退出码 2 但文件已完整解出，不要据此判失败。

### 增量复验（2026-12-06 10:12，✅ 成功）

`793d687` 去掉 `zzz-default-settings` 的 `mediaurlbase` 硬写后，跑 `build-local.sh --skip-download --skip-feeds`，**EXIT=0**，耗时 5 分钟，镜像 SHA256 `4cf81d4c727f1e3ae3a18682a260ae4074c2e1389c349c51c3b8b3004640220f`（131 MB）。日志：`~/WorkBuddy/.../.workbuddy/cache/build-20261206-incremental.log`。

解包 squashfs 复核：首启脚本与源码**逐字节一致**、其中 `set luci.main.mediaurlbase` 出现 **0 次**；`30_luci-theme-wrtafterai` 仍在并注册 `luci.themes.WrtAfterAI`（`PKG_UPGRADE` 不覆盖）；覆盖层 14/14 一致；镜像内 `config_generate:166` 仍为 `192.168.31.100`；独立 Hub apk 仍为 0 个。出厂 `/etc/config/luci` 的 `mediaurlbase` 是上游 `bootstrap`，全新刷机时由主题包 uci-defaults 设为 `wrtafterai`。

## 6. 已知坑清单

| 坑 | 表现 | 处理 |
| --- | --- | --- |
| `--skip-feeds` 漏编新包 | src-link 新增包不在旧索引中，`make defconfig` **静默丢弃** | 脚本已在该分支显式 `feeds update wrtafterai` + `wrtafterai_local`，并加关键包校验 |
| rust CI 制品 404 | `rust` 在 host 阶段失败 | `diy-part1.sh` 改 `download-ci-llvm=false`（从源码编 LLVM，首次约 20–40 分钟） |
| ~~feed 未锁分支~~ | ~~`routing` / `telephony` / `openclash` 没写 `;openwrt-25.12`，`feeds update -a` 可能拉到不兼容版本~~ | ✅ **2026-12-05 已锁定**：`routing` / `telephony` 加 `;openwrt-25.12`；OpenClash 上游只有 `master`，改用 `^commit` 绝对锁定到 `e553e82e01c697aefbe1555261a503f425e00ccd`（v0.48.002，与该日 master HEAD 相同，零代码变更）。已用真实 `scripts/feeds update` 验证三者可拉取且 HEAD 与锁定值一致：`bfe1c69` / `c58ec5a` / `e553e82`。升级时只改 `feeds.conf.default` |
| `make defconfig` 静默丢弃 | 依赖缺失的包不报错、直接消失 | 关键包校验是唯一可靠兜底，新增自有包必须加进校验列表 |
| 覆盖层验证比错对象 | 比 `staging_dir/root-x86` 得到「文件全缺失」的假阴性 | `files/` 在 mkfs 阶段注入，只能解包 squashfs 镜像比对，见第 5 节 |
| ucode 预检误报 | `ipkg-*/` 打包中间产物缺库 | `pick_ucode()` 实测挑选 |
| chroot 测试残留 | `package/cleanup` 失败、rootfs 被删空 | 用 `wsl -u root rm -rf /tmp/.uci/*`，检查无残留挂载 |
| `set -euo pipefail` | `VAR=$(func)` 中 func 返回 1 直接退出 | 写 `VAR=$(func || true)` |
| 日志里 `WARNING: ... dependency does not exist` | batman-adv / olsr / bmx7 等未选包的依赖噪音 | 不阻断构建，忽略 |

## 7. 刷机失败 / 回滚排查清单

用户反馈「固件刷新失败回滚」时按顺序排查，**不要默认归咎于主题或业务代码**：

1. **镜像与引导方式是否匹配**：`combined-efi.img.gz` 用于 UEFI；Legacy BIOS 设备要用 `combined.img.gz`。这是 x86 最常见的刷完起不来原因。
2. **是否保留了旧配置**：sysupgrade 保留配置可能与新版 UCI/包结构冲突，先试不保留配置。
3. **分区布局**：`CONFIG_TARGET_ROOTFS_PARTSIZE=4096`（4 GiB）。若目标磁盘小于固件所需或旧固件分区尺寸不同，写入/挂载会失败。
4. **apk 元数据一致性**：上游 `include/package-pack.mk` 的 `create CONTROL before writing files-sha256sum` 类修复与 apk 打包相关；长期用 `--skip-feeds` 增量编译可能让 rootfs 混入不一致的包元数据 → 首启服务异常。合并上游 + `--clean` 完整重编是标准排除手段。
5. **看串口/控制台日志**：确认是引导阶段、挂载阶段还是服务阶段失败；仅凭「回滚」无法定位。
6. **校验值**：刷前核对 `sha256sums`，排除下载/写入损坏。

## 8. 产物与核验

- 输出目录：`~/openwrt/bin/targets/x86/64/`
- 主要镜像：`wrtafterai-<季度>-x86-64-generic-squashfs-combined-efi.img.gz`（另有非 EFI、`rootfs.img.gz`、`kernel.bin`、`rootfs.tar.gz`、`.manifest`、`sha256sums`）
- 核验：主题版本文件、7 个 CSS 与 `theme.js`、`hub.js`、Glass 菜单 `depends.uci` 是否与源码逐字节一致（`cmp`），并记录 SHA256。
- 2026-12-07 增量复验：`build-local.sh --skip-download --skip-feeds` EXIT=0，`wrtafterai-26q4-...-combined-efi.img.gz` SHA256 `829224147dc1186bc003371fb0bc9e1ad988288fa141154ef007ea59aab72e0f`；解包 squashfs 后 **Hub 覆盖层 15/15 逐字节一致**（新增 `data/content.json`），镜像内 `hub.ut` 已改用固定 `/luci-static/wrtafterai/` 资产路径，主题版本 0.3.2。关键文件校验从 4 个 Hub 内置文件增加到 5 个（含 `content.json`）。
