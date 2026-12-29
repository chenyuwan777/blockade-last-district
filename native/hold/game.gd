extends Node3D
const S=preload("res://hold/defense.gd")
const Actor=preload("res://hold/defender.gd")
const Infected=preload("res://hold/infected.gd")
const Model=preload("res://hold/apartment.gd")
const Interface=preload("res://hold/interface.gd")
const Step=1./60.
var sim=S.new()
var building
var camera:Camera3D
var hud
var review_mode=false
var studio
var sound=false
var audio
var guards=[]
var infected={}
var contact_times={}
var fallen=[]
var tracers=[]
var line_material=StandardMaterial3D.new()
var lower=false
var closeup=false
# Per-room eyelines keep the lens inside the apartment, clear of partition walls.
const ROOMS=[
	["客厅",Vector3(-3.72,.98,1.61),-.26,.396,4.08,52.],
	["卧室",Vector3(-4.07,.94,-4.02),.206,.465,4.22,53.],
	["厨房",Vector3(3.91,1.28,-5.27),-.24,.236,2.41,58.],
	["卫浴",Vector3(4.83,1.09,-1.82),-.48,.368,1.99,63.],
	["餐厅",Vector3(4.12,.98,1.95),-.39,.393,3.81,51.],
	["店门",Vector3(0,1.52,6.96),-.41,.209,8.56,51.]]
var room=-1
var portrait=false
var center=Vector3.ZERO
var angle=0.
var pitch=.82
var distance=24.
var clarity=1
var original_aa=[]
var deployment_frame=false
var drag_origin=Vector2.ZERO
var orbiting=false
var panning=false
var moved=false
var confirming=false
var restore_run=false
var accumulator=0.
var ui_clock=0.

func _ready():
	review_mode=review_mode or DisplayServer.get_name()=="headless"
	if review_mode:AudioServer.set_bus_mute(0,true)
	get_window().min_size=Vector2i(1000,680)
	get_window().title="封锁线 · 滨河公寓  |  3D 单楼防守"
	camera=Camera3D.new()
	add_child(camera)
	camera.current=true
	camera.fov=39.
	camera.near=.06
	camera.far=115.
	building=Model.new()
	add_child(building)
	building.build()
	var vp=get_viewport()
	original_aa=[vp.msaa_3d,vp.use_taa,vp.scaling_3d_scale]
	vp.size_changed.connect(_resolution)
	set_clarity(1)
	audio=preload("res://scripts/combat_audio.gd").new()
	add_child(audio)
	audio.configure(false,.32,true)
	line_material.albedo_color=Color("ffda93")
	line_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.emission_enabled=true
	line_material.emission=Color("ffbb66")
	_create_guards()
	sim.opponents_advanced.connect(_step_infected)
	sim.door_loaded.connect(_press_gate)
	sim.shot_landed.connect(_on_contact)
	building_view()
	_sync(.1)
	hud=make_interface()
	add_child(hud)
	hud.setup(self)
	open_scene()
	print("HOLD3D READY | parts=",building.scenery.pieces," | guards=",guards.size()," | review=",review_mode)

func make_interface():return Interface.new()
func make_guard(_index):return Actor.new()
func make_sim():return S.new()
func open_scene():study()
func lock_camera():return sim.finished()

func study():
	if studio!=null:
		studio.set_process(false)
		studio.hide()
		studio.queue_free()
		studio=null
		camera.current=true
		building.show()
		hud.show()
		_visibility()
		_refresh()
		return
	if confirming or lock_camera():return
	if sim.mode=="running":toggle()
	orbiting=false
	panning=false
	building.hide()
	hud.hide()
	for actor in guards+infected.values():actor.hide()
	for record in fallen+tracers:record.node.hide()
	studio=preload("res://hold/studio.gd").new()
	add_child(studio)
	studio.setup(self)

