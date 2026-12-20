# WrtAfterAI 使用手册

WrtAfterAI 是一套开箱即用的 x86/64 路由固件。这本手册只讲两件事：**怎么用**，以及**怎么按自己的需要重新编译**。

## 我该看哪几篇

**下载固件直接用** → [下载与首次上手](02-getting-started.md) → [主要功能](03-features.md) → [网络调度](08-network-scheduler.md) → [MCP 与 Skill](07-mcp-skill.md)

**自己定制编译** → [自定义编译](04-custom-build.md) → [主题与界面](05-theme.md)

| 文档 | 回答什么问题 |
| --- | --- |
| [01 项目介绍](01-overview.md) | 这套固件是什么，适合谁，有什么特点 |
| [02 下载与首次上手](02-getting-started.md) | 下哪个镜像、怎么写入、默认地址与密码、第一次该做什么 |
| [03 主要功能](03-features.md) | 固件里有哪些能力，各自在哪里用 |
| [04 自定义编译](04-custom-build.md) | 改 IP / 主机名 / 版本 / 包清单在哪个文件，怎么重新编译 |
| [05 主题与界面](05-theme.md) | 换默认主题、换界面风格 |
| [06 Hub 内容更新](06-hub-content.md) | 内容中心的三页怎么更新（维护者参考） |
| [07 MCP 与 Skill](07-mcp-skill.md) | 让本地 Agent 管理路由器，令牌与权限怎么用 |
| [08 网络调度](08-network-scheduler.md) | 流量走向怎么看、某台设备访问过什么、AI 能帮什么忙 |

每次发版更新了什么，见 [更新日志](../CHANGELOG.md) 或固件 LuCI「WrtAfterAI → 版本与更新」。

## 30 秒速查

- 官网 https://wrt.afterai.tech ｜ 固件仓库 https://github.com/gitHardie/wrtafterai ｜ 插件仓库 https://github.com/gitHardie/wrtafterai-package
- 默认地址 `http://192.168.31.100`，出厂 `root / afterai`（**首次登录立即修改**）
- 当前版本系列 `26Q4`，按编译季度生成，进镜像文件名
- 只支持 `x86/64`；想直接用 → [Releases](https://github.com/gitHardie/wrtafterai/releases) 取镜像，想自己编译 → [04 自定义编译](04-custom-build.md)

## 阅读版

`build-html.py` 会把本目录的 Markdown 生成一份单文件交互式 HTML（章节导航、明暗切换、全文搜索）：

```bash
python3 docs/build-html.py docs/index.html
```

HTML 是生成物，Markdown 才是唯一源。
