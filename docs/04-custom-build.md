# 04 自定义编译

WrtAfterAI 是完整 OpenWrt 25.12 源码树，自带产品层与默认配置，按标准流程编译即可，不需要额外脚本。

## 准备

```bash
git clone https://github.com/gitHardie/wrtafterai.git
cd wrtafterai
./scripts/feeds update -a
./scripts/feeds install -a
make menuconfig
make -j$(nproc)
```

- 环境：Linux（WSL 也可，需从 `PATH` 移除 Windows 目录），安装常规构建依赖（`build-essential flex bison gawk gettext libncurses-dev python3` 等），以普通用户执行，路径不含空格与中文。
- `feeds.conf.default` 已包含 WrtAfterAI 插件 feed，标准 feeds 流程会自动拉取四个自有包。
- 仓库内建完整 `.config`，默认已选中 WrtAfterAI 全部组件；`make menuconfig` 可直接增删，改完重新 `make`。
- 产物在 `bin/targets/x86/64/`，主镜像为 `wrtafterai-26q4-x86-64-generic-squashfs-combined-efi.img.gz`；增量编译直接 `make`，全量重编先 `make clean`。

## 改默认值

| 想改什么 | 改哪里 |
| --- | --- |
| 内置软件、驱动、主题 | `make menuconfig`，保存后写回 `.config` |
| 默认管理 IP、主机名与网络配置 | `files/bin/config_generate`、`package/wrtafterai/wrtafterai-settings/files/zzz-default-settings` |
| 默认主题 | `package/wrtafterai/wrtafterai-settings/files/zzz-default-settings` 中的 `luci.main.mediaurlbase` |
| 首启数据分区、本地 DNS 守卫 | `package/wrtafterai/wrtafterai-settings/files/` |
| Hub 界面与内容 | `files/www/luci-static/wrtafterai/`、`files/usr/share/ucode/luci/` |
| 版本代号、发版号、工具数量 | `files/www/luci-static/wrtafterai/data/versions.json`（与官网 `data/versions.json` 同步） |

`files/` 是标准覆盖层，编译时会原样覆盖到 rootfs；产品改动集中在这一层，不修改上游高频文件，因此每两周同步上游更新时几乎不产生冲突。

## 自动编译与发布

仓库 `.github/workflows/build.yml` 每月 1 / 15 日（北京时间 02:23）按上述标准流程自动编译并发布到 Releases；也可在 Actions 手动触发，支持 `dry_run` 仅验证编译。CI 会校验关键包与 Hub 内置文件，缺一即失败，不会产出残缺固件。

主题是可选包，见 [05 主题与界面](05-theme.md)。