func _create_guards():
	for i in 4:
		var v=make_guard(i)
		add_child(v)
		v.setup(false,Color(["56695e","556572","807663","64735a"][i]),["rifle","gunner","engineer","medic"][i],i)
		v.rotation.y=sim.team[i].heading
		guards.append(v)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and sim!=null and sim.mode=="running" and hud!=null:
		orbiting=false
		panning=false
		toggle()

func _resolution():
	var vp=get_viewport()
	var pixels=maxf(1.,vp.get_visible_rect().size.x*vp.get_visible_rect().size.y)
	vp.scaling_3d_scale=clampf(sqrt(4150000./pixels),1.,1.5) if clarity==2 else 1.

func set_clarity(level:int):
	var vp=get_viewport()
	clarity=level
	vp.use_taa=false
	vp.msaa_3d=Viewport.MSAA_4X if clarity>0 else Viewport.MSAA_2X
	_resolution()
	building.quality(level)
	if hud!=null:hud.refresh()

func cycle_clarity():
	set_clarity((clarity+1)%3)

func _exit_tree():
	if original_aa.is_empty():return
	var vp=get_viewport()
	vp.msaa_3d=original_aa[0]
	vp.use_taa=original_aa[1]
	vp.scaling_3d_scale=original_aa[2]

func _frame(at:Vector3,yaw:float,tilt:float,radius:float,fov=39.):
	center=at
	angle=yaw
	pitch=tilt
	distance=radius
	camera.fov=fov
	_update_camera()

func _clear_view():
	room=-1
	portrait=false
	closeup=false
	deployment_frame=false

func change_floor():
	_clear_view()
	lower=not lower
	if lower:_frame(Vector3(0,.46,1.18),-.28,.988,23.8)
	else:building_view()

func close_view():
	if closeup and room<0 and not portrait:
		home()
		return
	_clear_view()
	closeup=true
	if lower:_frame(Vector3(0,1.,5.),.38,.405,4.6)
	else:_frame(S.STATIONS[sim.focus]+Vector3.UP*1.16,[1.21,-2.63,3.37][sim.focus],.36,2.48 if sim.focus==2 else 3.14,44.)

func face_view():
	if portrait:
		home()
		return
	_clear_view()
	lower=false
	closeup=true
	portrait=true
	_frame(S.STATIONS[sim.focus]+Vector3.UP*1.52,[-2.16,.68,-.31][sim.focus],.146,1.34,36.)

func next_room():
	var next=(room+1)%ROOMS.size()
	_clear_view()
	room=next
	lower=false
	closeup=true
	var shot=ROOMS[room]
	_frame(shot[1]+Vector3.UP*(S.H if room<ROOMS.size()-1 else 0.),shot[2],shot[3],shot[4],shot[5])

func building_view():
	_clear_view()
	lower=false
	deployment_frame=sim.mode=="ready"
	_frame(Vector3(0,2.77,1.38),-.39,.77,23.6)

func home():
	_clear_view()
	lower=false
	_frame(Vector3(-.75,1.82,2.4),-.42,.75,28.5)

func _minimum_distance():
	return .79 if portrait else 1.37 if closeup else 2.2

func _minimum_pitch():
	return .042 if closeup else .23

func _update_camera(refresh_hud=true):
	center.x=clampf(center.x,-12,12)
	center.z=clampf(center.z,-10,12)
	distance=clampf(distance,_minimum_distance(),48.)
	pitch=clampf(pitch,_minimum_pitch(),1.45)
	var from=Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))
	camera.position=center+from*distance
	camera.look_at(center,Vector3.UP)
	building.inspect(lower,angle,closeup,closeup and camera.position.y<S.H+2.95 and distance<10.)
	if hud!=null:
		_visibility()
		if refresh_hud:hud.refresh()

func pan(delta):
	deployment_frame=false
	var scale=distance*2.*tan(deg_to_rad(camera.fov*.5))/get_viewport().get_visible_rect().size.y
	var right=Vector3(cos(angle),0,-sin(angle))
	center-=(right*delta.x+Vector3(sin(angle),0,cos(angle))*delta.y/maxf(.38,sin(pitch)))*scale
	_update_camera()

