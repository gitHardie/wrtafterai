# WrtAfterAI 使用与定制文档

WrtAfterAI 是一套基于 ImmortalWrt 25.12 的 x86/64 路由器固件。这里只写两件事：**怎么用**，以及**怎么按自己的需要重新编译**。

## 我该看哪几篇

**只想下载固件直接用** → [下载与首次上手](02-getting-started.md) → [主要功能](03-features.md) → [MCP 与 Skill](07-mcp-skill.md)

**想自己定制编译** → [自定义编译](04-custom-build.md) → [主题与界面](05-theme.md) → [Hub 内容更新](06-hub-content.md)

| 文档 | 回答什么问题 |
| --- | --- |
| [01 项目介绍与设计理念](01-overview.md) | 为什么做这套固件，它和上游 ROM 的区别，设计上坚持什么 |
| [02 下载与首次上手](02-getting-started.md) | 下哪个镜像、怎么写入、默认地址与密码、第一次该做什么 |
| [03 主要功能](03-features.md) | 固件里到底装了什么，自有能力与插件仓库各有哪些 |
| [04 自定义编译](04-custom-build.md) | 改 IP / 主机名 / 版本 / 包清单在哪个文件，怎么重新编译 |
| [05 主题与界面](05-theme.md) | 主题是可选包，怎么换默认主题、怎么裁掉 |
| [06 Hub 内容更新](06-hub-content.md) | 三页内容怎么改，改哪里能不重刷固件就生效 |
| [07 MCP 与 Skill](07-mcp-skill.md) | 怎么让本地 Agent 管理路由器，令牌与权限怎么用 |

## 30 秒速查

- 官网：https://wrt.afterai.tech ｜ 固件仓库：https://github.com/gitHardie/wrtafterai ｜ 插件仓库：https://github.com/gitHardie/wrtafterai-package
- 默认管理地址 `http://192.168.31.100`，主机名 `wrtafterai`，出厂 root 密码 `afterai`（**首次登录请立即修改**）
- 当前正式版本 `26Q4`，版本代号按编译季度自动生成（YYQn），会进镜像文件名
- 只支持 `x86/64` generic，包管理是 **apk**（上游 25.12 已移除 opkg）
- 所有可改的默认配置集中在固件仓库 `tools/wrtafterai.conf`

## 阅读版

`build-html.py` 会把本目录的 Markdown 生成一份单文件交互式 HTML（章节导航、明暗切换、全文搜索），便于离线阅读：

```bash
python3 docs/build-html.py docs/index.html
```

HTML 是生成物，Markdown 才是唯一源。
