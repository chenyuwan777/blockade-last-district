extends Node3D
## Live model viewer. Uses the same actors, expression rig and reload animation
## as the apartment. Its timeline never advances the actual encounter.
const Actor=preload("res://hold/defender.gd")
const NAMES=["陆骁","陈川","林野","周岳","西装感染者","制服感染者","厨师感染者","奔跑者"]
const ROLES=["西窗步枪手","南窗机枪手","楼梯口工兵","机动支援","街巷 · 步行","街巷 · 步行","街巷 · 步行","街巷 · 突进"]
const GOLD=Color("ffd093")
const IVORY=Color("f4eee0")
const STEEL=Color("b3c2c5")
var game
var actor
var lens=Camera3D.new()
var lamps=[]
var light_mode=0
var ui
var title
var caption
var names=[]
var views=[]
var activity
var play_button
var rotate_button
var light_button
var selected=0
var framing=0
var action=0
var playing=true
var turntable=false
var clock=0.
var heading=.47
var elevation=.078
var distance=.68
var dragging=false
var target=Vector3.ZERO
var head_index
var binding
var hand_index
var accents=[]

func setup(owner_game):
	game=owner_game
	name="CharacterStudy"
	position=Vector3(0,115,0)
	add_child(lens)
	lens.current=true
	lens.near=.024
	lens.far=16.
	lens.fov=27.
	_room()
	_controls()
	pick(0)
	state()

func _room():
	var env=Environment.new()
	var sky=Sky.new()
	var boxes=ShaderMaterial.new()
	boxes.shader=preload("res://hold/softbox.gdshader")
	sky.sky_material=boxes
	env.sky=sky
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("19232b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cad7e1")
	env.ambient_light_energy=.31
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.19
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled=game.clarity>0
		env.ssao_radius=.152
		env.ssao_intensity=1.87
		env.ssao_detail=.8
	lens.environment=env
	var matte=StandardMaterial3D.new()
	matte.albedo_color=Color("2f3b40")
	matte.roughness=.94
	for i in 2:
		var node=MeshInstance3D.new()
		var cylinder=CylinderMesh.new()
		cylinder.radial_segments=96
		cylinder.top_radius=4.92
		cylinder.bottom_radius=4.92
		cylinder.height=9. if i else .075
		cylinder.flip_faces=i==1
		cylinder.cap_bottom=i==0
		node.position.y=3.4 if i else -.039
		node.mesh=cylinder
		node.material_override=matte
		add_child(node)
	for p in [Vector3(1.04,2.26,1.18),Vector3(-1.12,1.49,.994),Vector3(-.84,2.16,-1.12)]:
		var light=OmniLight3D.new()
		light.position=p
		light.omni_range=5.32
		light.omni_attenuation=1.39
		light.light_size=.274
		light.shadow_enabled=lamps.is_empty() and game.clarity>0
		light.shadow_bias=.024
		light.shadow_normal_bias=.19
		add_child(light)
		lamps.append(light)
	var backdrop=OmniLight3D.new()
	backdrop.position=Vector3(-2.14,1.57,-3.28)
	backdrop.omni_range=2.35
	backdrop.light_color=Color("89acbc")
	backdrop.light_energy=1.98
	add_child(backdrop)
	_lighting()

func _lighting():
	var colors=[["ffdfba","b0cce7","c4e9ff"],["ebf2ff","e9f4ff","ffeddb"],["f5b16c","7191b8","92caff"]][light_mode]
	var power=[[2.57,1.08,3.92],[2.461,1.979,2.65],[1.872,.673,4.89]][light_mode]
	for i in 3:
		lamps[i].light_color=Color(colors[i])
		lamps[i].light_energy=power[i]
	lens.environment.ambient_light_energy=[.31,.42,.168][light_mode]

func _palette():
	light_mode=(light_mode+1)%3
	_lighting()
	state()

