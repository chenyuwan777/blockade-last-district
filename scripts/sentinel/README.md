# 陆骁 · 单兵检视版

Godot 入口为 [solo.tscn](../../native/sentinel/solo.tscn)。场景仅有一套骨架，不载入战局、角色名单、音频、玩家存档或旧版头部。应用启动时使用上翻的双筒夜视仪。当前版本聚焦观察角色和动作。

## 素材与限制

- [头部来源与授权](../../native/assets/licenses/Sentinel-Sources.txt) 为 Lee Perry-Smith 的 Infinite 真人头部扫描。头部保留扫描皮肤的 UV，使用 4096 像素颜色数据和 6000 像素 16 位位移数据细分。衍生头部 131,432 个渲染顶点及 260,302 个三角形。高频表面起伏另用细节图处理。
- 原始扫描为静态闭眼姿势。睁眼、眉弓、下颌和鼻翼由局部变形制作。眼球可独立转动，瞳孔对光照响应。眉毛、睫毛和胡茬随表情变形。戴盔时隐藏短发，避免头顶发丝穿盔。
- CMU 身体动捕 111_28、77_02、77_03、77_05 从 120 Hz 转成 60 Hz，合计 2,020 帧，65 个骨骼变换。手部基于带权重的 MakeHuman 模型，手指卷曲和眼神是程序动画。第四段保留原身体动作，未附手电道具。装备、军服和背心由项目建模，迷彩是程序材质。没有全身扫描、手指或面部动捕。
- 护具只有检视状态。夜视仪按单一铰链翻转，不处理成像或实物操作。v0.14.0 的陆骁复用这一套角色外观，战斗动作由原有骨架和 IK 驱动。肩部和手指没有布料碰撞求解器。
- [近景成片](../../design/blockade/sentinel/Portrait.png) 是 Blender Cycles 离线图，读取相同头部、服装、姿态及装备变换，镜头、灯光、眼球与材质单独构建。不能据此判断 Godot 的像素表现和帧率。

## 重建与检查

随项目提供的运行数据不依赖下载源文件。重新生成需要 Python 3、NumPy、SciPy 和 Pillow。在仓库根目录依次执行以下脚本。下载仅写入忽略目录，核对七个输入的 SHA-256 后提取所需内容。

```sh
python3 scripts/sentinel/fetch.py
python3 scripts/sentinel/capture.py
python3 scripts/sentinel/scan.py
python3 scripts/sentinel/groom.py
python3 scripts/sentinel/tailor.py
python3 scripts/sentinel/helmet.py
python3 scripts/sentinel/fit.py
python3 scripts/sentinel/clearance.py
./scripts/native-check.sh
./scripts/native-build.sh
```

预生成的 .bin 由 [surface.gd](../../native/sentinel/surface.gd) 和 [take.gd](../../native/sentinel/take.gd) 直接读取，采用小端浮点数。rig.json 仅保存旧骨架的索引顺序、名称、父子关系及静止点。v0.14.0 导出完整运行资源。新增二进制数据时需要同步两份导出配置。macOS 打包脚本现生成含公寓和检视入口的 v0.14.0，以静音无窗口模式检查新应用再替换同版本输出。

下颌和耳罩的检查使用装备底部采样点与领口顶点之间的距离。夜视仪采用镜筒包围截面。采样不会穷尽每个三角面、插值时刻或动作间过渡。无窗口测试只覆盖数据、相机、绑定与操作，不验证实际 GPU 画质。

以下命令可以重新生成离线胸像，先导出装备变换，再用本地 Blender 在 CPU 上渲染。

```sh
./tools/Godot.app/Contents/MacOS/Godot --headless --audio-driver Dummy --path native --script res://tests/bake_sentinel.gd
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup -noaudio -t 6 --python-exit-code 1 --python scripts/sentinel/portrait.py
```
