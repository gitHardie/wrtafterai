# 05 主题与界面

## 主题是独立的可选包

`luci-theme-wrtafterai` 是 [插件仓库](https://github.com/gitHardie/wrtafterai-package) 里的独立 LuCI 主题包，可以单独安装、单独升级，也能从自定义编译里完全裁掉。它只注册自己，不抢默认主题；裁掉后 LuCI 与 WrtAfterAI Hub 都仍然正常。

## 怎么换默认主题

**已装设备**：LuCI「系统 → 系统 → 语言与界面」直接切换，升级固件不会覆盖选择。

**自己编译时**：改 `tools/wrtafterai.conf` 的两个值，再跑 `bash tools/gen-config.sh`（见 [04 自定义编译](04-custom-build.md)）：

```diff
-DEFAULT_THEME=luci-theme-wrtafterai
-DEFAULT_THEME_MEDIAURL=/luci-static/wrtafterai
+DEFAULT_THEME=luci-theme-glass
+DEFAULT_THEME_MEDIAURL=/luci-static/glass
```

也可用上游自带主题 `luci-theme-bootstrap`（配 `/luci-static/bootstrap`）。`DEFAULT_THEME` 必须在 `THEMES` 清单里，配置脚本会检查。只想少装一个包，把 `luci-theme-wrtafterai` 从 `THEMES` 里删掉即可。

## 界面风格

默认主题遵循 **Quiet Intelligence**：界面安静、信息密度合适，状态和数据放在一眼能看清的位置。墨色为底、余烬橙与青蓝点缀，明暗两套配色，宽表可横向滚动、窄屏自动改列数。

WrtAfterAI Hub 三页自带这套样式，因此换主题、卸载主题或不带主题编译，Hub 的版式都一致。
