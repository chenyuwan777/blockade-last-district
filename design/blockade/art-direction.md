# 滨河公寓二楼 · 美术目标

用内置 ImageGen 以仓库早期[二楼界面截图](../../artifacts/v09/ui-review/1280x800-05-floor.png)作参考生成。原始截图保留在本机。这是制作参照，房间、窗位和楼梯以游戏寻路实测为准。图里的电灯对应恢复供电后的气氛，厨房和餐厅的安排也允许调整。

![滨河公寓二楼切面美术目标](apartment-2f.png)

## 给建模和灯光的要求

1. 关掉纹理，也能从窗洞进深、雨棚、楼梯平台与扶手读出房子怎么建、怎么走。
2. 恢复材质，磨损只出现在经常经过、摸到或淋到的位置。通往窗位的路线留空，士兵站在窗前仍有清楚的轮廓。
3. 街面冷光和屋内局部光分开。断电时利用门窗透光、应急灯保持通行区可读，来电时才亮起店面和床头灯。
4. 零碎家什放在有人使用的地方。厨房靠水槽放洗洁精，客厅的热水瓶和两副碗筷交代住户刚离开。远景只需看清家具组和通道。

## 带完整界面的美术目标

![滨河公寓二楼及指挥界面](apartment-2f-hud.png)

第二张图由内置 ImageGen 参考第一张生成，用于确定画面密度、界面分区与队员肖像风格。图上的分工、进度和地图是示意。正式界面需由实时数据绘制并接受输入。

## 带界面版完整提示词

```text
Use case: ui-mockup. Create ONE high fidelity landscape 16:10 gameplay screen concept for an original Chinese PC squad tactics game. Image 1 is the approved environment design and is the MAIN IMAGE TO PRESERVE. Preserve this incredibly detailed realistic apartment cutaway, its exact high oblique tactical camera, richly furnished rooms, small helmeted figures in position, rain-darkened street, time of day, and photographic lighting. Keep the family apartment and stairwell as large and sharp as possible, with all of its domestic detail clearly readable. If needed extend the peripheral street slightly so HUD does not block the apartment. Do not draw a monitor frame and do not include comparison views.
Add an impeccably art-directed and functional compact Chinese-language tactics game HUD over the environment. Strong visual hierarchy. Precision, calmness and legibility of a professional PC strategy game. Opaque charcoal green gunmetal, slightly translucent matte only on outer edges, warm bone sans-serif crisp simplified Chinese typography, one amber active accent, muted sage green health, thin precision line icons, small dividers, tiny squared corners. Do not add a large game title, decorative corner ornaments, logos, a vignette, gradients, sci-fi glow, chat UI or watermarks. Never lay labels across furniture or soldiers. Let the world fill almost the entire screen; reserved central space.
UPPER LEFT: compact horizontal dark strip with a tiny custom topographic street symbol and text “第七区” followed by one slim divider and “救援 0/12” then “已供电” with a tiny power icon. UPPER RIGHT: small strip with a clock icon and “02:14”, a simple pause icon, and “1×”. TOP CENTER clear.
RIGHT EDGE: a single slim and short right-aligned building inspector just under the upper right strip, dark green charcoal field. Header “滨河公寓” and a restrained little outline building symbol. Row of small floor selector tabs exactly “1F   2F   3F   4F” with 2F filled in amber. Below, clean thin-line miniature architectural floor diagram in muted sage with a staircase, 4 amber soldier dots (one at stairs, three at street-facing windows). Use the exact lines “3 人驻窗 · 1 人警戒” and “整栋搜救中” with a partially filled small amber progress bar and “剩余 7 秒”. No other microtext.
LOWER LEFT: small cartographic square minimap with clear muted streets and a few squad markers. BOTTOM CENTER: single row of exactly FOUR compact low-height squad selectors, dark backgrounds, integrated original semi-realistic face portraits cropped at the shoulders on the left, distinct Chinese adult soldiers wearing olive helmets, one different portrait per card. Readable labels exactly “1 步枪队”, “2 火力组”, “3 医疗组”, “4 工程组”, each showing “4/4” and a very thin health bar. Selected first card indicated by one amber edge. LOWER RIGHT: tight dark 3 by 3 fixed order pad with simple line icons and nine clear short labels, row 1 “移动” “推进” “驻窗”, row 2 “固守” “撤退” “自救”, row 3 “补给” “修理” “手雷”. No superfluous text, no floating targeting lines. The finished image must feel like a restrained premium tactical PC game using the exact same beautiful approved scene as its focal point.
```

## 无界面版完整提示词

```text
Use case: style-transfer. Asset type: one horizontal photorealistic 3D environment art direction study for the creator's original game 封锁线·最后街区.
Image 1 is an early screenshot of the user's own game. Rebuild this view as a premium lifelike high-detail real-time game render of a believable older Chinese residential apartment block, seen from the SAME high oblique top-down tactical camera, with the SECOND FLOOR ceiling and all floors above it cut away. Preserve the rectangular building footprint and orientation, the real stairwell slightly to the right of center, the corner shop below facing the street and the zebra crossing at left. Remove EVERY bit of UI, HUD, map, symbols, squad icons, markers, arrows, overlay, and all legible text. Fill the entire landscape frame with the 3D scene. Move slightly closer so the open apartment floor occupies most of the frame.
In the exposed, walkable second floor: short cutaway walls with convincing thickness and warm chalk plaster, domestic rooms on both sides, a clear connected route to a stair opening with iron railings, scuffed terrazzo treads, landing and worn green painted dado. An ordinary family lives here. Make every space feel inhabited with functional arrangements at realistic scale. Left back a small bedroom with pale rumpled quilt and wardrobe, near left a lived-in lounge with old sofa, TV cabinet, a thermos, unfinished meal and two mismatched chairs, far right a small tiled kitchen with sink, stove and upper cabinets and a distinct bathroom. Maintain uncluttered continuous footpaths, modest scale domestic doorways, avoid huge empty hall. Four small but legible adult rescue squad figures in muted olive field uniforms and helmets at separate windows and near landing, realistic body proportions at room scale, alert posture, one kneeling, one turning. No combat, no blood.
Street and facade: worn small off-white square ceramic tiles; different aging on each window; rusty outer security grilles, air conditioning condensers with brackets, pipes, green striped shop canopy, one bicycle, tree foliage partly framing lower left, chipped curb ramp, faded paint on granular repaired asphalt, damp darkening confined to gutters. Adjacent apartment facades carry washing and potted plants. Natural cool cloudy blue late afternoon after rain with a few warm practical lights. Beautiful material separation, realistic soft ambient occlusion, physically consistent directional shadows, subtle bounced light and color. Clear restrained photographic palette, crisp deep focus across the entire 3D view, strong spatial readability, no fog or blur, no tilt shift, no toy scale, no plastic look, no painterly brushwork, no diagram or floating dollhouse.
```
