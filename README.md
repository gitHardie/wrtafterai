# WrtAfterAI

AI 驱动的家庭智能路由器固件。基座 **ImmortalWrt 25.12**（OpenWrt 25.12 生态，**apk 原生包管理**，opkg 已被上游移除）。

> 主页: https://wrt.afterai.tech ｜ 插件仓库: [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package)
> wrtafterai, based on ImmortalWrt (OpenWrt). GPLv2, 源码开放。

## 特性

- ImmortalWrt 25.12 基座，现代化 ucode/LuCI 栈，无 opkg 时代遗留
- 全 apk 包管理，自有 feed 审计流水线（同步 → 自动修复 → 审计门禁 → 编译测试）
- 集成 OpenClash、Docker、Netdata、SoftEtherVPN、VLMCSD、Glass 主题
- `wrtafterai-settings` 首启配置包 + `tools/wrtafterai.conf` 清单驱动配置（单一配置源）
- attendedsysupgrade 就绪（25.12 默认内置）
- 默认 LAN IP `192.168.31.100`，SSH 仅 LAN 监听

## 目录结构

```
├── .config.seed                        # 编译配置（由 tools/gen-config.sh 生成）
├── feeds.conf.default                  # ImmortalWrt 25.12 生态 + 自有 feed
├── diy-part1.sh / diy-part2.sh         # 构建期自定义（仅限 config_generate 级系统修改）
├── files/
│   ├── etc/banner                      # 登录横幅
│   └── etc/apk/                        # （规划中）自有 apk 源与签名公钥
├── package/wrtafterai/
│   ├── default-settings/               # wrtafterai-settings 首启配置包（zzz-default-settings）
│   └── luci-app-wrtafterai/            # "关于 WrtAfterAI" 页面（动态 JSON 内容，国际化）
├── tools/
│   ├── wrtafterai.conf                 # 配置清单（唯一配置源）
│   └── gen-config.sh                   # 生成/校验 .config.seed + banner + zzz-default-settings
├── scripts/
│   ├── version.sh                      # 版本号 YY.ww
│   └── update-feeds.sh
└── .github/workflows/build.yml         # 每周自动编译 + Release
```

## 修改配置的正确姿势

所有品牌/网络/分区/NTP/主题配置集中在 `tools/wrtafterai.conf`，改完执行：

```bash
bash tools/gen-config.sh          # 重新生成 .config.seed / banner / zzz-default-settings
bash tools/gen-config.sh --check  # 校验是否漂移（CI 构建前也会自动校验）
```

直接手改 `.config.seed` 会被 CI 的漂移检查拦截。

## 构建

- **CI**: 每周一自动编译，产物发布到 GitHub Releases（`vYY.ww`）
- **本地**: 克隆 immortalwrt `openwrt-25.12` → 应用 feeds.conf.default → `diy-part*.sh` → `make -j$(nproc)`

## 自有 apk feed（规划中）

25.12 路由器端包管理为 apk，自有源 = 仓库服务器 + 签名密钥：

1. 签名密钥：`openssl genrsa -out wrtafterai.pem 2048`；公钥放固件 `files/etc/apk/keys/wrtafterai.pub`，私钥存 CI secrets 与 feed 服务器
2. feed 源地址：`https://wrt.afterai.tech/releases/25.12`（写入 `CONFIG_VERSION_REPO`）
3. 路由器端自定义源：`/etc/apk/repositories.d/customfeeds.list`
4. 参考：OpenWrt [opkg-to-apk cheatsheet](https://openwrt.org/docs/guide-user/additional-software/opkg-to-apk-cheatsheet)

## 从 rclaw 迁移的变更（2026-10-07）

- 改名 rclaw → **wrtafterai**，与 AfterAI 品牌统一；域名 wrt.afterai.tech
- 基座 coolsnowwolf/lede → **ImmortalWrt 25.12**；发行版信息改由 `CONFIG_VERSION_*` 原生生成（废除 sed openwrt_release）
- 移除 `luci-app-xunlei`（闭源无维护，apk 下不可靠适配）
- luci-app-wrtafterai 移入 `package/` 构建树；新增 `+luci-compat` 依赖
- 旧 RClaw 设备升级：DISTRIB_ID 已变更，attendedsysupgrade 无法跨发行版识别，需手动刷机一次

## 商标与许可

wrtafterai 是独立发行版名称，基于 ImmortalWrt/OpenWrt 构建；不使用 OpenWrt 官方 logo。构建系统与组件遵循其原始许可证（GPLv2 等），固件源码全部开放。
