# 封锁线 · 最后街区 / Blockade v0.9.0

原生 Godot 3D 单人战术生存开发版。四支小队、十六名独立士兵在街区调动，进入不同楼层与房间，利用窗位火力、有限补给和救援行动守到撤离窗口。原来的《岔路工坊》浏览器塔防作为 legacy 版本保留，入口见文末。

## 从源码运行

仓库包含原生游戏源码、运行所需的模型/贴图、检查脚本和素材许可。安装 [Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)，导入 `native/project.godot`，等待资源首次导入完成后运行项目即可。浏览器原型使用 Node.js 20+，执行 `npm start`；生成离线试玩文件使用 `npm run build`。

`builds/`、`dist/`、`tools/` 和 `artifacts/` 是本地生成或下载的目录，不在 Git 仓库中。下文的应用包、截图和性能日志路径是本地开发产物，克隆后需自行生成。Godot 缓存、玩家存档、AI 工具会话和凭据也不上传。导出桌面安装包还需要同版本的官方导出模板，位置见打包脚本。

检查脚本默认使用 `tools/Godot.app`；使用已安装的编辑器时，可设置 `GODOT_BIN` 为其可执行文件的绝对路径。自动测试统一使用 `--headless --audio-driver Dummy`，不创建桌面游戏窗口、不播放声音。不要直接运行渲染截图脚本或性能脚本打扰用户桌面；真实 GPU 画面检查应在独立渲染环境中进行。

## 原生版试玩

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

macOS 打包脚本需要 macOS、Godot 4.7.2 及 `tools/templates/macos.zip`。它在临时目录导出，附带引擎与资产许可，进行本地 ad-hoc 签名并验证后生成 `builds/Blockade-v0.9.0.app` 和 `builds/Blockade-v0.9.0-macOS.zip`。重新打包前关闭 v0.9.0 应用；脚本不改动旧版产物。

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
