# 05 主题与界面

## 主题是独立的可选项目

`luci-theme-wrtafterai` 是放在 [wrtafterai-package](https://github.com/gitHardie/wrtafterai-package) 里的一个独立小项目，和 MCP 服务、同步来的第三方插件并列。它是标准的 LuCI 主题包：

- 编译开关就是 `CONFIG_PACKAGE_luci-theme-wrtafterai=y`
- 可以单独安装、单独升级，也能从自定义编译里完全裁掉
- 安装时只注册 `luci.themes.WrtAfterAI=/luci-static/wrtafterai`，**不会把默认主题抢过去**

在官方固件里它默认被选中、也默认被设为界面主题，但这只是出厂配置，不是捆绑关系。裁掉它之后 LuCI 和 WrtAfterAI Hub 都仍然正常。

## 怎么换默认主题

**已经装好的设备**：LuCI「系统 → 系统 → 语言与界面」里直接切换，升级固件不会覆盖你的选择。

**自己编译时**：改固件仓库 `tools/wrtafterai.conf` 的两个值，再跑 `bash tools/gen-config.sh`（详见 [04 自定义编译](04-custom-build.md)）：

```diff
-DEFAULT_THEME=luci-theme-wrtafterai
-DEFAULT_THEME_MEDIAURL=/luci-static/wrtafterai
+DEFAULT_THEME=luci-theme-glass
+DEFAULT_THEME_MEDIAURL=/luci-static/glass
```

想用上游自带主题也可以：

```text
DEFAULT_THEME=luci-theme-bootstrap
DEFAULT_THEME_MEDIAURL=/luci-static/bootstrap
```

`DEFAULT_THEME` 必须出现在 `THEMES` 清单里（`luci-theme-bootstrap` 由 `luci-base` 提供，属例外），配置生成脚本会检查，写错会直接报错。首启脚本设置默认主题前还会确认该主题的静态资源目录确实存在，因此不会出现指向已裁掉主题的情况。

**只想少装一个包**：把 `luci-theme-wrtafterai` 从 `THEMES` 里删掉即可，关键包校验不会因此失败。

## 设计理念：Quiet Intelligence

界面追求安静、高密度、可预期：状态、数据和操作放在一眼能看清的位置，不用装饰抢注意力。

- **四色色板**：墨 `#0B0E14`、宣纸 `#F5F7FA`、余烬橙 `#FF7A29`、青蓝 `#2DD4FF`，其余为中性派生，不引入多余色相
- **明暗成对**：两套配色同时定义，跟随系统偏好或界面设置切换
- **统一原语**：布局（grid / stack / cluster / split）、内容容器（panel / kv / object / table / field / console / metric / feed / timeline / notice）与控件（toolbar / actions / badge / progress）共用一套语法，覆盖 LuCI 各类数据展示容器
- **兼容层**：对上游与第三方页面的既有结构做规范化标记，新页面沿用同一套规则即可继承版式，而不是逐页打补丁
- **响应式**：宽表可横向滚动，窄屏自动改列数，浮层与提示不被裁切

## Hub 与主题的关系

WrtAfterAI Hub 是 `files/` 覆盖层内置的四个页面，**自带样式与四色色板**，不引用主题的变量或原语。因此无论是换主题、卸载主题还是自定义编译不带主题，Hub 的版式与可读性都一致。反过来，主题包也不会影响 Hub 的内容与版式。

这也是两个项目保持独立的原因：主题管 LuCI 的整体观感，Hub 管固件自己的内容呈现，各自可以单独演进。