func zoom(factor,point):
	deployment_frame=false
	var plane=Plane(Vector3.UP,center.y)
	var from=plane.intersects_ray(camera.position,camera.project_ray_normal(point))
	distance=clampf(distance*factor,_minimum_distance(),48.)
	_update_camera()
	var to=plane.intersects_ray(camera.position,camera.project_ray_normal(point))
	if from!=null and to!=null and from.distance_to(to)<10:
		center+=from-to
		_update_camera()

func toggle():
	if confirming:return
	if deployment_frame and sim.mode=="ready":home()
	sim.toggle()
	_refresh()

func toggle_audio():
	sound=not sound and not review_mode
	_refresh()

func order(post):
	if confirming:return
	sim.dispatch(post)
	if closeup and not lower:
		var face=portrait
		_clear_view()
		if face:face_view()
		else:close_view()
	_refresh()

func reinforce():
	if confirming:return
	sim.reinforce()
	_refresh()

func confirm_reset():
	if confirming:return
	confirming=true
	restore_run=sim.mode=="running"
	if restore_run:sim.toggle()
	_refresh()

func abort_reset():
	if not confirming:return
	confirming=false
	if restore_run:sim.toggle()
	_refresh()

func reset():
	confirming=false
	restore_run=false
	ui_clock=0.
	orbiting=false
	panning=false
	moved=false
	for item in infected.values():item.queue_free()
	for item in fallen:item.node.queue_free()
	for item in tracers:item.node.queue_free()
	fallen.clear()
	tracers.clear()
	infected.clear()
	contact_times.clear()
	for v in guards:v.queue_free()
	guards.clear()
	sim=make_sim()
	_create_guards()
	sim.opponents_advanced.connect(_step_infected)
	sim.door_loaded.connect(_press_gate)
	sim.shot_landed.connect(_on_contact)
	accumulator=0.
	audio.stop_all()
	building_view()
	_sync(.1)
	_refresh()

func district():
	if review_mode:return
	get_tree().change_scene_to_file("res://main.tscn")

func _refresh():
	var paused=sim.mode!="running"
	audio.configure(sound,.32,paused)
	for a in guards+infected.values():a._paused=paused
	for item in fallen:item.node._paused=paused
	hud.refresh()

func _input(e):
	if studio!=null:
		if e is InputEventMouseButton and not e.pressed:studio.dragging=false
		return
	if e is InputEventMouseButton and not e.pressed:
		if e.button_index==MOUSE_BUTTON_MIDDLE:panning=false
		if e.button_index==MOUSE_BUTTON_LEFT and orbiting:orbiting=false
		if e.button_index==MOUSE_BUTTON_RIGHT and orbiting:
			orbiting=false
			if not moved and not confirming and not sim.finished() and get_viewport().gui_get_hovered_control()==null:pick(e.position)

func _unhandled_input(e):
	if studio!=null:
		studio.interact(e)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if confirming:abort_reset()
			elif not hud.ui.visible:hud.ui.show()
			elif closeup:home()
			else:confirm_reset()
			return
		if confirming or lock_camera():return
		match e.keycode:
			KEY_1,KEY_2,KEY_3:order(e.keycode-KEY_1)
			KEY_R:reinforce()
			KEY_SPACE:toggle()
			KEY_HOME:home()
			KEY_TAB:close_view()
			KEY_F:change_floor()
			KEY_Q:deployment_frame=false;angle-=PI/4;_update_camera()
			KEY_E:deployment_frame=false;angle+=PI/4;_update_camera()
			KEY_C:next_room()
			KEY_V:face_view()
			KEY_G:cycle_clarity()
			KEY_B:building_view()
			KEY_H:hud.ui.visible=not hud.ui.visible
			KEY_P:study()
			KEY_F10:toggle_audio()
		return
	if confirming or lock_camera():return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom(.89,e.position)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom(1/.89,e.position)
		elif e.button_index==MOUSE_BUTTON_MIDDLE:panning=true
		elif e.button_index==MOUSE_BUTTON_RIGHT or e.button_index==MOUSE_BUTTON_LEFT and e.alt_pressed:
			orbiting=true
			moved=false
			drag_origin=e.position
		elif e.button_index==MOUSE_BUTTON_LEFT:pick(e.position)
	elif e is InputEventMouseMotion:
		if orbiting:
			if drag_origin.distance_to(e.position)>4:moved=true
			if moved:
				deployment_frame=false
				angle-=e.relative.x*.006
				pitch+=e.relative.y*.005
				_update_camera()
		elif panning:pan(e.relative)
	elif e is InputEventMagnifyGesture:zoom(1./maxf(.1,e.factor),e.position)
	elif e is InputEventPanGesture:
		if e.shift_pressed:
			deployment_frame=false
			angle-=e.delta.x*.04
			pitch+=e.delta.y*.025
			_update_camera()
		else:pan(e.delta*14.)

