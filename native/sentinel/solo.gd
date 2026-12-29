extends "res://sentinel/wardrobe.gd"
## A self-contained performance. No gameplay state, audio, actor pool or save data.
const Controls=preload("res://sentinel/controls.gd")
const Perform=preload("res://sentinel/take.gd")
var review_mode=false

var lens=Camera3D.new()
var ui
var lamps=[]
var framing=0
var orbit=false
var playing=true
var slow=false
var high=true
var yaw=.45
var elevation=.024
var distance=.95
var focus=Vector3.ZERO
var pan=Vector2.ZERO
var dragging=0

func _init():
	take=Perform.new()

func _ready():
	review_mode=review_mode or DisplayServer.get_name()=="headless"
	get_window().title="封锁线   /   陆骁"
	get_window().min_size=Vector2i(1000,680)
	add_child(lens)
	lens.current=true
	lens.near=.013
	lens.far=22.
	lens.fov=27.
	_room()
	take.build(self)
	_actor()
	take.sample(0.)
	_animate(0.)
	_frame(0)
	ui=Controls.new()
	add_child(ui)
	ui.setup(self)
	get_viewport().size_changed.connect(_quality)
	_quality()
	if review_mode:print("SENTINEL loaded  ",face.mesh.surface_get_array_len(0)," vertices  ",take.lengths," frames")

func _room():
	var env=Environment.new()
	var sky=Sky.new()
	sky.sky_material=shader(preload("res://hold/softbox.gdshader"))
	env.sky=sky
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("18242b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cedce4")
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.14
	env.ssao_radius=.087
	env.ssao_intensity=1.23
	env.ssao_detail=.72
	lens.environment=env
	var matte=StandardMaterial3D.new()
	matte.albedo_color=Color("2b373d")
	matte.roughness=.92
	for i in 2:
		var wall=CylinderMesh.new()
		wall.radial_segments=128
		wall.top_radius=6.22
		wall.bottom_radius=6.22
		wall.height=12. if i else .056
		wall.flip_faces=i==1
		wall.cap_bottom=i==0
		wall.cap_top=i==0
		Surface.put(self,"Cyclorama",wall,matte).position.y=3.1 if i else -.029
	for p in [Vector3(1.04,2.26,1.18),Vector3(-1.12,1.49,.994),Vector3(-.84,2.16,-1.12),Vector3(-1.14,1.46,-4.21)]:
		var lamp=OmniLight3D.new()
		add_child(lamp)
		lamp.position=p
		lamp.omni_range=4.5 if lamps.size()!=3 else 3.45
		lamp.omni_attenuation=1.39
		lamp.light_size=.24
		lamp.shadow_enabled=lamps.is_empty()
		lamp.shadow_bias=.015
		lamp.shadow_normal_bias=.12
		lamps.append(lamp)
	_lighting()

func _lighting():
	var colors=[["ffe2c5","b0cde4","c5e4ff","98bccc"],["fff5ed","e6f1ff","fff0d5","ddeef4"],["ffb372","79a6d9","9acbff","6b8492"]][light_mode]
	var power=[[2.57,1.11,3.87,2.82],[2.46,1.89,2.44,3.67],[1.96,.624,4.32,1.96]][light_mode]
	for i in 4:
		lamps[i].light_color=Color(colors[i])
		lamps[i].light_energy=power[i]
	lens.environment.ambient_light_energy=[.31,.427,.176][light_mode]

func _quality():
	var vp=get_viewport()
	vp.use_taa=false
	vp.msaa_3d=Viewport.MSAA_4X if high else Viewport.MSAA_2X
	var pixels=vp.get_visible_rect().size
	vp.scaling_3d_scale=clampf(sqrt(3800000./maxf(pixels.x*pixels.y,1.)),1.,1.42) if high else 1.
	lens.environment.ssao_enabled=high and RenderingServer.get_current_rendering_method()=="forward_plus"

func _frame(id):
	framing=id
	yaw=[.43,-1.04,.33,.29][id]
	elevation=[.03,.125,.076,.047][id]
	distance=[1.093,.678,2.47,4.96][id]
	pan=Vector2.ZERO
	_camera(0.,true)

func _camera(dt,instant=false):
	var target:Vector3
	match framing:
		0:target=take.pose[6]*Vector3(0,1.682,.029)
		1:target=take.pose[34]*Vector3(-.77,1.442,-.057)
		2:target=take.pose[4]*Vector3(0,1.394,.015)
		_:target=Vector3(0,.868,0)
	if framing==0:
		target=target.lerp(take.pose[6]*Vector3(0,1.69,.067),1.-smoothstep(.29,.93,distance))
	if orbit:yaw+=dt*.336
	focus=target if instant else focus.lerp(target,1.-exp(-dt*(36. if framing==1 else 22.)))
	var pitch=elevation
	if framing==0:pitch-=clampf(take.pose[6].basis.get_euler().x*.51,-.16,.29)
	var axes=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch)
	lens.transform=Transform3D(axes,focus+axes*Vector3(pan.x,pan.y,distance))

func _process(dt):
	if playing:
		var delta=dt*(.32 if slow else 1.)
		take.sample(delta)
		_animate(delta)
	hinge=move_toward(hinge,0. if gear==2 else -2.56,dt*6.7)
	hat.pivot.rotation.x=hinge
	_camera(dt)
	if ui.visible:ui.tick()

func command(key):
	match key:
		KEY_1,KEY_2,KEY_3,KEY_4:_frame(key-KEY_1)
		KEY_L:
			light_mode=(light_mode+1)%3
			_lighting()
		KEY_H:ui.visible=not ui.visible
		KEY_G:
			high=not high
			_quality()
		KEY_N:_equipment(gear+1)
		KEY_SPACE:playing=not playing
		KEY_R:orbit=not orbit
		KEY_S:slow=not slow
		KEY_A:
			take.play((take.clip+1)%4)
			playing=true
		KEY_F:_frame(framing)
		KEY_LEFT,KEY_RIGHT:
			var end=take.lengths[take.clip]-1
			scrub(clampf((round(take.time*60.)+(1 if key==KEY_RIGHT else -1))/end,0.,1.))
	ui.refresh()

func scrub(progress):
	playing=false
	take.fade=0.
	take.time=progress*(take.lengths[take.clip]-1)/60.
	seconds=take.time
	take.sample(0.)
	_animate(0.)
	_camera(0.,true)
	ui.refresh()

func _zoom(factor):
	distance=clampf(distance*factor,[.218,.25,.499,1.26][framing],5.75)
	_camera(0.,true)

func _input(e):
	if e is InputEventMouseButton and not e.pressed:dragging=0
	if e is InputEventMouseMotion and dragging:
		if dragging==1:
			yaw-=.007*e.relative.x
			elevation=clampf(elevation+.006*e.relative.y,-1.14,1.27)
		else:
			pan+=Vector2(-e.relative.x,e.relative.y)*distance*.48/get_viewport().get_visible_rect().size.y
		_camera(0.,true)
		get_viewport().set_input_as_handled()

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		command(e.keycode)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index in [1,2]:
			dragging=e.button_index
			orbit=false
			ui.refresh()
		elif e.button_index==MOUSE_BUTTON_WHEEL_UP:_zoom(.909)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_zoom(1.1)
	elif e is InputEventMagnifyGesture:_zoom(1./maxf(e.factor,.074))
	elif e is InputEventPanGesture:_zoom(exp(e.delta.y*.059))
