# 04 自定义编译

想改默认 IP、主机名、内置软件、主题或版本代号，只需要改**一个配置文件**，再跑同一套脚本重新编译。

## 准备

```bash
git clone https://github.com/gitHardie/wrtafterai.git
git clone https://github.com/gitHardie/wrtafterai-package.git
```

编译环境需要 Linux（WSL 也可）与常规 OpenWrt 构建依赖（`build-essential flex bison gawk gettext` 等）。构建树放在 `~/openwrt`，首次编译需下载源码，耗时较长。插件仓库通过 feed 挂进构建树：本地编译时脚本会自动用本地目录替换远程 feed，改一处源码立即生效，无需先提交。

## 唯一配置源：`tools/wrtafterai.conf`

所有默认配置集中在这个文件，最常改的项：

| 想改什么 | 变量 |
| --- | --- |
| 默认管理 / preinit IP | `LAN_IP` |
| 主机名 | `HOSTNAME` |
| 版本代号 | `VERSION_TAG_MODE` / `VERSION_TAG_OVERRIDE` |
| 内置软件 | `FEED_PLUGINS` / `DISK_TOOLS` / `NET_TOOLS` / `LOG_TOOLS` |
| 主题与默认主题 | `THEMES` / `DEFAULT_THEME` / `DEFAULT_THEME_MEDIAURL` |
| 分区大小 | `KERNEL_PARTSIZE` / `ROOTFS_PARTSIZE` |
| 时区与 NTP | `TIMEZONE` / `ZONENAME` / `NTP_SERVERS` |

版本号、发版号与工具数量的唯一源是 `tools/versions.json`；改版本只改这个文件，再跑 `python3 tools/check-versions.py --sync`。

## 改配置与编译

```bash
cd ~/wrtafterai
vim tools/wrtafterai.conf          # 1. 编辑配置源
bash tools/gen-config.sh           # 2. 重新生成编译配置
bash tools/gen-config.sh --check   # 3. 校验（可选）
bash scripts/build-local.sh        # 4. 编译
```

常用编译参数：

```bash
bash scripts/build-local.sh --skip-download   # 源码已缓存，跳过下载
bash scripts/build-local.sh --skip-feeds      # 增量编译，跳过远程 feed 更新
bash scripts/build-local.sh --clean           # 先 make clean 再编译
```

编译脚本会自动校验关键包与内置文件，缺一即失败，不会产出残缺固件。

## 产物

在 `~/openwrt/bin/targets/x86/64/`，主镜像为 `wrtafterai-<季度代号>-x86-64-generic-squashfs-combined-efi.img.gz`。CI 每月 1 / 15 日自动编译并发布到 Releases，也可手动触发全量重编。

主题是可选包，`THEMES` 里保留哪个就编译哪个；出厂默认主题由 `DEFAULT_THEME` 决定，已装设备可在 LuCI「系统 → 语言与界面」随时切换。详见 [05 主题与界面](05-theme.md)。
