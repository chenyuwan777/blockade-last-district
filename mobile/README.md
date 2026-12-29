# 触屏试玩

这两款游戏各自作为一个静态网站运行。手机使用新版 Safari 打开 HTTPS 链接，不用安装应用。正式页面的进度写入当前浏览器本机存储。转发链接不会转发进度，清除网站数据会删除进度。

## 构建

在仓库根目录运行以下命令。脚本把输出写到各自的 dist 目录，保留桌面版程序和玩家存档。

```sh
node --test minigames/wall-guard/test.cjs
node mobile/guard.mjs
python3 mobile/build.py
```

- 城墙守卫队使用 `minigames/wall-guard/src` 的网页入口和美术，输出到 `dist/iphone-sites/guard/dist/`。站点无需微信、抖音的开发者配置。
- 封锁线使用 `native/scripts` 的模拟、任务、路径和救治逻辑，输出到 `dist/iphone-sites/blockade/dist/`。脚本复制选定的文件到 `dist/web-godot/`，再用本地 Godot 4.7.2 的无窗口静音模式导入、执行 `review.gd` 和导出。使用同版本单线程 Web 模板，来源为 `tools/templates/web_nothreads_release.zip` 或 `tools/downloads/Godot_v4.7.2-stable_export_templates.tpz`。只改网页外壳时可运行 `python3 mobile/build.py shell`，首次构建必须完整导出。
- 运行时由网页解压 `district.wasm.bin`，需要支持 WebGL 2 和 DecompressionStream 的浏览器。按原始二进制提供该文件，保持压缩字节不变。不要直接双击网页文件运行 WebAssembly 版。
- 触屏版使用简化的街道、楼层、居民和远景单位。近景使用项目里较轻的骨骼角色。音频保持关闭。两个模式分别自动保存，重新开始同一模式会提示替换旧进度。电脑版和手机版存档独立。
- 电脑版操作指南的源文件在 `docs/封锁线-操作指南-v0.9.0.html`。手机页面的行动档案底部也有入口。

## 自测

电脑版统一使用 `./scripts/native-check.sh`。手机工程内的无窗口测试会核对中央路口投影与触屏下令、护送三人撤离、读档暂停、二楼驻防、公寓救援和恢复供电。网页复核时使用隔离浏览器配置和 review_mode，存档使用临时会话存储。按仓库约定保持静音、无窗口。真机性能和画面仍需独立验证。
