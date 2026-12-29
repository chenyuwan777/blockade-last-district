# 17 号庭院

[别墅正面 · 2560 × 1440](Courtyard-17.png)　[泳池侧面 · 1920 × 1080](Poolside.png)　[Blender 源场景](Courtyard-17.blend)

这是一套独立的三维场景。两层门窗、格栅、石材分缝、家具、布帘、灯光、铺装、池水及庭院植被均可在 Blender 里编辑。室内以两个外景机位能看见的空间为主。模型尚未制作碰撞、导航或游戏用细节层级。

使用 Blender 5.2.2 和 Cycles CPU 离线渲染。主机位为 Courtyard，另有 Poolside 和 Threshold。全部材质在场景内生成，无外部图片依赖。设计与生成代码在 [build.py](../../../scripts/villa/build.py)。OpenCode Go 中的 Claude Haiku 5.5 和 GPT-6 Luna 参与草模及材质方案审查。建筑和庭院为原创设计。

在仓库根目录执行以下命令可静音重建场景并渲染两个机位。重建会写回本目录的同名文件，手工编辑过的 .blend 请另存。

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup -noaudio -t 6 --python-exit-code 1 --python scripts/villa/build.py
```