func pick(id:int):
	selected=posmod(id,NAMES.size())
	if is_instance_valid(actor):
		actor.hide()
		actor.queue_free()
	actor=Actor.new()
	add_child(actor)
	var enemy=selected>=4
	var role=Actor.ROLE[selected] if not enemy else "runner" if selected==7 else "walker"
	actor.setup(enemy,Color("677259"),role,selected%4)
	var rig=actor.skeleton
	head_index=rig.find_bone("Head_2")
	hand_index=rig.find_bone("Index1.L")
	binding=rig.get_bone_global_rest(head_index).affine_inverse()*rig.global_transform.affine_inverse()*actor.global_transform
	clock=0.
	action=0
	playing=true
	_pose(.016)
	frame(framing)

func frame(index:int):
	framing=index
	heading=[.47,1.35,.665,.433][index]
	elevation=[.078,.227,.091,.079][index]
	distance=([.68,1.24,2.21,4.47] if selected<4 else [.891,1.8,2.95,4.77])[index]
	target=_focus()
	_position_camera()
	state()

func _focus():
	var rig=actor.skeleton
	var local=global_transform.affine_inverse()*rig.global_transform
	var bone=local*rig.get_bone_global_pose(head_index)
	var head=bone*binding*Vector3(0,1.686,.06)
	if actor.enemy_face!=null:head=bone*binding*actor.enemy_face.binding*Vector3(0,1.686,.06)
	if framing==0:return head
	if framing==1:
		if selected<4:return actor.weapon.transform*Vector3(-.025,-.033,0)+actor.magazine.position*.32
		if hand_index>=0:return local*rig.get_bone_global_pose(hand_index).origin
		return head-Vector3.UP*.4
	if framing==2:return head*.38+Vector3(0,.71,.105)
	return Vector3(0,.91,.036)

func _position_camera():
	var axis=Vector3(sin(heading)*cos(elevation),sin(elevation),cos(heading)*cos(elevation))
	var right=Vector3(cos(heading),0,-sin(heading))
	# Leave space on the left for the cast list. Recenter when the UI is hidden.
	var at=target-right*(distance*.061 if ui.visible else 0.)
	lens.position=at+axis*distance
	lens.look_at(to_global(at),Vector3.UP)

func _pose(dt:float):
	var cycle=fmod(clock,6.)
	var data={"hp":100.,"attack_flash":0.,"target":-1,"pitch":-.098,"reload":0.}
	if selected<4:
		if action==1:
			data.target=0
			data.pitch=.049*sin(cycle*1.0472)-.031
			if cycle>.8 and cycle<4.2 and fmod(cycle,.65)<.112:
				data.attack_flash=.1
				if actor._shot_cooldown<=0:actor.shoot()
		elif action==2:
			var beat=fmod(clock,3.62)
			data.reload=2.25-beat if beat>=.6 and beat<2.25 else 0.
		elif action==3:
			data.hp=41.
			data.pitch=-.274
			data.target=0 if cycle>3.1 else -1
	elif action==1:
		data.attack_flash=.35 if fmod(clock,1.595)<.118 else 0.
	actor.pose(data,dt)

func _process(delta):
	if actor==null:return
	var dt=minf(delta,.0667)
	if playing:
		clock+=dt
		_pose(dt)
	if turntable and not dragging:heading+=dt*.29
	target=target.lerp(_focus(),1.-exp(-dt*(24. if framing==0 else 12.)))
	_position_camera()

func _step_action():
	action=(action+1)%(4 if selected<4 else 2)
	playing=true
	clock=0.
	actor._last_hp=-1
	_pose(.016)
	state()

func _play():
	playing=not playing
	actor._paused=not playing
	state()

func _spin():
	turntable=not turntable
	state()

func _zoom(factor):
	distance=clampf(distance*factor,.329 if framing==0 else .57,5.85)
	_position_camera()