func pick(at):
	if lower:
		var p=Plane(Vector3.UP,1.).intersects_ray(camera.position,camera.project_ray_normal(at))
		if p!=null and absf(p.x)<1.6 and absf(p.z-S.GATE)<1.5:reinforce()
		return
	var best=48.
	var post=-1
	for i in 3:
		var pos=S.STATIONS[i]+Vector3.UP
		if camera.is_position_behind(pos):continue
		var d=camera.unproject_position(pos).distance_to(at)
		if d<best:
			post=i
			best=d
	if post>=0:order(post)

func _process(delta):
	if hud==null or studio!=null:return
	if not confirming and not sim.finished():
		var axis=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
		if axis!=Vector2.ZERO:pan(-axis.normalized()*delta*480.)
	if sim.mode!="running":return
	accumulator+=minf(delta,.2)
	var steps=0
	while accumulator>=Step and not sim.finished():
		accumulator-=Step
		steps+=1
		_combat_step()
	if steps==0:return
	_sync(steps*Step)
	ui_clock+=steps*Step
	if sim.finished():
		accumulator=0.
		_refresh()
	elif ui_clock>=.08:
		hud.refresh()
		ui_clock=0

func _combat_step():
	sim.tick(Step)

func _visibility():
	for i in guards.size():
		var height=sim.team[i].point.y
		guards[i].visible=not lower or height<S.H-.05
		if i==3:guards[i].marker.visible=not closeup and sim.team[i].hp>0
	for m in sim.hostiles:
		if infected.has(m.id):infected[m.id].visible=not lower or m.point.y<S.H-.05
	for item in fallen:item.node.visible=not lower or item.node.position.y<S.H-.05
	for item in tracers:item.node.visible=not lower

func _opponent(m):
	if not infected.has(m.id):
		var node=Infected.new()
		add_child(node)
		node.appearance=m.get("appearance",-1)
		node.setup(true,Color("827667"),m.kind,m.id)
		node.rail.installed=building.installed_rails
		infected[m.id]=node
	return infected[m.id]

func _press_gate():
	# All contact decisions have been made. Re-seat hands on the common
	# deformed surface without advancing any rig, particle or gesture clocks.
	for m in sim.hostiles:
		if m.has("ram") and m.ram.spent and infected.has(m.id):
			var actor=infected[m.id]
			actor.press.solve(actor,m.ram,true)

