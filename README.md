# 封锁线 · 滨河公寓 / Blockade

**试玩版 [v0.14.26](https://github.com/chenyuwan777/blockade-last-district/tree/v0.14.26)** 已完成 45 组无窗口回归。主分支保留 v0.14.27 开发中的改动，尚未完成回归和打包。下文的试玩结果对应 v0.14.26。

| 项目 | 入口 |
| --- | --- |
| 封锁线 · 滨河公寓 | 用 Godot 4.7.2 导入 [native/project.godot](native/project.godot)，查看[操作说明](design/blockade/first-night.md)和[素材来源](native/assets/licenses/) |
| 封锁线与城墙守卫队手机网页 | [触屏版工程与构建说明](mobile/README.md) |
| 城墙守卫队 | [网页、微信及抖音小游戏工程](minigames/wall-guard/README.md) |
| 岔路工坊 | 在仓库根目录执行 `npm start`，打开终端显示的本地地址 |
| 我就下楼十分钟 | 用 Godot 导入 [ten_minutes/project.godot](ten_minutes/project.godot)，查看[第一章操作说明](ten_minutes/PLAN.md) |

本仓库保留各项目的素材来源和许可说明。引擎、导出模板、本机存档及第三方游戏本体不在源码中。

## 第一晚

[进入单楼防守](native/hold/night/first.tscn) · [操作与验收说明](design/blockade/first-night.md) · [专项检查](native/tests/test_night.gd)

打开 `builds/Blockade-v0.14.26.app` 可直接指挥四名队员。按 M 选择独立演练，空格开始，5 看南窗，6 看楼梯，U 跟拍双脚，7 看店门。选择队员后按 1 到 4 换防，R 修门，T 封窗，P 暂停并打开单兵检视。结算后可留在现场检查痕迹。普通战保留 90 秒和三人闯入二楼即失守的规则。

**v0.14.26 街角、拍门与室内**　普通战按空格，Shift+7 看第 19 秒跑摆接拍门，Shift+6 看第 31 秒收手。另开普通战，保留默认选中的周岳，约第 16.1 秒按 3。第 45.6 秒看西侧街角，F2、8 看第 62.9 秒陈川在南窗转火。部署时按 C 轮看客厅、卧室和餐厅。[实测与限制](design/blockade/街角与室内实测-v0.14.26.md) · [18 段逐步对照](builds/Blockade-v0.14.26-corner.html) · [复测包](builds/Blockade-v0.14.26-corner-audit.zip)

**v0.14.25 窗边、破门与楼梯**　普通战按空格，约第 5 秒用 F1、8 看陆骁失去目标后松腮抵肩，约第 24 秒按 Shift+7 看破门，约第 31 秒按 Shift+6 看楼梯急停。另开普通战保留默认选人，在第 16.1 秒按 3，再按 F1、8 看第 77.2 秒向另一端转火。Option+5 看餐桌，L 切换灯光。[测量和限制](design/blockade/窗边转火与破门实测-v0.14.25.md) · [逐步对照](builds/Blockade-v0.14.25-motion.html)

**v0.14.24 感染者身份**　25 和 30 号奔跑者使用不同的面部、发须和衣领，近远镜头沿用同一身份。[实测](design/blockade/感染者身份与承重实测-v0.14.24.md)

**v0.14.23 十局实战**　结算框拦截现场快捷键，点“查看现场”后可切镜。连续重开恢复部署，守卫动作按固定步更新，最后一发保留枪焰。[完整记录](design/blockade/十局实战与连续重开-v0.14.23.md) · [按步回放](builds/Blockade-v0.14.23-live.html) · [复测包](builds/Blockade-v0.14.23-live-audit.zip)

**v0.14.22 掩体救护**　选中肩伤队员，离岗途中按退格，等他走出梯段并停稳。看头顶的掩体、靠边和接近用时，按 Y 或点呼救按钮。周岳离岗包扎，完成后两人先后回防。按 8 看手、9 看包、V 看脸、U 看脚。[实测记录](design/blockade/掩体救护与回防实测-v0.14.22.md) · [双层回放](builds/Blockade-v0.14.22-aid.html)

**v0.14.21 双人换防**　开局 F2 选陈川，按 1，点陆骁或周岳的姓名行，也可以用 ↑ ↓ 选择、回车确认。空格开始。右键、Esc 或按住滑出可取消。用 8 看收枪，U 看脚步。[操作与实测](design/blockade/双人换防与中断实测-v0.14.21.md) · [逐步回放](builds/Blockade-v0.14.21-relief.html)

**v0.14.20 店门撞击**　M、空格、7，约第 37 秒用 Shift+7 或菜单「门外近景」看掌根撞板。再次切换返回。第 38 秒按 F4、R 派周岳，按 8 看梁。F2、I 切换南窗优先方向。[实测](design/blockade/店门撞击与支援实测-v0.14.20.md) · [旧版和新版同屏回放](builds/Blockade-v0.14.20-entry.html)

**v0.14.19 楼梯灯罩**　M、空格、F3、Shift+6，按 J 看游荡者碰碎右侧检修灯的玻璃。第 38 秒按 F4、R、U 跟拍周岳下楼，观察第 5 级。另开一局改按 K。L 切电查看备用光。[实测](design/blockade/楼梯灯罩与落片实测-v0.14.19.md) · [离线回放](builds/Blockade-v0.14.19-stairs.html) · [三组 Blender 动作](builds/Blockade-v0.14.19-stairs.blend)

**v0.14.18 南窗餐厅**　按 5 看窗台，Option/Alt+5 从餐桌回看破口。第二次破窗后可以让陈川封板，再按空格暂停、L 切电。另开演练连续按三次 X，等 2.5 秒后按 F2、3，看陈川离开时脚下的碎片与湿印。[操作和数据](design/blockade/餐厅破窗与进雨实测-v0.14.18.md) · [逐步对照](builds/Blockade-v0.14.18-dining.html) · [模型](builds/Blockade-v0.14.18-dining.blend)

**v0.14.17 换匣与护枪**　陆骁换匣时右手握住握把，肘部随松肩外转。Shift+Z 让选中的守卫倒退，再按恢复跑步。陆骁在楼梯口会朝向近身来敌，斜退时继续护枪。旧版“制服无相交”漏了右前臂，已改为整件检测。[前后对照](design/blockade/整衣与护枪实测-v0.14.17.md) · [逐步查看](builds/Blockade-v0.14.17-contact.html) · [灰模](builds/Blockade-v0.14.17-contact.blend)

**v0.14.16 扶栏与抵肩**　M、空格、F3、Shift+6、J。约 1.1 秒后按 2 让林野撤开，看游荡者伸手撑住木栏再松开。重新演练，留在平台对照命中。陆骁在南窗急停瞄准，肩垫承压，换弹时离肩。[操作与数据](design/blockade/扶栏与抵肩实测-v0.14.16.md) · [实战检查](native/tests/test_bearing.gd) · [可拆看的 Blender 局部灰模](builds/Blockade-v0.14.16-contact.blend)

**v0.14.15 急转与举枪**　M、空格、F1、4、U 跟陆骁过门垫，约 2.2 秒后按 1 观察中途折返。让他走到门岗再按 2，可看重新承重和向南窗换防。实战中有可见目标时会提前抬枪。[逐步对照](builds/Blockade-v0.14.15-turns.html) · [人物与扶手实测](design/blockade/急转与近身实测-v0.14.15.md) · [急转专项](native/tests/test_turn.gd)

**v0.14.14 楼梯承重**　M、空格、F1、4、U 跟陆骁下楼，到店门后按 2 上楼。也可以在刚下两三级时按退格，等他让出楼梯站稳，再按 Shift+6、J 看平台交手。选人预览路线时会考虑梯段方向、步态和让行。店门第一次受损时会给出适合赶过去的队员。[楼梯、贴腮与衣领测量](design/blockade/楼梯承重实测-v0.14.14.md) · [逐级检查](native/tests/test_stair_load.gd)

**v0.14.13 步态与感染者**　演练中选林野，按 Shift+6 看楼梯，J 放入游荡者，另开一局用 K 对照奔跑者。按 U 跟拍守卫，观察冲刺腾空、转向收步和逐级踏实。感染者的鞋底、颈肩和衣领随骨骼变形，近景可看鞋带、滚边和指尖。[同路线测量](design/blockade/步态与感染者实测-v0.14.13.md) · [脚底与印迹回归](native/tests/test_stride.gd)

**v0.14.12 操作与交火**　左键松开选人或派人，拖动平移，右键短按取消。南窗可分左右选位，点门只驻守。Z 改当前队员的步态，退格停止。按住 O 临时跟随，点「跟随」锁定，Esc 返回。5 看南窗交火，8 看手部和换弹，菜单可调血液表现。[操作和实战数据](design/blockade/精修实测-1A-1B.md)

**肩伤救护**　演练中按 F3、Shift+6、J，林野被抓伤后保持选中，按 Y 呼叫周岳。8 看按压包扎，9 看急救包。拆封后中断仍消耗一卷。[救护检查](native/tests/test_aid.gd)

**楼梯近身交手**　按 **M → 空格 → F3 → Shift+6** 看守在平台上的林野。按 **J** 让游荡者探身抓肩，或按 **K** 看奔跑者蓄力前扑。可以等来敌抬手时按 **2** 调林野去南窗，看看手是否扑空。空格暂停后切 **V** 看表情，切 **8** 看手和枪。只有演练运行中、楼梯空出来时才能再放一人。[接触检查](native/tests/test_grapple.gd) · [楼梯对照记录](design/blockade/first-night.md)

**感染者受击与倒地**　按 M、空格进入演练，按 5 看南窗。第 24 秒后右窗破口，按 Shift+5 从街面观察游荡者的动作。楼梯发生交战时按 6 看平台，按 Shift+6 从梯段下方向上看。空格暂停后切换机位，命中点、衣料上的小痕迹和倒地进度都会停住。按 H 可隐藏界面。[分部位受击检查](native/tests/test_impact.gd) · [对照数据](design/blockade/first-night.md)

**肩袖和盔壳接雨**　按 M、空格、F2、5，等第 24 秒右窗破口。过几秒按 9，看陈川握枪的袖子。回到 5，按 X 扩大破口，再过几秒按 V 看头盔。按 9 切到当前最湿的一片布料，按 3 让陈川离开，近景会跟着同一处走。想对照木板的遮挡，可在第二次破窗后先按 T 封板。[接雨检查](native/tests/test_rainwear.gd) · [测量与验收](design/blockade/first-night.md)

**南窗进雨与湿鞋印**　按 M、空格、5，用同一机位观察右窗。第 17 秒初裂时室内仍干燥，第 24 秒破口后雨水开始落进屋内。约第 30 秒按 F2、T，等封板完成后按 3、U，跟拍陈川离开窗边。木板外还露着的缝隙仍可进雨。按空格暂停后回到 5，可对照原有碎玻璃与湿斑。[进雨检查](native/tests/test_rain.gd) · [验收说明](design/blockade/first-night.md)

**陈川封南窗**　按 M、空格进入演练。约第 24 秒右窗第二次受击后，按 F2、T、8，跟拍陈川托起木板、对齐窗框、按销和松手。空格暂停后可在 5 和 8 之间切换。施工中按 3 改令，窗板会沿导轨收回。完工后点「击原点」，看木板回弹和新的木茬。[封板检查](native/tests/test_panel.gd) · [验收说明](design/blockade/first-night.md)

**沿楼梯跟拍双脚**　按 M、空格开演练。第 38 秒店门受损后按 F4、R、U。到门口托梁时按 3，让周岳折返。再按 6 看楼梯全景。用 Z 对照慢行、蹲行和跑步。脚跟和前掌按实际落点在踏面、脚垫和瓷砖上留印。灯下可观察入口积水、左右鞋底带水和鞋印的变化。[逐脚检查](native/tests/test_feet.gd) · [操作与量测](design/blockade/first-night.md)

**周岳与急救包**　按 M 切到演练，空格开战。第 38 秒门受损后按 F4、R。按 6 看下楼路线，9 跟拍腰包，7 看店门，8 看双手，V 看脸。空格暂停可对照同一瞬间。按 9 跟拍时可用 F1 到 F4 切到另一名队员的装备。[医疗兵演练和量测](native/tests/test_medic.gd) · [验收说明](design/blockade/first-night.md)

**店门加固**　部署时按 M 进入演练，空格开始。约第 38 秒门受损后，按 F3、R 派林野下楼。7 看店门，8 看双手托梁和按压锁销。空格暂停后也可以切镜。按 3 可以改派他回楼梯，未完成的施工不扣材料。[施工动作与检查记录](design/blockade/first-night.md) · [店门回归](native/tests/test_gate.gd)

**南窗双人近景**　按 F1、2、空格把陆骁派到陈川旁边。按 V 看脸，按 8 看手，直接按 F1 或 F2 换人即可保留景别。陈川有自己的脸型、眉毛、灰白胡茬、蓝灰盔带和机枪手腰包。按 L 断电或复电能比较两人的眼神。按 5 回到南窗全景看玻璃和封板。P 仍进入陆骁的独立检视。[双人实战检查](native/tests/test_duo.gd)覆盖切人、断电、先后换弹和封板。

想看陆骁的左手，选中他后按 **8** 进入实战手部近景，再按 8 返回总览。空格可在动作中暂停，按 **V** 看同一刻的面部。换弹时左手先从护木移开，五指握住弹匣后再抽出，插回稳住后才松手。[手部验证](native/tests/test_grip.gd)使用南窗只余一发的独立测试场景，正式战局仍按原规则消耗弹药。

想看陆骁在现场的眼神，选中他按 **2** 前往南窗，空格开战，抵达后按 **V**。**L** 控制室内灯，瞳孔会在游戏运行时逐渐适应。换弹时双眼转向弹匣，重新瞄准前抬眼。用空格定格，反复按 V 比较同一瞬间的远近景。[南窗对照检查](native/tests/test_eyes.gd)覆盖视线、闭眼、照度和射击时序。

以下保留独立检视版与旧场景的操作记录。

## 单兵检视 · 陆骁

v0.13.0 的 [独立入口](native/sentinel/solo.tscn) 只展示一名士兵。头部来自 Lee Perry-Smith 真人扫描。身体使用四段 CMU 动捕，手指、眼神和表情另外制作。装备和制服独立建模。无游戏流程和存档读写。旧版 v0.12.0 继续提供八人查看与公寓防守。

[单兵近景](design/blockade/sentinel/Portrait.png) · [模型来源和检查方法](scripts/sentinel/README.md) · [别墅双机位与可编辑场景](design/blockade/villa/README.md)。这些图片由 Blender 离线渲染。原生版使用 Godot 实时渲染角色，两端光照和材质各自实现。

| 单兵检视操作 | 作用 |
| --- | --- |
| 1、2、3、4 | 面部、右手、半身、全身 |
| 左键拖动、右键拖动、滚轮或捏合 | 环绕、平移、缩放 |
| F、R | 复位当前机位、自动环绕 |
| N | 上翻、放下、摘盔、仅佩戴头盔之间循环 |
| A、空格、S | 换动作、暂停或继续、切换 0.32 倍速 |
| 拖动进度条、左右方向键 | 定位和单帧检查 |
| L、G、H | 切换布光、画质、隐藏或显示面板 |

macOS 独立检视版保留在 `builds/Blockade-v0.13.0.app` 和 `builds/Blockade-v0.13.0-macOS.zip`。以下保留旧版玩法和开发记录。

## v0.12.0 人物近景

v0.12.0 启动后先打开[人物查看界面](native/hold/studio.gd)。默认是陆骁的实时面部近景。左侧名单包含四名守卫和四种感染者。镜头、灯光和角色动作可以独立控制。右上角「进入防守」或按 P、Esc 进入公寓，战斗中按 P 回看人物会自动暂停本局，回来后按空格继续。

| 人物界面操作 | 作用 |
| --- | --- |
| 左右方向键或点击姓名 | 切换人物 |
| 1、2、3、4 | 看面部、手部、半身、全身 |
| 拖动、滚轮或捏合、R | 旋转、缩放、自动环绕 |
| A、空格 | 切换动作、暂停或继续。队员有观察、瞄准、换弹和疲惫，感染者有游荡和扑击 |
| L、G、H | 切换光线、画质、界面显示 |

八套头部形状从同一个授权基础网格调整而来，仍共用一套皮肤底色、法线和高光数据。每张脸的近景皮肤有 17,916 个顶点，另有随表情变形的眉毛和短胡茬。远景切为 4,591 个顶点，保留眨眼、专注、疼痛和呼吸等八组变形。动作混合了已有骨骼动画、程序表情和双手反向运动学，角色没有经过真人扫描和表情动捕。

模型生成见[脸型和表情](native/tests/bake_hold_faces.gd)、[眉毛和胡茬](native/tests/bake_hold_strands.gd)。实时效果见[皮肤](native/hold/dermis.gdshader)、[眼睛](native/hold/cornea.gdshader)、[队员动作](native/hold/defender.gd)和[感染者头部适配](native/hold/infected_face.gd)。来源和许可见[角色授权记录](native/assets/licenses/Realistic-Characters-Sources.txt)。

## 原生单楼防守

[滨河公寓](native/hold.tscn) 是独立的 90 秒遭遇战，一支四人队守住便利店上方的住户楼层。开始前可部署，计时结束前若累计三个感染者冲过二层平台则失守。按钮「重开」或 Esc 打开重开与旧版入口。「旧版街区」仍保留 v0.9 的行动档案，点击其「单楼防守」可以返回。单楼模式不写玩家存档。

macOS 旧版本位于 `builds/Blockade-v0.12.0.app` 与 `builds/Blockade-v0.12.0-macOS.zip`。原生场景无需打开浏览器。旧的网页样稿和概念图位于设计目录，均不参与游戏渲染。

**公寓取景**　部署时镜头靠近公寓。维持初始机位开战，会自动拉远到街巷全景。手动选过机位则保留当前视角。用 C 看房和用 V 看队员期间战斗仍会继续，可以先用空格暂停。按 C 看客厅，继续按可依次走过卧室、厨房、卫浴、餐厅和店门。按 H 可以临时收起整个面板。

默认「清晰」采用原生分辨率和 4× MSAA，关闭时间抗锯齿。「精细」在 Forward+ 下增加屏幕空间反射，并根据窗口面积将 3D 分辨率提高至每边最多 1.5 倍，超过约 415 万像素的窗口维持原生分辨率。「流畅」保留 2× MSAA，关闭环境光遮蔽、泛光和室内点光源阴影。画质切换不更改战斗步进和玩家存档。

| 操作 | 作用 |
| --- | --- |
| 空格 | 开始、暂停、继续。暂停时可改令 |
| 1、2、3 或点击防位 | 周岳前往西窗、南窗或楼梯口，途中不能从原窗口开火。其余三人各守一处 |
| R | 派周岳下楼加固。到场工作 1.6 秒后扣 1 份材料，恢复最多 45 耐久。换防可召回。已经进楼的敌人仍需拦截 |
| F、Tab、Home | 切换店面和二楼、近看所选防位、返回全景 |
| B、C、V | 整栋楼特写、轮看六个位置、近看当前防位的队员。1 / 2 / 3 同时会向周岳下达换防指令 |
| G、H | 轮换三档画质、隐藏或恢复界面。结算时自动恢复 |
| 滚轮或捏合、中键拖动或双指、右键拖动或 Option 拖动 | 缩放、平移、旋转。也可用 WASD 和 Q/E |
| F10 | 切换枪声，默认静音。无窗口审阅模式始终静音 |

建筑从 [体积部件](native/hold/solids.gd)、[立面与楼梯](native/hold/apartment.gd)、[室内陈设](native/hold/rooms.gd) 和 [程序材质](native/hold/finish.gdshader) 构建。[守楼规则](native/hold/defense.gd) 使用米制三维坐标、固定 60 Hz 步进、预设可走路线与窗洞射线检测。单楼版是防位指挥模式，暂不支持任意地点自由寻路、可破坏家具或开放街区漫游。按键、场景和规则测试见 [test_hold](native/tests/test_hold.gd)。

曲面模型由 [布料和器皿网格](native/hold/furniture_mesh.gd) 生成，室内物件见 [住户陈设与防守物资](native/hold/household.gd)。新增建筑、家具和街面采用实体网格及程序材质。无窗口测试会检查生成的几何、镜头视线和 UI 操作，实际光照、材质观感与 GPU 帧率需另行验证。

## 旧版街区

原生 Godot 3D 单人战术生存开发版。四支小队、十六名独立士兵在街区调动，进入不同楼层与房间，利用窗位火力、有限补给和救援行动守到撤离窗口。原来的《岔路工坊》浏览器塔防作为 legacy 版本保留，入口见文末。

## 从源码运行

仓库包含原生游戏源码、运行所需的模型/贴图、检查脚本和素材许可。安装 [Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)，导入 `native/project.godot`，等待资源首次导入完成后运行项目即可。浏览器原型使用 Node.js 20+，执行 `npm start`；生成离线试玩文件使用 `npm run build`。

`builds/`、`dist/`、`tools/` 和 `artifacts/` 是本地生成或下载的目录，不在 Git 仓库中。下文的应用包、截图和性能日志路径是本地开发产物，克隆后需自行生成。Godot 缓存、玩家存档、AI 工具会话和凭据也不上传。导出桌面安装包还需要同版本的官方导出模板，位置见打包脚本。

检查脚本默认使用 `tools/Godot.app`；使用已安装的编辑器时，可设置 `GODOT_BIN` 为其可执行文件的绝对路径。自动测试统一使用 `--headless --audio-driver Dummy`，不创建桌面游戏窗口、不播放声音。不要直接运行渲染截图脚本或性能脚本打扰用户桌面；真实 GPU 画面检查应在独立渲染环境中进行。

## 原生版试玩历史 · v0.9.0

macOS 构建产物为 `builds/Blockade-v0.9.0.app` 和 `builds/Blockade-v0.9.0-macOS.zip`；解压后双击同名应用即可运行，不需要 Node.js 或打开网页。目标架构为 Universal（Apple Silicon / Intel），桌面默认使用 Forward+；macOS 使用原生 Metal，最低系统版本 13。当前实机验证来自 Apple M2 Pro，Intel Mac 尚未实测。旧的 v0.8、v0.7、v0.6、v0.5、v0.4 构建、`builds/Blockade-v0.3.app`、`builds/Blockade.app` 和 `builds/Blockade.zip` 保留。当前包采用本地 ad-hoc 签名，尚未完成 Apple 公证或 Steam 发行流程。

Windows 构建脚本输出 `builds/Blockade-v0.9.0-Windows-x86_64.zip`。完整解压后运行 `Blockade.exe`，保留旁边的 `Blockade.pck` 和 `ThirdPartyNotices`。这是预备的 x86_64 交叉导出目标，**尚未在 Windows 机器上实测**，也未进行 Windows 代码签名。

开发时用 Godot **4.7.2** 导入 `native/project.godot` 并运行，也可以在仓库根目录执行：

```sh
tools/Godot.app/Contents/MacOS/Godot --path native --audio-driver Dummy
```

初始窗口为 1280 × 800；推荐鼠标与键盘。

## 任务与操作

目标是救出至少 **12 名居民**、恢复变电站供电，并把存活队员带到中央路口。撤离在第 **8 分钟**开启，窗口持续 **60 秒**；通常至少需要 4 人抵达，若全队不足 4 名幸存者则需要全部到达。失去所有队员或错过撤离条件会失败。

- **选队与下令**：点击队员或底部队卡，`1–4` 选对应小队，`Shift` 添加选择，左键拖框多选。右键街道移动，右键建筑驻防；按住 `Shift` 下令可追加行动队列。双击队卡将镜头移到该队。
- **战术命令**：`M` 移动，`X` 攻击前进，`G` 驻防，随后点击目标。`R` 撤往中央路口，`H` 消耗随身医疗包救治，`B` 前往补给。右下角 3 × 3 命令格提供固守、修复、手雷与人员详情；需要指定目标的命令随后点击地图。
- **建筑与房间**：左键选中建筑，`F` 切换剖面；楼层按钮或 `PageUp/PageDown` 查看楼层。右侧平面图来自实际房间布局：点队员查看本人详情，点可通行空地安排本层站位，剖面中也可右键空地调动。点平面图中的可搜索柜台/货架，或在剖面中悬停物件后右键，可命令队员走到物件旁搜索；需保持约 3.2 秒，途中可打断，每个物件的内容只能取一次。剖面可右键窗位、上下楼梯和出口标记，下达对应的真实路径命令。查看楼层不会自动调兵；「驻窗」命令或窗位、楼梯标记会实际调动队员。队员经过入口、门洞和楼梯，不能穿过家具与内墙；楼板和房间墙体会遮挡射击。各层窗位独立占用，高层窗位具有射程优势。
- **建筑用途**：公寓搜救居民，桥街餐厅兼有居民和物资；控制医疗站可补充随身医疗包，仓库用于补弹，工程组修复变电站效率更高。建筑面板随用途显示相应操作。感染者能破门并沿楼梯追入楼层，撤离时也需预留队员下楼与出门的时间。
- **战术与贴地近景**：`Tab` 或顶部视角按钮切换总览与近景，`C` 进入近景或重新跟随所选队员。近景中键拖动调整朝向与俯仰，滚轮调整距离，`WASD` 平移；总览中键拖动平移，滚轮缩放，`Q/E` 旋转，`Home` 返回街区全景。近景用于观察与指挥，尚不是直接控制单兵的第一人称射击模式。
- **小地图与节奏**：小地图左键定位，右键向所选队伍下令，`Shift` 可追加队列。点击「开始行动」，`Space` 暂停/继续；暂停时仍可下令，界面可切换速度。`F5` 保存，`F9` 打开行动档案（试玩也从这里返回正式行动），`F1` 查看帮助，`Esc` 取消命令或关闭帮助，`F10` 切换音效。

一个可行的开局是：步枪队前往公寓救人，火力组驻守仓库，医疗组控制医疗站，工程组先修电再驻防。关注个人弹匣与备用弹，而不只看公共库存；需要实际走到补给点才能补充。

## v0.8.1 音频修复

- 修正原音效的根因：旧代码把无符号 8 位 PCM（加 128）直接写入 Godot 要求有符号 PCM 的数据字段，近静音位置会跨越满幅符号边界，形成失真；见 [Godot AudioStreamWAV 数据格式说明](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html#class-audiostreamwav-property-data)。旧的合成枪声和持续循环噪声风声已删除。
- 新枪声来自 [The Free Firearm Sound Library](https://opengameart.org/node/21826) 的 CC0 AR-15/M4 近、远麦克风录音。裁切单发、去除直流/低频、平滑首尾并限制峰值，使用无损 48 kHz、16 位单声道 PCM。两个原始单发制作三个麦克风/EQ 变体，保持原速，无随机变调。原始瞬态仍有录音设备痕迹，不宣称专业录音棚品质。
- 六路空间音轨，按观察位置做距离衰减及左右声道定位；战术镜头的听点设在正在观察的街道，近景跟随真实摄像机。远处和不同室内的枪声使用较柔和滤波；不做完整声波传播模拟。单帧优先保留最近的声音，音轨满载时丢弃新声而不切断已有尾音。
- 默认音量 50%；菜单 → 声音提供 25/50/75/100% 档位和静音，F10 在行动档案中也有效。设置保存在独立 `user://audio-settings.cfg`。暂停、菜单和静音用 35 ms 淡出并停止当前声音，被跳过的事件不在恢复时补播。没有添加音乐或角色配音，也没有继续播放原噪声环境循环。
- `native/tests/test_audio.gd` 必须使用 Dummy 驱动：程序检查真实驱动名称；内部混音总线保持运行以捕获数据，但无硬件音频输出。覆盖导入格式、采样首尾、直流偏移、并发上限、真实六路混音峰值、距离/室内滤波、暂停、静音、重复事件和独立设置。最高音量下六路同时播放捕获峰值约 0.33，40 项音频检查通过；未做扬声器外放试听。

许可见 `native/assets/licenses/Audio-Sources.txt`；裁切位置、素材哈希见 `scripts/combat-audio-sources.json`。重新生成需要 Python、NumPy、SciPy、bsdtar 与约 194 MB 的原始压缩包，运行 `python3 scripts/prepare-combat-audio.py --archive /绝对路径/Prepared-SFX-Library.7z`。脚本验证源文件 SHA-256 后仅提取两份已知 WAV；正常玩游戏不需要原始压缩包或 Python。已提交的 `.wav.import` 固定 `compress/mode=0`，不要改回默认有损压缩。

## v0.9 第二批：诊所护送与现场救治

- 行动档案中的“诊所护送 · 2 分钟”建立独立试玩：四队各四名健康队员，三名诊所居民跟随步枪组过街。队伍会匹配居民步速；感染者来自三次实际遭遇，居民可能受袭死亡。中央路口在第 90 秒开始接应，第 120 秒关闭窗口；必须让居民实际抵达，不能凭任务计数完成。伤情来自真实战斗，固定伤员只存在于回归测试中。
- 选队立即显示四名具名队员的当前动作、换弹时间、伤情与弹匣；“存活／编制”明确区分开局人数、伤员与阵亡者。新行动统一 4/4，继续旧档保留真实伤亡，不补生士兵。
- 点伤员旁的“呼叫医疗”派医疗组中最近的存活队员沿真实路径前往。到达同一楼层并接触后蹲下包扎、收包；只暂停这一名伤员，其他队员继续原任务。H 原地自救会停止本队行动。两者都在包扎完成时扣除施救队的一个医疗包；死亡、新命令、离开范围和资源不足会中断。接近／治疗／收包三个阶段均保存，加载不会重复扣包或治疗。
- 上方改为紧凑封控区栏，近域感染者计数来自实际战斗。病例面板与队卡显示实时状态；正在救治时保留具体姓名。补充医疗包、绷带和收枪动作，皮肤加入克制的积尘，诊所门前增加担架、检疫告示及磨损过街标线。这些仍是开发中的角色与场景，不是照片级制作完成品。
- 战术与近景共用连续透视镜头，Tab 保留被观察的队员，镜头位置、仰角、焦距平滑插值。触控板双指平移、捏合缩放、Shift＋双指旋转；Option/Alt＋左键拖动也能旋转，中键不再是必需操作。自动输入测试通过；尚未进行真人触控板舒适度验证。
- 路径改为真实 3D 左右脚印，贴合道路、人行道和楼梯高度，使用场景深度遮挡；近景隐藏规划轨迹。原有楼层部署、家具交互、战术暂停和队列保持可用。

设计参考：参考 [Relic 对紧凑队伍控件、镜头平滑与战术暂停的说明](https://help.relic.com/hc/en-us/articles/39572125196947-Introducing-Replays)，以及 [CoH3 UX 设计师对暂停时状态与命令队列的设计复盘](https://smwarwick.com/coh3.html)，落实为减少常驻信息、显示当前动作和保留指令。并未复制其素材或界面。当前 Godot Forward+ 支持桌面现代图形后端，见 [官方渲染器说明](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)；这是继续现有实现的依据，不能据此宣称已达到真实世界画质。

本轮 OpenCode Go 上的 Claude 分别审阅救治边界和护送交互需求，审阅输入与结果仅留本地 `artifacts/v09/assist/`，没有上传会话或凭据。其建议经代码与测试复核后采用，并非所有建议原样实现。

新增 `test_escort`、`test_field_medicine`、`test_escort_ui`、`test_camera_tracks`，纳入统一检查脚本。最终 13 组回归全部通过；新增护送 20 项、医疗 46 项、镜头 21 项、医疗界面联调 12 项，包含真实普通攻击造成伤情后的救治和护送重开不覆盖旧档。macOS 打包应用以无窗口 Dummy 模式启动正常，检查前后 7 个玩家存档／设置文件哈希不变。前期界面曾在 1280×800、1000×680 以 Metal 检查；用户要求不弹窗口后，后续全部改为无窗口静音测试，最终新材质与医疗动作的 GPU 画面验收、最终版本帧率、Windows 实机运行仍待独立环境验证。Dummy 无窗口测试不能代替这些检查。

## v0.8 第一批改版：指挥与行动档案

- 启动进入行动档案。可以新建正式行动、进入独立试玩、按地点/时间/队伍预览继续行动，或回退上一个里程碑。返回现场、读取和回退都暂停，按空格继续。v0.8 时试玩仅含一名固定伤员；v0.9 已替换为上述真实护送样段。
- 九个指挥按钮保持固定位置，按钮、快捷键、世界点击和排队执行使用同一只读校验。救治显示活着的伤员数和所需随身药包；健康、正在救治、资源不足等状态给出原因。多队命令按队列出成功和失败；失败命令不会清除原队列。
- 目标选择显示接令队伍、动作、目标与确认/取消提示，配合现场准星，Esc 取消。队卡读取实际位置、上楼状态、目标楼层、到达人数与驻窗结果。伤员事件定位到本人，伤愈后消失；人员列表优先显示伤员、缺弹人员。
- “后续”打开当前队列，暂停后可逐条取消，当前正在执行的路线保持不变。后续命令最多八项，执行时重新校验窗位和资源；失效命令解释原因并跳到下一条有效命令，最后一条失败会在队卡保留中断原因。
- 楼层标题明确当前观察楼层；“派医疗组到 2F”等按钮执行部署。建筑补给/修复与楼层调动分开，平面图中的真实队员可打开本人详情。展开行动目标可定位公寓、变电站、撤离路口；楼内与街道救援分列，撤离窗口显示剩余时间、路口人数及还在楼内的小队。
- 按真实窗口尺寸布局，覆盖无选中、单队、选目标、伤员和楼层五种状态，验证 1280×800 和 1000×680。研发中的美术、城市和人物仍沿用 v0.7；本批重点是可操作性和存档可靠性。

## 当前实现与边界

- **不同用途的街区**：七座可进入的建筑，包括三层警署、单层汽修物资仓、四层公寓、单层餐厅、两层药房/医疗站、两层变电站和单层自助洗衣店。公寓首层是便利店与物业；上层分别配置卧室、起居室、厨房和洗手间。餐厅有六组四人餐桌、后厨、食品储物架；汽修间有工具工作台，洗衣店有机组、洗涤用品和折衣台。招牌、雨棚、阳台、餐车和街道设施形成不同门面，房间图与真实寻路使用同一布局。
- **士兵头部、手和表情（v0.7）**：换成从 MakeHuman CC0 人体基础重新裁切、细分并绑定的成人头部与双手；使用 Mindfront Aksel 皮肤颜色、法线和高光贴图，眼睛加入虹膜和血丝纹理。保留迷彩、布纹、泥污与装备。眼睑实际闭合，开火时收紧眉眼、受伤时牵动眉嘴，阵亡时闭眼；这些来自游戏状态，暂停时冻结。头部与手部有 8 米距离分级。它仍是有限表情的角色资产，没有面部捕捉、说话口型或影视级皮肤；身体和基础动作仍来自 Quaternius，未宣称完全原创人体。
- **持枪与动作（v0.7）**：步枪按肩部姿态放置，双手以真实枪身上的握把、护木为接触点解算。跑动、转向、后坐力和受伤时先调整武器到双臂能触及的位置，再解算手臂与腕部朝向；各指节使用握持弯曲。移动时低位持枪，停下抬枪，家具搜索时解除持枪并收起武器。保留行走、奔跑、搜索、受击与死亡动画；目前没有逐根手指碰撞或新的全身动作捕捉。枪体是项目制作的米制卡宾枪，装备和连续长袖随骨骼运动。
- **树木与表面（v0.7）**：保留梧桐、垂柳和银杏三类树形，重做不等长主枝、次级枝和末端细枝，叶片沿真实细枝分布。近景叶片具有弯曲、折叠、上下表面和薄边缘，三类叶形分别建模，带叶脉、色差和从叶柄到叶尖渐变的风动；8 米外切换较低细分的弯曲网格。MultiMesh 批量绘制。树皮、砖墙、沥青、水泥铺装、抹灰墙、木地板与室内瓷砖继续使用 Poly Haven 2K 扫描贴图；TAA 抑制细纹闪烁。风动为视觉动画，树木不参与砍伐、燃烧或破坏规则。
- **现场操作**：队员经过真实入口与楼梯，靠近柜台/货架后收枪搜索，物件显示开合反馈，其他队员保持警戒；入口门扇随接近开启，感染者可破门进入。部分物件可搜索，床、座椅等仍主要作为陈设和通行障碍；没有全家具物理破坏或手指逐件抓取。自动搜救建筑居民仍是一套独立任务规则。
- **街道行人**：十二名具名行人在部署阶段实际行走，发现感染者后会惊慌、选择逃跑路径，可被追击、受伤或死亡；脱离危险后前往集合点，在附近队员保护下计为街道获救。该统计与撤离任务需要的十二名楼内居民分开，行人不会凭空抵扣任务目标。当前没有居民感染转化或肢解系统。
- **士兵短句与界面**：接令、进屋、接敌、换弹、受伤、医疗和撤退事件触发带真实队员姓名/呼号的中文短句，并有间隔控制。**目前是字幕，没有角色语音录制。** 选队后显示小型命令格，队卡显示当前任务和队列数量；建筑平面图显示当前楼层、实际队员、家具与窗位；物件提示按悬停出现。测试/审阅模式自动静音。
- **渲染与阴影**：桌面使用 Forward+，在 Mac 上用 Metal。保留城市资产的法线与粗糙度贴图，补齐程序墙面/楼板的材质，使用各向异性过滤、环境遮蔽和分级太阳阴影；近景缩短阴影覆盖距离以集中精度。外墙封闭时不绘制看不见的室内陈设，远景建筑合批。它没有光线追踪、完整实时全局光照、影视级皮肤或布料模拟。
- **战斗与成长**：保留四支小队、十六名独立士兵、逐层驻防、弹匣/备用弹、经验与老兵晋升、感染者后期强化、医疗修理、手雷、任务结算与存档。伤害反馈包括受击动作、少量暗红飞溅、血迹、弹壳与湿脚印；瞬态效果有数量与生命周期限制。地表影响速度，不能等同于全场景刚体物理。

当前仍是**一个街区、正式撤离与短程护送的开发版本**。尚没有完整战役、全城市自由探索、联网合作、Steam 成就/云存档、完整手柄操作或最终商业级角色与音频。不能把这个包当成已经达到 Steam 正式发行品质的成品。

原生存档从 v0.8 起写入 `user://operations-v1/action/<行动编号>/` 和 `trial/<演练编号>/`。每次写入新的代际文件，临时文件经长度、SHA-256 和模拟数据校验后重命名发布；写入中断不会替换旧代际。分别保留两份有效自动/手动存档和两份里程碑（建立行动、首次命令、开始战斗、目标进展和行动结束），自动保存间隔 20 秒。最新文件损坏时回退有效代际并提示，损坏文件保留以便诊断。Godot 的 `flush` 不提供断电时磁盘控制器级的持久性保证。

macOS 的 `user://` 默认位于 `~/Library/Application Support/Godot/app_userdata/封锁线 · 最后街区/`。旧版 `blockade-v05-save.dat`、`blockade-v04-save.dat`、`blockade-save.dat` 会在菜单提供显式导入；导入创建正式行动并保留原始文件，成功导入的相同内容不重复列出。楼层、成长与搜索字段按现有迁移规则补齐，旧战斗不注入新人群；浏览器版存档不兼容。启动菜单不会自动建立行动或写入存档。

## 原生开发与检查

```sh
./scripts/native-check.sh
./scripts/native-build.sh
```

检查脚本先导入资源，再运行 `native/tests/test_simulation.gd`、`native/tests/test_interface.gd` 、`native/tests/test_lifecycle.gd` 、`native/tests/test_street_life.gd` 、`native/tests/test_field_art.gd`、`native/tests/test_operations.gd`、`native/tests/test_command_feedback.gd` 、`native/tests/test_command_ui.gd` 和 `native/tests/test_audio.gd`。默认使用仓库 `tools/Godot.app`；其他路径可通过 `GODOT_BIN=/absolute/path/to/Godot` 指定。规则检查覆盖街道与室内寻路、楼梯连续运动、每层窗位容量、楼板与内墙遮挡、破门追击、资源消耗、队员成长、后期感染者特性、旧存档迁移与损坏存档拒绝，以及合法命令和正常资源下的撤离策略。界面检查通过实际 Viewport 事件分发验证交互；生命周期检查覆盖跟随对象阵亡后的镜头行为、恢复城市与重新开局时旧地图/角色/射击特效的清理，以及新场景与当前建筑尺寸的一致性。性能复查脚本 `native/tests/profile_scene.gd` 会静音、强制实际绘制，并在每个短场景预热 15 帧后记录 30 帧。v0.7 历史测量的总览/近景中位耗时约 28.6 / 19.6 ms，78 名感染者的人工拥挤场景约 33.1 ms；性能记录见 `artifacts/v07/performance.txt`，设备为 M2 Pro、1280 × 800；短样本并不代表所有设备或整局帧率。`native/tests/render_scene.gd` 保存实际游戏截图，自动检查与截图均不读写玩家存档。

行人/物件检查覆盖追逃受伤、抵达家具后工作、打断、一次性物资和保存恢复。新增角色检查在 200 帧的跑动、转向、受伤和开火中测量双手与武器的接触误差，并检查表情触发、暂停、收枪和叶片近远网格。`render_anatomy.gd` 输出实际角色面部、眨眼、受击表情、手部与树叶近景；`render_field_details.gd` 检查装备和三类树形。所有引擎测试均使用 Dummy 无声音频驱动。自动检查不代替真人操作、美术评价或 Windows 实机兼容性测试。v0.8 新增故障注入、校验损坏回退、旧档只读导入、试玩隔离、操作中断保留状态、队列重校验/取消、两种真实窗口尺寸的事件分发测试。`native/tests/render_command_states.gd -- /绝对输出目录` 渲染五种指挥状态及队列/行动档案；这些测试只用 `artifacts/v08` 中的隔离存档目录。

macOS 打包脚本需要 macOS、Godot 4.7.2 及 `tools/templates/macos.zip`。它在临时目录导出，附带引擎与资产许可，进行本地 ad-hoc 签名并验证后生成 `builds/Blockade-v0.14.23.app` 和 `builds/Blockade-v0.14.23-macOS.zip`。同一版本重新打包前请关闭同版本应用。脚本保留旧版产物。

Windows 可在当前 Mac 上交叉导出，不需要安装 Wine、rcedit 或 Visual Studio：

```sh
# 只准备模板与检查必需文件，不导入或导出游戏
./scripts/native-build-windows.sh --prepare-only

# 源码检查完成后生成 Windows x86_64 文件夹和 ZIP
./scripts/native-build-windows.sh
```

脚本从本地官方 `tools/downloads/Godot_v4.7.2-stable_export_templates.tpz` 仅提取 `windows_release_x86_64.exe` 到 `tools/templates/`，导出预设通过 `custom_template/release` 使用它。采用独立 PCK，关闭 EXE 图标/版本资源修改与代码签名，避免额外工具依赖，因此 EXE 文件属性和图标仍来自引擎模板。ZIP 包含可执行文件、PCK、运行说明与全部许可声明；导出成功不等于已在 Windows 运行验证。

- `native/scripts/simulation.gd`：可独立无窗口运行的移动、战斗、经济和任务规则。
- `native/scripts/world_data.gd`：建筑、逐层布局、窗位、地表与小队配置。
- `native/scripts/main.gd`：输入、战术/近景镜头、存档、音效和场景调度。
- `native/scripts/city_visuals.gd` / `room_details.gd`：城市、室内陈设和渲染。
- `native/scripts/field_visual.gd` / `field_uniform.gd` / `field_rifle.gd` / `equipment_visual.gd`：军装蒙皮、装备绑定、原创步枪与材质。
- `native/scripts/field_face.gd` / `rifle_pose.gd`：皮肤、眼睛、表情、双手持枪约束。
- `native/scripts/human_visual.gd` / `actor_visual.gd`：基础骨骼、动作和特效。
- `native/scripts/urban_trees.gd` / `surface_library.gd`：三种树形、叶片实例与扫描材质。
- `native/scripts/street_life.gd`：行人巡行、惊慌、逃生和获救规则。
- `native/scripts/hud.gd` / `building_plan.gd` / `tactical_overlay.gd`：界面、真实楼层平面图与场景标记。
- `native/export_presets.cfg`：macOS Universal 与 Windows x86_64 导出配置。

开发与打包使用 [Godot 官方 4.7.2 发布包](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)及同版本导出模板。Godot 采用 [MIT 许可](https://godotengine.org/license/)，分发时保留引擎许可与第三方组件声明，参见 [Godot 官方许可说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)。引擎、模板和下载模型均不是本项目原创资产。

完整资产来源、适用许可和修改记录保存在 `native/assets/licenses/`：包括引擎、城市、室内道具、街道道具及角色来源。游戏资源包包含这些文本；macOS 应用另在 `Contents/Resources/ThirdPartyNotices/` 附可读副本，Windows ZIP 在 `ThirdPartyNotices/` 附副本。角色的基础骨骼动画来自原始资源，运行时姿态校正与有限特效为项目实现。

辅助开发可使用 `scripts/assistant-review.py` 调用本机已登录的 OpenCode，包括通过已配置服务调用 Claude。每次显式指定模型，只提供任务需要的代码片段；脚本禁用辅助模型的工具调用与写入权限，使用独立数据库，并保存输出和用量供主开发者核查。调用格式为 `python3 scripts/assistant-review.py --model provider/model --input /path/to/task.txt --output artifacts/assistant-review/result.json`。需要单独安装和登录 OpenCode；模型服务的用量按该账号规则计算。它不是游戏运行依赖，模型审阅意见仍需结合完整代码及测试确认。

角色身体与基础动画资产来自 [Quaternius Universal Base Characters](https://quaternius.itch.io/universal-base-characters)、[Universal Animation Library](https://quaternius.itch.io/universal-animation-library)、[Modular Character Outfits](https://quaternius.itch.io/modular-character-outfits-fantasy) 和 [Polyy.AI Zombies Pack](https://polyyai.itch.io/3d-zombies-pack)。下载的免费版本附 CC0 许可；授权文本、源地址和下载 SHA256 保存在 `native/assets/licenses/Adult-*.txt`。Polyy.AI 的作者标注该感染者资源使用 AI 辅助，应在将来的发行资料中如实记录。角色组合可通过 `scripts/prepare-characters.py` 从 `tools/assets-downloads/v05/` 中的源包重新生成。

v0.6 扫描材质来自 [Poly Haven](https://polyhaven.com/license)，共九组、36 张 2K 地表与树皮贴图，按其 CC0 许可保留来源和文件哈希。项目自制部分与第三方基础的边界记录在 `Field-Art-Sources.txt`；原科幻候选已排除，不进入发布包。本轮仅修改美术与表现，继续兼容 v0.5 存档格式。

v0.7 的头部、手和表情形状使用 [MakeHuman 核心图形资产](https://www.makehumancommunity.org/about/license.html)，皮肤来自 [CC0 男性皮肤包](https://static.makehumancommunity.org/assets/assetpacks/skins02.html)中的 Mindfront Aksel。资源许可与程序源码许可分别处理，本游戏只使用图形资产和骨骼/权重数据，不包含 MakeHuman 程序源码。详见 `Realistic-Characters-Sources.txt`。原始下载和提取贴图的哈希固定在 `scripts/realistic-assets.json`；`python3 scripts/fetch-realistic-assets.py --verify-only` 可离线核验，不带参数时按需下载并验证。重新生成网格需先运行 `native/tests/export_character_rig.gd`，再使用 Python 3 + NumPy 运行 `scripts/prepare-realistic-parts.py`，最后以 Godot 执行 `native/tests/bake_realistic_parts.gd`；正常运行游戏无需 Python 或这些源文件。

本次交互参考 [《英雄连 3》UX 设计师说明](https://smwarwick.com/coh3.html) 和 [Feral 的《英雄连》命令轮说明](https://www.feralinteractive.com/en/news/company-of-heroes-for-ipad-the-command-wheel/)，将情境命令、任务反馈与暂停队列用于本项目，未复制其美术或源码。渲染配置依据 [Godot 渲染器说明](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) 与实际 GPU 检查。

系统设计参考 [Infection Free Zone 官方介绍](https://store.steampowered.com/app/1465460/Infection_Free_Zone/)的建筑再利用、[They Are Billions 开发商介绍](https://www.numantiangames.com/TheyAreBillions/)的暂停指挥与防线压力，以及 [Valve 的 Left 4 Dead AI 演讲](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)讨论的战斗节奏。当前敌群采用确定的波次与特性规则，未实现这些作品全部机制，也未使用其角色、场景、美术或源码。

---

## Legacy：岔路工坊 · Forkfoundry v0.2

可玩的单人肉鸽塔防开发版本。先选择统领、远征环境与难度，再通过地形扩张、塔的专精分支、可拆装模块和整局遗物塑造防线。

### 试玩

双击 `dist/Forkfoundry.html`，用现代桌面浏览器打开。该文件包含游戏运行所需的代码与资源，可离线试玩。

开发预览使用 Node.js 20 或更新版本，无需安装 npm 依赖：

```sh
npm start
```

打开 `http://127.0.0.1:4173`。推荐桌面浏览器、鼠标与较宽的窗口。窄屏会缩小战场并调整面板位置。

### 这版增加了什么

- **远征设定**：三名统领、三种环境、三档难度。统领拥有不同被动与可瞄准的主动技能；沙漠、雪原和森林具有实际规则差异。
- **塔的成长路线**：六种基础塔，每种拥有两个互斥专精分支。升级至二级后可以选择专精，再用两个模块槽补足构筑。
- **新角色与协作**：炼金塔叠加毒素；信标提供附近防御塔的攻速光环；原有连弩、火炮、冰棱和电弧继续承担单体、爆破、控制与连锁输出。
- **整局构筑**：第 3、6、9 波结束后，除了模块奖励，还可选择影响整局的遗物，再扩张新的地形。
- **敌人应对**：装甲、护盾、治疗、分裂与其他特殊敌人需要不同处理方式；最终 Boss 会蓄力干扰防御塔，且在生命降低后根据环境召唤援军、加速或重建护盾。
- **表现与信息**：重做战场表现和界面，并提供构筑、技能与敌人信息。暂停、加速、保存续玩和失败复盘继续保留。

### 核心玩法

1. 选择统领、远征环境和难度。设定效果会在选择界面说明，进入远征后保持固定。
2. 选择第一片地形。**峡谷**给区域内的塔增伤，但可建造位置有限；**矿区**增加入口、敌人和结算收益；**湿地**减速，但减少结算收益。
3. 点击底部防御塔，再点击道路旁的空地部署。浅色圆环显示射程。留意入口、路线交汇和终点的覆盖。
4. 点击防御塔进行升级、专精或模块改造。每座塔有两个模块槽；整备时可免费拆装、搬迁，回收返还 80% 投入与全部模块。
5. 查看下一波敌情再开战。战斗中可以暂停、加速、调整索敌、使用应急超载或统领技能；建造和改造需等下一次整备。
6. 每波结束选择模块；第 3、6、9 波额外选择遗物并扩张。守住第 12 波即完成本次远征。

建议先从标准难度开始，尝试「冰棱控制＋碎甲火炮」「毒素持续伤害＋长路线」或「信标强化密集火力」。这些是构筑方向，不保证所有配置和操作都能通关。

### 保存和构建

进度自动写入当前浏览器的 localStorage。不同浏览器、网址和离线文件不共享存档。浏览器清理数据会删除进度；限制本地文件存储的浏览器可改用 `npm start`。恢复战斗和切换标签页后自动暂停，准备好再继续。

v0.2 修改了保存结构；不兼容的旧版存档不会载入。

```sh
npm test
npm run check
npm run build
```

测试包括四区全部 81 种地形组合的路线连通、资源和模块回收、专精互斥与花费、统领技能的目标和冷却、环境/难度规则、遗物领取、新塔的真实效果、战斗保存恢复，以及用真实资源完成十二波的自动玩家。

### 文件结构

- `src/engine.mjs`：不依赖浏览器的战斗、经济、远征设定与构筑规则。
- `src/render.mjs`：战场、单位、攻击与技能效果。
- `src/app.mjs`：远征选择、面板、输入、保存和音效。
- `src/style.css`：桌面与窄屏布局。
- `assets/`：游戏使用的视觉资源。
- `scripts/package.mjs`：打包离线单文件版本。
- `tests/engine.test.mjs`：规则与完整战斗测试。

### 设计参照与开发边界

参考的是成熟塔防的系统设计方向：

- [Kingdom Rush: Alliance — Ironhide](https://www.ironhidegames.com/Games/kingdom-rush-alliance)：塔、英雄与不同敌人之间的应对关系。
- [Bloons TD 6 — Ninja Kiwi 发布页](https://play.google.com/store/apps/details?id=com.ninjakiwi.bloonstd6)：防御塔分支成长与技能选择。
- [Emberward — Steam](https://store.steampowered.com/app/2459550/Emberward/)：地形与肉鸽构筑的结合。

本项目没有使用这些游戏的角色、关卡、美术或源码。本版依然是开发中的可玩版本：十二波、四次地形选择、一个最终 Boss。统领以被动和指向技能实现，尚不是可在地图上移动的英雄单位；没有完整战役地图、剧情关卡或联网合作。

尚未提供 Steam 原生发行包、成就/云存档、完整手柄操作或最终商业级音频与内容量。自动测试只证明规则和特定策略能运行，并不能代替真人试玩和平衡测试；也不构成商业品质或盈利保证。

本批使用本机 OpenCode 调用 Claude Haiku 做存档架构、命令校验和集成后的存档路径审阅；只发送限定源码片段，工具权限关闭，修改与最终验证由本地工作流完成。一次审阅输出达到上限而截断，因此仅采用已返回且能在源码中核实的意见，不将审阅作为测试通过的依据。可复用 `scripts/assistant-review.py` 传入明确模型、输入和输出路径；审阅记录位于忽略的 `artifacts/v08/assist`，不上传凭据或本地会话数据库。