func interact(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_P:game.study()
			KEY_1,KEY_2,KEY_3,KEY_4:frame(e.keycode-KEY_1)
			KEY_LEFT:pick(selected-1)
			KEY_RIGHT:pick(selected+1)
			KEY_SPACE:_play()
			KEY_A:_step_action()
			KEY_L:_palette()
			KEY_R:_spin()
			KEY_H:ui.visible=not ui.visible
			KEY_G:
				game.cycle_clarity()
				lens.environment.ssao_enabled=game.clarity>0 and RenderingServer.get_current_rendering_method()=="forward_plus"
				lamps[0].shadow_enabled=game.clarity>0
				state()
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:dragging=e.pressed
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_UP:_zoom(.91)
		elif e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_zoom(1./.91)
	elif e is InputEventMouseMotion and dragging:
		_rotate(e.relative*.006)
	elif e is InputEventMagnifyGesture:_zoom(1./maxf(e.factor,.1))
	elif e is InputEventPanGesture:_rotate(e.delta*.042)

func _rotate(delta):
	turntable=false
	heading-=delta.x
	elevation=clampf(elevation+delta.y,-.41,1.12)
	_position_camera()
	state()

func _controls():
	var h=game.hud
	var layer=CanvasLayer.new()
	layer.layer=4
	add_child(layer)
	ui=Control.new()
	layer.add_child(ui)
	ui.theme=h.ui.theme
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var column=VBoxContainer.new()
	ui.add_child(column)
	column.position=Vector2(32,31)
	column.custom_minimum_size.x=171
	column.add_theme_constant_override("separation",6)
	h.text(column,"滨河公寓   /   人物",15,GOLD)
	title=h.text(column,"",32,IVORY)
	caption=h.text(column,"",14,STEEL)
	h.text(column,"",7)
	for i in NAMES.size():
		if i==4:h.text(column,"街巷",13,STEEL)
		var b=h.button(column,"  %02d    %s"%[i+1,NAMES[i]],pick.bind(i))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=37
		names.append(b)
	var corner=h.row(ui,8)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	corner.offset_right=-26
	corner.offset_top=24
	corner.offset_left=-26
	corner.offset_bottom=64
	light_button=h.button(corner,"窗光",_palette,"L 切换窗光、白光和夜灯")
	var exit=h.button(corner,"  进入防守   ›  " if game.sim.mode=="ready" else "  返回公寓   ›  ",game.study,"P 或 Esc 返回公寓")
	exit.add_theme_stylebox_override("normal",h.selected_style)
	exit.add_theme_color_override("font_color",GOLD)
	var strip=h.panel(ui)
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	strip.grow_horizontal=Control.GROW_DIRECTION_BOTH
	strip.grow_vertical=Control.GROW_DIRECTION_BEGIN
	strip.offset_bottom=-23
	strip.offset_top=-23
	var box=VBoxContainer.new()
	strip.add_child(box)
	box.add_theme_constant_override("separation",7)
	var row=h.row(box,6)
	for i in 4:
		var b=h.button(row,["1  面部","2  手部","3  半身","4  全身"][i],frame.bind(i))
		b.custom_minimum_size.x=86
		views.append(b)
	activity=h.button(row,"动作 · 观察",_step_action,"A 轮换动作")
	activity.custom_minimum_size.x=120
	rotate_button=h.button(row,"环绕",_spin,"R 自动环绕")
	rotate_button.custom_minimum_size.x=64
	play_button=h.button(row,"暂停",_play,"空格 暂停或继续人物动作")
	play_button.custom_minimum_size.x=64
	var note=h.text(box,"",13,STEEL)
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	accents=[note,h.style(Color("101a1e94"),Color("80999138"),8),h.style(Color("483923ed"),GOLD,8)]

func state():
	title.text=NAMES[selected]
	caption.text=ROLES[selected]
	for group in [names,views]:
		for i in group.size():
			var active=i==(selected if group==names else framing)
			group[i].add_theme_stylebox_override("normal",accents[2 if active else 1])
			group[i].add_theme_color_override("font_color",GOLD if active else IVORY)
	play_button.text="暂停" if playing else "继续"
	activity.text="动作 · "+(["观察","瞄准","换弹","疲惫"][action] if selected<4 else ["游荡","扑击"][action])
	rotate_button.text="停止" if turntable else "环绕"
	light_button.text="光线 · "+["窗光","白光","夜灯"][light_mode]
	accents[0].text="拖动旋转    滚轮或捏合缩放    ← → 切换人物    H 隐藏界面    G 画质 · "+["流畅","清晰","精细"][game.clarity]