func _step_infected(dt):
	for i in range(fallen.size()-1,-1,-1):
		var item=fallen[i]
		item.node.step_fall(dt)
		item.time-=dt
		if item.time<=0.:
			item.node.queue_free()
			fallen.remove_at(i)
	# Resolve both sides of a close encounter on this same fixed step.
	# A render frame can contain several steps, or none while paused.
	var involved={}
	for m in sim.hostiles:
		if m.swing!=null and m.swing.valid_target(sim.team):involved[m.swing.target]=true
		# Integrate the approach at the same cadence as the reach. Otherwise
		# animation phase at the instant of commitment depends on render FPS.
		if m.stage in ["stairs","landing","shop"]:
			for actor in sim.team:
				if actor.point.distance_squared_to(m.point)<9.:involved[sim.team.find(actor)]=true
	for i in sim.team.size():
		var data=sim.team[i]
		if not involved.has(i) and not data.get("sheltered",false) and not data.get("relieving",false) and not data.has("reaction") and not data.get("receiving",false) and data.get("job","")!="aid":continue
		if data.hp<=0.:continue
		guards[i].pose(data,dt)
		contact_times[i]=sim.time
	for m in sim.hostiles:
		if m.stage=="breach":
			# A successful crossing is an exit, not an invented fatal hit.
			if infected.has(m.id):
				infected[m.id].queue_free()
				infected.erase(m.id)
		elif m.hp>0.:
			var node=_opponent(m)
			if m.swing!=null and m.swing.valid_target(sim.team):
				node.reach.locate(guards[m.swing.target],m.swing,contact_garment(m.swing.target))
			node.step_live(m,dt)

func contact_garment(_index):return null

func _seat_shot(_shot,_man):pass

func _on_contact(shot,man,victim):
	var shooter=sim.team.find(man)
	if not shot.get("recoil_played",false) and contact_times.get(shooter,-1.)==sim.time:
		guards[shooter].shoot()
		shot.recoil_played=true
	var node=_opponent(victim)
	if not node._placed:node.step_live(victim,0.)
	node.contact_surface.resolve(shot,sim,man,victim)
	_seat_shot(shot,man)
	node.take_contact(shot)
	if shot.fatal:
		infected.erase(victim.id)
		fallen.append({"time":1.6,"node":node})

func _pose_guards(dt,paused,remember=false):
	for i in 4:
		var man=sim.team[i]
		var actor=guards[i]
		var elapsed=dt
		if contact_times.has(i):
			elapsed=minf(dt,sim.time-contact_times[i])
			if elapsed<=0.:continue
			contact_times.erase(i)
		actor.pose(man,elapsed,i==3 and not closeup,paused)
		if remember:contact_times[i]=sim.time

func _sync(dt):
	var paused=sim.mode!="running"
	building.update_door(sim)
	_pose_guards(dt,paused)
	for i in range(tracers.size()-1,-1,-1):
		var item=tracers[i]
		if not paused:item.time-=dt
		if item.time<=0.:
			item.node.queue_free()
			tracers.remove_at(i)
	# Some review scenes place opponents before the first simulation step.
	for m in sim.hostiles:
		if m.hp>0. and not infected.has(m.id):_opponent(m).step_live(m,0.)
	if not sim.events.is_empty():
		audio.play_events(sim.events,camera,center,closeup)
		for shot in sim.events:
			var index=S.NAMES.find(shot.shooter_id)
			var v=guards[index]
			if not shot.get("recoil_played",false):v.shoot()
			# Keep the tactical shoulder ray on the hit receipt. Render the
			# short terminal streak along the actual bore saved on that tick.
			var end=shot.to
			var trace=shot
			var depth=clampf((v.flash.global_position-shot.origin).dot(shot.direction),0.,shot.origin.distance_to(end)*.8)
			var start=shot.origin+shot.direction*depth
			if shot.has("muzzle"):
				trace=shot.duplicate()
				trace.origin=shot.muzzle
				trace.direction=trace.origin.direction_to(end)
				start=end.move_toward(trace.origin,.47)
			var beam=MeshInstance3D.new()
			var cylinder=CylinderMesh.new()
			cylinder.top_radius=.0018
			cylinder.bottom_radius=.0032
			cylinder.height=start.distance_to(end)
			cylinder.radial_segments=6
			beam.mesh=cylinder
			beam.visible=not shot.has("muzzle") or shot.serial%5==1
			beam.material_override=line_material
			beam.transform=Transform3D(Basis(Quaternion(Vector3.UP,start.direction_to(end))),(start+end)*.5)
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
			tracers.append({"node":beam,"time":.056,"shot":trace})
		sim.events.clear()
	_visibility()
