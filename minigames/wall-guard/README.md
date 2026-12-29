# 城墙守卫队

独立的竖屏 2D 守城小游戏。源代码使用无第三方运行依赖的 JavaScript。构建时仅需要 Node.js 20 或更高版本。

在本目录运行以下命令生成离线网页与两套小游戏工程，随后用内存存档进行无声、无窗口回归。

```sh
node build.mjs
node --test test.cjs
```

项目根目录的 `dist/wall-guard-v0.1.0/` 包含 `试玩.html`、`wechat/` 和 `douyin/`。脚本读取可选的环境变量 `WX_APPID` 和 `TT_APPID`；再次构建会沿用产物中已有的 ID。开发者凭据无需写进源码。两端发布步骤见[上传教程](../../docs/minigame/wall-guard-upload.md)。

城墙驻防有三个开局配置，共用一座手绘小城。手绘风素材由 ImageGen 为本项目生成。场景指向暖秋平原、石路和屋顶，人物指向侧后方的四类蓝衣守军与四款正侧面敌人。素材保存在 `assets/field.jpg` 与 `assets/units.png`。角色采用精灵位移、后坐与命中反馈，敌人变体复用图集。局外成长为军需所三级扩建。

`src/battle.js` 负责数值与指令，`src/app.js` 负责存档、触控与前后台状态，`src/draw.js` 负责画面。浏览器与小游戏适配层位于同目录。
