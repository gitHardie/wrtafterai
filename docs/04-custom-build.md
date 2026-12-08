# 04 自定义编译

想改默认 IP、主机名、内置软件、主题或版本代号，只需要改**一个配置文件**，再跑同一套脚本重新编译。

## 准备

```bash
git clone https://github.com/gitHardie/wrtafterai.git ~/wrtafterai
git clone https://github.com/gitHardie/wrtafterai-package.git ~/wrtafterai-package
```

编译环境需要 Linux（WSL 也可）与常规 OpenWrt 构建依赖（`build-essential flex bison gawk gettext` 等）。构建树会放在 `~/openwrt`，首次编译约需较长时间并下载源码。插件仓库通过 feed 挂进构建树：本地编译时脚本会自动把远程 feed 换成本地目录，改一处源码立即生效，无需先提交。

## 唯一配置源：`tools/wrtafterai.conf`

固件仓库里 `tools/wrtafterai.conf` 是所有默认配置的唯一来源。下面是最常改的项：

| 想改什么 | 改哪个变量 | 会影响到哪里 |
| --- | --- | --- |
| 默认管理 / preinit IP | `LAN_IP` | `.config.seed` 的 `CONFIG_TARGET_PREINIT_IP`；编译期注入上游 `config_generate` |
| 主机名 | `HOSTNAME` | 首启脚本写入 `/etc/config/system` |
| 发行版名 / 展示名 / 厂商 | `DIST_NAME` / `DISPLAY_NAME` / `MANUFACTURER` | 发行版 ID、GRUB 标题、登录横幅 |
| 版本代号 | `VERSION_TAG_MODE=auto`、`VERSION_TAG_OVERRIDE` | `CONFIG_VERSION_NUMBER`，进镜像文件名；`auto` 按编译季度算 `YYQn` |
| 内置软件 | `FEED_PLUGINS`、`DISK_TOOLS`、`NET_TOOLS`、`LOG_TOOLS`、`BASE_NET_TOOLS` | `.config.seed` 的 `CONFIG_PACKAGE_*` 清单 |
| 主题包 | `THEMES` | 哪些主题编进固件（全部都是可选包） |
| 出厂默认主题 | `DEFAULT_THEME` + `DEFAULT_THEME_MEDIAURL` | 首启脚本设置 `luci.main.mediaurlbase`，详见 [05 主题与界面](05-theme.md) |
| 分区大小 | `KERNEL_PARTSIZE` / `ROOTFS_PARTSIZE` | 内核 / rootfs 分区（MB） |
| 时区与 NTP | `TIMEZONE` / `ZONENAME` / `NTP_SERVERS` | 首启 UCI 配置 |
| 官网 / 仓库地址 | `DOMAIN` / `GITHUB_USER` / `VERSION_REPO` | 首页 URL、问题反馈地址、apk 源地址 |

`MCP_LISTEN`、`MCP_LAN_DOMAIN`、`MCP_TLS` 是文档对齐用的说明项；MCP 服务实际的首启默认值由插件包 `wrtafterai-mcp` 自己的 uci-defaults 固化。

## 改配置的三步

```bash
cd ~/wrtafterai
# 1. 编辑唯一配置源
vim tools/wrtafterai.conf
# 2. 重新生成 .config.seed、files/etc/banner、zzz-default-settings
bash tools/gen-config.sh
# 3. 校验生成物与配置一致（CI 也会做这一步）
bash tools/gen-config.sh --check
```

> **不要手改 `.config.seed` 或 `zzz-default-settings`**：它们是生成物，下次运行 `gen-config.sh` 会被覆盖，CI 的漂移检查也会拦截手改的结果。

### 例子：把默认 IP 与主机名换成自己的

```diff
-LAN_IP=192.168.31.100
-HOSTNAME=wrtafterai
+LAN_IP=192.168.10.1
+HOSTNAME=myrouter
```

保存后跑上面三步，再编译。IP 会同时体现在 preinit 地址、构建期注入的 `config_generate` 与文档所述管理地址里；主机名在首次启动时写入 UCI。

### 例子：精简内置软件、固定版本代号

把 `FEED_PLUGINS` 里不需要的条目删掉，把 `VERSION_TAG_MODE` 改成 `manual` 并填 `VERSION_TAG_OVERRIDE=27Q1`。主题与插件的自由组合见下一节。

## 开始编译

```bash
cd ~/wrtafterai
bash scripts/build-local.sh                      # 完整编译
bash scripts/build-local.sh --skip-download      # 源码已缓存，跳过下载
bash scripts/build-local.sh --skip-feeds         # 增量编译，跳过远程 feed 更新
bash scripts/build-local.sh --clean             # 先 make clean 再编译
```

脚本依次完成：准备基座 → 用本地目录挂 feed → 载入 `.config.seed` 并 `make defconfig` → 校验关键包与 Hub 内置文件（缺一即失败，不出残缺固件）→ ucode 模板语法预检 → 应用构建期自定义与 `files/` 覆盖层 → 编译 → 列出产物。

产出在 `~/openwrt/bin/targets/x86/64/`，主镜像是 `wrtafterai-<代号>-x86-64-generic-squashfs-combined-efi.img.gz`。

## 主题与插件怎么自由组合

- 主题全部是**可选包**：`THEMES` 里保留哪个就编译哪个，删掉 `luci-theme-wrtafterai` 也不会让编译失败，Hub 仍正常工作。
- 出厂默认主题由 `DEFAULT_THEME` + `DEFAULT_THEME_MEDIAURL` 决定；主题包只注册自己，不抢默认。这样可以用 `luci-theme-glass` 或上游 `luci-theme-bootstrap` 作默认主题。
- `wrtafterai-settings` 首启脚本设置默认主题时会先检查该主题的静态资源目录是否存在，指向被裁掉的主题不会发生。

## 构建时的两个约定

1. `files/` 覆盖层是编译期直接注入 rootfs 的内容（Hub 模板、菜单、ACL、静态资源与本地 JSON 回退），不是可卸载软件包；改这里的内容需要重新编译。
2. Hub 的**文案和条目**不需要重新编译：改官网数据即可在线生效，见 [06 Hub 内容更新](06-hub-content.md)。
