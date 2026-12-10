extends Node3D

const OperationStore=preload("res://scripts/operation_store.gd")
const OperationMenu=preload("res://scripts/operation_menu.gd")
const CombatAudio=preload("res://scripts/combat_audio.gd")
const Commands=preload("res://scripts/command_rules.gd")

const Simulation = preload("res://scripts/simulation.gd")
const Visuals = preload("res://scripts/city_visuals.gd")
const Actor = preload("res://scripts/field_visual.gd")
const HUD = preload("res://scripts/hud.gd")
const MapOverlay = preload("res://scripts/tactical_overlay.gd")
const RoomInteractions = preload("res://scripts/room_interactions.gd")

var sim
var city
var hud
var camera: Camera3D
var overlay
var soldiers = {}
var infected = {}
var civilians = {}
var selected_ids: Array[String] = []
var selected_building = ""
var inspect_interior = false
var inspection_floor = 0
var command_mode = ""
var speed = 1.0
var sound_enabled = true
var sound_level = 0.5
var combat_audio
var audio_settings_path="user://audio-settings.cfg"
var camera_center = Vector3(48, 0, 44)
var camera_target = Vector3(48, 0, 44)
var camera_size = 66.0
var camera_goal_size = 66.0
var camera_angle = 0.55
var camera_goal_angle = 0.55
var camera_mode = "tactical"
var close_distance = 8.0
var close_goal_distance = 8.0
var close_pitch = 0.22
var close_goal_pitch = 0.22
var follow_member_id = ""
var camera_transition = 0.0
var camera_view_blend = 0.0
var camera_blend_from = 0.0
var camera_blend_goal = 0.0
var camera_blend_elapsed = 1.0
var tactical_pitch = 0.762
var tactical_goal_pitch = 0.762
var orbit_drag = false
var drag_start = Vector2.ZERO
var dragging = false
var pan_drag = false
var drag_position = Vector2.ZERO
var hud_clock = 0.0
var save_clock = 0.0
var effect_meshes: Array = []
var _last_phase = ""
var review_mode = false
var save_root_override=""
var save_store
var operation_menu
var operation_id=""
var operation_kind="action"
var active_operation=false
var in_menu=false
var first_command_saved=false
var pending_command_checkpoint=false
var _mission_marker=""
var focused_member_id=""


func _ready():
	if review_mode:AudioServer.set_bus_mute(0,true)
	sim = Simulation.new()
	city = Visuals.new()
	add_child(city)
	city.setup(sim.buildings)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.near = 0.1
	camera.far = 420
	camera.current = true
	add_child(camera)
	_update_camera(1.0)
	overlay = MapOverlay.new()
	overlay.controller = self
	add_child(overlay)
	var room_overlay=RoomInteractions.new()
	room_overlay.controller=self
	add_child(room_overlay)
	hud = HUD.new()
	add_child(hud)
	hud.setup(sim, self)
	save_store=OperationStore.new()
	if save_root_override!="":
		save_store.root_path=save_root_override
		save_store.legacy_paths=[]
	operation_menu=OperationMenu.new();add_child(operation_menu);operation_menu.setup(self)
	sim.command_issued.connect(_on_command_issued)
	_make_audio()
	_update_actors(0.01)
	hud.refresh()
	hud.show_notice("选中小队，右键街道移动／右键建筑驻防。空格暂停，滚轮缩放，WASD 移动镜头。", 9)
	get_window().title = "封锁线 · 最后街区 | BLOCKADE"
	get_window().min_size = Vector2i(1000, 680)
	get_tree().auto_accept_quit = false
	if not review_mode:open_operation_menu()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if sim != null and not review_mode:
			save_game(false)
		get_tree().quit()

func _process(delta):
	if is_instance_valid(combat_audio) and sim!=null:
		combat_audio.configure(sound_enabled,sound_level,in_menu or sim.paused or sim.phase in ["victory","defeat"])
	if sim == null or in_menu:
		return
	var dt = minf(delta, 0.08)
	if not sim.paused and sim.phase not in ["victory", "defeat"]:
		var left = dt * speed
		while left > 0.0:
			var step = minf(left, 0.04)
			sim.tick(step)
			left -= step
	_update_camera(dt)
	_update_actors(dt)
	_update_effects(dt)
	hud_clock += dt
	save_clock += dt
	if hud_clock > 0.12:
		hud_clock = 0.0
		hud.refresh()
		overlay.queue_redraw()
	if pending_command_checkpoint:
		if _storage_enabled():save_game(false,"首次下令",true)
		else:pending_command_checkpoint=false
	var marker=str([sim.mission.rescued,sim.resources.power,sim.mission.evac_ready])
	if _mission_marker!="" and marker!=_mission_marker:save_game(false,"目标进展",true)
	_mission_marker=marker
	if save_clock > 20.0 and _storage_enabled():
		save_clock = 0.0
		save_game(false,"自动保存")
	if _last_phase != sim.phase:
		_last_phase = sim.phase
		if sim.phase in ["victory", "defeat"] and not review_mode:
			save_game(false,"行动结束",true)

func _update_camera(dt):
	if not is_instance_valid(camera):
		return
	if camera_mode=="close" and follow_member_id!="":
		var followed = _followed_member()
		if followed.is_empty():
			follow_member_id=""
			follow_selected_soldier()
			followed=_followed_member()
		if not followed.is_empty():
			camera_target = Vector3(followed.pos.x,followed.get("elevation",0)+1.35,followed.pos.y)
			if followed.building_id!="":
				selected_building=followed.building_id
				inspection_floor=int(followed.get("floor",0))
				inspect_interior=true
	if hud == null or not hud.modal_open:
		var axis = Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): axis.y -= 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): axis.y += 1
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): axis.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): axis.x += 1
		if axis != Vector2.ZERO:
			follow_member_id=""
			var right = Vector3(cos(camera_angle), 0, -sin(camera_angle))
			var down = Vector3(sin(camera_angle), 0, cos(camera_angle))
			camera_target += (right * axis.x + down * axis.y).normalized() * dt * (close_distance if camera_mode=="close" else camera_size*0.65)
			camera_target.x = clampf(camera_target.x, 8, 88)
			camera_target.z = clampf(camera_target.z, 5, 83)
	# One perspective lens throughout: changing projection type caused a one-frame
	# scale jump even while the position was still interpolating.
	var gain = 1.0 if dt >= 0.5 else 1.0-exp(-7.0*dt)
	camera_center = camera_center.lerp(camera_target,gain)
	camera_size = lerpf(camera_size,camera_goal_size,gain)
	camera_angle = lerp_angle(camera_angle,camera_goal_angle,gain)
	close_distance = lerpf(close_distance,close_goal_distance,gain)
	close_pitch = lerpf(close_pitch,close_goal_pitch,gain)
	tactical_pitch=lerpf(tactical_pitch,tactical_goal_pitch,gain)
	var view_goal=1.0 if camera_mode=="close" else 0.0
	if view_goal!=camera_blend_goal:
		camera_blend_from=camera_view_blend
		camera_blend_goal=view_goal
		camera_blend_elapsed=0.0
	camera_blend_elapsed=minf(0.85,camera_blend_elapsed+dt)
	camera_view_blend=lerpf(camera_blend_from,camera_blend_goal,smoothstep(0.0,0.85,camera_blend_elapsed))
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.size = camera_size
	camera.fov = lerpf(32.0,56.0,camera_view_blend)
	var tactical_distance = camera_size/(2.0*tan(deg_to_rad(32.0)*0.5))
	# Log distance keeps apparent zoom speed even from a city block to a person.
	var distance = exp(lerpf(log(tactical_distance),log(close_distance),camera_view_blend))
	var pitch = lerpf(tactical_pitch,close_pitch,camera_view_blend)
	var offset = Vector3(sin(camera_angle)*cos(pitch),sin(pitch),cos(camera_angle)*cos(pitch))*distance
	var destination = camera_center+offset
	if camera_view_blend>0.65:
		var clear = _camera_clear_position(camera_center,destination)
		destination = destination.lerp(clear,smoothstep(0.65,1.0,camera_view_blend))
	camera.position=destination
	camera.look_at(camera_center,Vector3.UP)
	camera_transition=maxf(0.0,camera_transition-dt)
	if is_instance_valid(city):city.update_view_lighting(camera_mode=="close")

func _followed_member() -> Dictionary:
	for squad in sim.squads:
		for member in squad.members:
			if member.id==follow_member_id and member.hp>0: return member
	return {}

func _camera_clear_position(target: Vector3,eye: Vector3) -> Vector3:
	var direction=(eye-target).normalized()
	var length=target.distance_to(eye)
	for b in sim.buildings:
		if inspect_interior and b.id==selected_building: continue
		var bounds=AABB(Vector3(b.pos.x-b.size.x/2,0,b.pos.y-b.size.y/2),Vector3(b.size.x,b.floors*3.4+0.8,b.size.y)).grow(0.18)
		if bounds.has_point(target): continue
		var hit=bounds.intersects_ray(target,direction)
		if hit!=null: length=minf(length,maxf(0.6,target.distance_to(hit)-0.25))
	return target+direction*length

func toggle_camera_mode():
	if camera_mode=="tactical":
		camera_mode="close"
		camera_transition=0.7
		follow_selected_soldier()
		hud.show_notice("近景：双指平移／捏合缩放；Shift＋双指或 Option＋拖动旋转。C 跟随，Tab 返回。",6)
	else:
		camera_mode="tactical"
		camera_transition=0.7
		follow_member_id=""
		camera_target.y=inspection_floor*3.4 if inspect_interior else 0
		hud.show_notice("战术视角：右键下令；Tab 可再次贴近观察。",3)
	hud.refresh()

func follow_selected_soldier():
	if selected_ids.is_empty(): selected_ids.assign(["alpha"])
	var chosen = {}
	for squad in sim.squads:
		if squad.id not in selected_ids: continue
		for member in squad.members:
			if member.hp<=0:continue
			if chosen.is_empty():chosen=member
			# A personnel-row focus survives Tab out and Tab back in.
			if member.id==focused_member_id:
				chosen=member
				break
		if not chosen.is_empty() and chosen.id==focused_member_id:break
	if not chosen.is_empty():
		follow_member_id=chosen.id
		focused_member_id=chosen.id
		camera_target=Vector3(chosen.pos.x,chosen.get("elevation",0)+1.35,chosen.pos.y)
		# Keep the player's orbit heading instead of spinning around every Tab.

func _pan_camera(delta: Vector2):
	follow_member_id=""
	var right=Vector3(cos(camera_angle),0,-sin(camera_angle))
	var down=Vector3(sin(camera_angle),0,cos(camera_angle))
	var span=close_distance*1.2 if camera_mode=="close" else camera_size
	camera_target-=(right*delta.x+down*delta.y*1.3)*span/maxf(1,get_viewport().get_visible_rect().size.y)
	camera_target.x=clampf(camera_target.x,1,95)
	camera_target.z=clampf(camera_target.z,1,87)

func _zoom_camera(factor: float):
	if not is_finite(factor) or factor<=0:return
	if camera_mode=="close":close_goal_distance=clampf(close_goal_distance/factor,1.4,28)
	else:camera_goal_size=clampf(camera_goal_size/factor,20,110)

func _orbit_camera(delta: Vector2):
	camera_goal_angle-=delta.x*0.008
	if camera_mode=="close":close_goal_pitch=clampf(close_goal_pitch+delta.y*0.005,-0.05,1.1)
	else:tactical_goal_pitch=clampf(tactical_goal_pitch+delta.y*0.003,0.55,1.2)

func _update_actors(dt):
	for s in sim.squads:
		for m in s.members:
			if not soldiers.has(m.id):
				var v = Actor.new()
				add_child(v)
				var uniform = Color("56695e")
				if s.role == "medic": uniform = Color("657b70")
				if s.role == "engineer": uniform = Color("7d755d")
				if s.role == "support": uniform = Color("56606a")
				v.setup(false, uniform, "gunner" if s.role == "support" else s.role, soldiers.size())
				soldiers[m.id] = v
			var v = soldiers[m.id]
			v.pose(m, dt, s.id in selected_ids and camera_mode=="tactical", sim.paused)
			if float(m.get("attack_flash", 0)) > 0:
				v.shoot()
			# Window fire is visible externally; a selected building reveals the same actors.
			v.visible = _actor_visible(m)
	var alive_ids = {}
	for e in sim.enemies:
		alive_ids[e.id] = true
		if not infected.has(e.id):
			var v = Actor.new()
			add_child(v)
			var palette = [Color("657269"),Color("756b5e"),Color("6c7580"),Color("816c67")]
			v.setup(true, palette[infected.size() % 4], e.type, infected.size())
			infected[e.id] = v
		infected[e.id].pose(e, dt, false, sim.paused)
		infected[e.id].visible = _actor_visible(e)
	for id in infected.keys():
		if not alive_ids.has(id):
			var v = infected[id]
			infected.erase(id)
			var tween = create_tween()
			if v.has_method("die"):
				v.die()
			tween.tween_interval(3.0)
			tween.tween_property(v, "scale", Vector3.ONE * 0.01, 0.5)
			tween.tween_callback(v.queue_free)
	for c in sim.civilians:
		if not civilians.has(c.id):
			var actor=Actor.new()
			add_child(actor)
			actor.setup(false,[Color("748a96"),Color("997b69"),Color("6d7d68"),Color("a4a094")][civilians.size()%4],"civilian",civilians.size())
			civilians[c.id]=actor
		civilians[c.id].pose(c,dt,false,sim.paused)
		civilians[c.id].visible=not c.rescued
	city.update_activity(sim,0 if sim.paused else dt)
	city.inspect(selected_building, inspect_interior, inspection_floor)

func _actor_visible(data):
	var bid = data.get("building_id", "")
	if bid == "": return true
	if not inspect_interior or bid != selected_building: return true
	return float(data.get("elevation",0)) <= inspection_floor*3.4+0.5 and float(data.get("elevation",0)) >= inspection_floor*3.4-3.3

func _update_effects(dt):
	var sound_events=[]
	for item in effect_meshes:
		item.life -= dt
		if item.kind == "blast":
			item.node.scale += Vector3.ONE * dt * 12
		elif item.kind == "shot":
			item.node.position += item.velocity * dt
	for i in range(effect_meshes.size() - 1, -1, -1):
		if effect_meshes[i].life <= 0:
			effect_meshes[i].node.queue_free()
			effect_meshes.remove_at(i)
	for effect in sim.effects:
		if effect.get("visualized", false):
			continue
		effect.visualized = true
		# Wounds, death and treatment are expressed on the actors themselves.
		if effect.type not in ["shot","grenade","explosion"]:
			continue
		var to = effect.get("to", effect.get("pos", Vector2.ZERO))
		var from = effect.get("from", to)
		var mesh = MeshInstance3D.new()
		var material = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if effect.type == "shot":
			var a = Vector3(from.x, 1.48 + effect.get("from_elevation",0), from.y)
			var b = Vector3(to.x, 1.05 + effect.get("to_elevation",0), to.y)
			var distance = a.distance_to(b)
			var direction = (b-a).normalized()
			var streak_length = minf(1.25,distance)
			var beam = CylinderMesh.new()
			beam.top_radius = 0.004
			beam.bottom_radius = 0.009
			beam.height = streak_length
			beam.radial_segments = 4
			mesh.mesh = beam
			mesh.position = a + direction*streak_length*0.5
			mesh.quaternion = Quaternion(Vector3.UP, direction)
			material.albedo_color = Color("c9ba92")
			effect_meshes.append({"node":mesh,"life":0.04,"kind":"shot","velocity":direction*maxf(0,distance-streak_length)/0.04})
			sound_events.append(effect)
		else:
			var sphere = SphereMesh.new()
			sphere.radius = 0.35
			sphere.height = 0.7
			sphere.radial_segments = 12
			sphere.rings = 6
			mesh.mesh = sphere
			mesh.position = Vector3(to.x, 0.8+effect.get("to_elevation",0), to.y)
			material.albedo_color = Color("f7af63") if effect.type in ["grenade","explosion"] else Color("be7965")
			effect_meshes.append({"node":mesh,"life":0.18,"kind":"blast"})
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	if is_instance_valid(combat_audio):
		combat_audio.configure(sound_enabled,sound_level,in_menu or sim.paused or sim.phase in ["victory","defeat"])
		combat_audio.play_events(sound_events,camera,camera_center,camera_mode=="close",_audio_building())

func _input(event):
	# Release is observed even over a Control that consumes GUI mouse events.
	# Only an already-active orbit/pan is captured; normal UI clicks are untouched.
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and orbit_drag:
			orbit_drag=false;dragging=false
			get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_MIDDLE and pan_drag:
			pan_drag=false
			get_viewport().set_input_as_handled()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F10:
		toggle_sound();return
	if in_menu:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:close_operation_menu()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			hud.show_help()
			return
		if hud.modal_open:
			if event.keycode == KEY_ESCAPE: hud.hide_help()
			return
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			select_squad(sim.squads[event.keycode - KEY_1].id, event.shift_pressed)
		elif event.keycode == KEY_SPACE: toggle_pause()
		elif event.keycode == KEY_G: set_command("garrison")
		elif event.keycode == KEY_M: set_command("move")
		elif event.keycode == KEY_X: set_command("attack_move")
		elif event.keycode == KEY_R: execute_action("retreat")
		elif event.keycode == KEY_H: execute_action("heal")
		elif event.keycode == KEY_B: execute_action("resupply")
		elif event.keycode == KEY_F: toggle_interior()
		elif event.keycode == KEY_TAB: toggle_camera_mode()
		elif event.keycode == KEY_C:
			if camera_mode!="close": toggle_camera_mode()
			else: follow_selected_soldier()
		elif event.keycode == KEY_PAGEUP: set_inspection_floor(inspection_floor+1)
		elif event.keycode == KEY_PAGEDOWN: set_inspection_floor(inspection_floor-1)
		elif event.keycode == KEY_Q: camera_goal_angle -= PI / 4
		elif event.keycode == KEY_E: camera_goal_angle += PI / 4
		elif event.keycode == KEY_HOME: camera_home()
		elif event.keycode == KEY_F5: save_game()
		elif event.keycode == KEY_F9: load_game()
		elif event.keycode == KEY_ESCAPE:
			if command_mode!="":command_mode=""
			else:
				inspect_interior=false;selected_building=""
			hud.refresh()
		elif event.keycode == KEY_F12: _screenshot()
	if hud.modal_open:
		return
	if event is InputEventMagnifyGesture:
		dragging=false
		_zoom_camera(event.factor)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventPanGesture:
		dragging=false
		# Godot reports trackpad delta in wheel-like units, not mouse pixels.
		if event.shift_pressed or event.alt_pressed:_orbit_camera(event.delta*9.0)
		else:_pan_camera(event.delta*18.0)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			_zoom_camera(pow(1.13,(1.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0)*maxf(0.01,event.factor)))
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			pan_drag = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and event.alt_pressed:
				orbit_drag=true;dragging=false
			elif not event.pressed and orbit_drag:
				orbit_drag=false;dragging=false
			elif event.pressed:
				drag_start = event.position
				drag_position = event.position
				dragging = true
			else:
				if dragging:
					if drag_start.distance_to(event.position) > 12:
						_select_rectangle(Rect2(drag_start, event.position - drag_start).abs(), event.shift_pressed)
					else:
						_click(event.position, false, event.shift_pressed)
				dragging = false
				overlay.queue_redraw()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_click(event.position, true, event.shift_pressed)
	if event is InputEventMouseMotion:
		drag_position = event.position
		if orbit_drag:_orbit_camera(event.relative)
		elif pan_drag:
			if camera_mode=="close":_orbit_camera(event.relative)
			else:_pan_camera(event.relative)
		if dragging: overlay.queue_redraw()

func ground_point(screen: Vector2) -> Vector2:
	var origin = camera.project_ray_origin(screen)
	var direction = camera.project_ray_normal(screen)
	var point = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if point == null:
		return Vector2(48, 44)
	return Vector2(clampf(point.x, 1, 95), clampf(point.z, 1, 87))

func _pick_building(screen):
	var origin = camera.project_ray_origin(screen)
	var ray = camera.project_ray_normal(screen)
	var hit_id = ""
	var distance = INF
	for b in sim.buildings:
		var h = inspection_floor*3.4+1.5 if inspect_interior and b.id == selected_building else b.floors * 3.4 + 0.7
		var bounds = AABB(Vector3(b.pos.x - b.size.x / 2, 0, b.pos.y - b.size.y / 2), Vector3(b.size.x, h, b.size.y))
		var point = bounds.intersects_ray(origin, ray)
		if point != null and origin.distance_to(point) < distance:
			distance = origin.distance_to(point)
			hit_id = b.id
	return hit_id

func _pick_squad(screen):
	var best = ""
	var distance = 22.0
	for s in sim.squads:
		for m in s.members:
			if m.hp <= 0: continue
			if m.building_id != "" and not (inspect_interior and selected_building == m.building_id): continue
			if m.building_id != "" and m.get("floor",0)!=inspection_floor: continue
			var world_position=Vector3(m.pos.x,1.2+m.get("elevation",0),m.pos.y)
			if camera.is_position_behind(world_position): continue
			var pos = camera.unproject_position(world_position)
			if pos.distance_to(screen) < distance:
				distance = pos.distance_to(screen)
				best = s.id
	return best

func _click(screen, right, append):
	var bid = _pick_building(screen)
	var marker=room_marker_at(screen)
	if right and command_mode=="" and not marker.is_empty():
		if marker.kind=="object":
			var result=sim.issue_interaction(selected_ids,marker.object_id)
			command_feedback(result)
		elif marker.kind=="stairs":
			order_garrison_floor(marker.floor)
		elif marker.kind=="door":
			var result=sim.issue(selected_ids,"move",marker.point,"",append)
			command_feedback(result)
		else:
			order_interior_position(marker.point)
		return
	if right or command_mode != "":
		if selected_ids.is_empty():
			hud.show_notice("请先选择一支小队（快捷键 1–4）。")
			return
		var kind = command_mode if command_mode != "" else "garrison" if bid != "" else "move"
		if kind == "garrison" and bid == "":
			hud.show_notice("驻防命令需要点击一栋建筑。")
			return
		var point = ground_point(screen)
		if camera_mode=="close" and bid=="" and Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))==null:
			hud.show_notice("请点击可见路面下令。")
			return
		if bid != "" and kind in ["garrison", "repair"]:
			point = sim.building_by_id(bid).door
		var result
		if inspect_interior and bid == selected_building and (right and command_mode=="" or kind in ["move","attack_move"]):
			var inside_point = Plane(Vector3.UP,inspection_floor*3.4+0.48).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
			point = Vector2(inside_point.x,inside_point.z) if inside_point!=null else sim.building_by_id(bid).pos
			result = sim.issue_floor_position(selected_ids,bid,inspection_floor,point,append)
		elif kind=="garrison" and bid==selected_building and inspect_interior:
			result = sim.issue_floor(selected_ids,bid,inspection_floor,append)
		else:
			result = sim.issue(selected_ids, kind, point, bid, append)
		command_feedback(result)
		if result.get("ok", false):
			city.mark_target(point,inspection_floor*3.4+0.48 if inspect_interior and bid==selected_building else 0.17)
			command_mode = ""
	else:
		var sid = _pick_squad(screen)
		if sid != "":
			select_squad(sid, append)
		elif bid != "":
			select_building(bid)
		else:
			selected_building = ""
			inspect_interior = false
			if not append: selected_ids.clear()
	hud.refresh()

func _select_rectangle(rect: Rect2, add: bool):
	if not add: selected_ids.clear()
	for s in sim.squads:
		for m in s.members:
			if m.building_id!="" and (not inspect_interior or selected_building!=m.building_id or inspection_floor!=m.get("floor",0)): continue
			if m.hp > 0 and rect.has_point(camera.unproject_position(Vector3(m.pos.x, 1.2+m.get("elevation",0), m.pos.y))):
				if s.id not in selected_ids: selected_ids.append(s.id)
				break
	selected_building = ""
	inspect_interior = false
	hud.refresh()

func select_squad(id, add = false):
	if not add: selected_ids.clear()
	if id not in selected_ids: selected_ids.append(id)
	# Keep the inspected room open so selecting its occupants does not hide them.
	if not inspect_interior:
		selected_building = ""
	command_mode = ""
	if camera_mode=="close": follow_selected_soldier()
	hud.reveal_squad()
	hud.refresh()

func focus_squad(id):
	select_squad(id)
	for s in sim.squads:
		if s.id == id:
			camera_target = Vector3(s.pos.x, 0, s.pos.y)
			camera_goal_size = minf(camera_goal_size, 45)

func select_building(id):
	var b = sim.building_by_id(id)
	if b.is_empty():
		return
	selected_building = id
	inspection_floor = 0
	follow_member_id=""
	inspect_interior = true
	command_mode = ""
	camera_target = Vector3(b.pos.x, 0, b.pos.y)
	camera_goal_size = 36
	hud.refresh()

func set_inspection_floor(index):
	var b = sim.building_by_id(selected_building)
	if b.is_empty(): return
	inspection_floor = clampi(int(index),0,int(b.floors)-1)
	inspect_interior = true
	follow_member_id=""
	camera_target = Vector3(b.pos.x,inspection_floor*3.4+(1.35 if camera_mode=="close" else 0),b.pos.y)
	camera_goal_size = minf(camera_goal_size,32)
	hud.refresh()

func order_garrison_floor(index):
	if selected_building=="": return
	var result = sim.issue_floor(selected_ids,selected_building,int(index),false)
	command_feedback(result)
	hud.refresh()

func order_interior_position(point):
	if selected_building=="": return
	var result=sim.issue_floor_position(selected_ids,selected_building,inspection_floor,point,false)
	command_feedback(result)
	if result.get("ok",false): city.mark_target(point,inspection_floor*3.4+0.48)
	hud.refresh()

func room_markers() -> Array:
	var result=[]
	if not inspect_interior or selected_building=="": return result
	var b=sim.building_by_id(selected_building)
	if b.is_empty(): return result
	var height=inspection_floor*3.4+0.65
	for i in range(b.slots.size()):
		var p=b.slots[i]
		result.append({"id":"window_%d"%i,"kind":"window","point":p,"world":Vector3(p.x,height,p.y),"floor":inspection_floor,"label":"移至窗边","symbol":""})
	var layout=Simulation.City.floor_layout(b,inspection_floor)
	for item in layout.furniture:
		if item.action=="":continue
		result.append({"id":item.id,"object_id":item.id,"kind":"object","point":item.pos,"world":Vector3(item.pos.x,inspection_floor*3.4+0.55+minf(1.2,item.height),item.pos.y),"floor":inspection_floor,"label":("已搜查 · " if sim.searched.get(item.id,false) else "搜索 · ")+item.label,"symbol":""})
	if inspection_floor<int(b.floors)-1:
		var p=layout.stair_bottom
		result.append({"id":"up","kind":"stairs","point":p,"world":Vector3(p.x,height,p.y),"floor":inspection_floor+1,"label":"沿楼梯前往 %d 层"%(inspection_floor+2),"symbol":"↑%dF"%(inspection_floor+2)})
	if inspection_floor>0:
		var p=layout.stair_top
		result.append({"id":"down","kind":"stairs","point":p,"world":Vector3(p.x,height,p.y),"floor":inspection_floor-1,"label":"下楼至 %d 层"%inspection_floor,"symbol":"↓%dF"%inspection_floor})
	else:
		result.append({"id":"door","kind":"door","point":b.exit,"world":Vector3(b.door.x,0.5,b.door.y),"floor":0,"label":"从门口离开建筑","symbol":"出"})
	return result

func room_marker_at(screen) -> Dictionary:
	var best={}
	var closest=14.0
	for marker in room_markers():
		if camera.is_position_behind(marker.world): continue
		var d=camera.unproject_position(marker.world).distance_to(screen)
		if d<closest:
			closest=d
			best=marker
	return best

func set_command(kind):
	var result=sim.command_availability(selected_ids,kind)
	if not result.ok:
		hud.show_notice(result.message);return
	command_mode = kind
	hud.refresh()

func execute_action(kind):
	if kind=="garrison" and selected_building!="":
		order_garrison_floor(inspection_floor)
		return
	if kind == "repair" and selected_building == "":
		set_command(kind)
		return
	var point = Vector2.ZERO
	if selected_building != "": point = sim.building_by_id(selected_building).door
	var result = sim.issue(selected_ids, kind, point, selected_building, false)
	command_feedback(result)
	hud.refresh()

func toggle_pause():
	sim.paused = not sim.paused
	if is_instance_valid(combat_audio):combat_audio.configure(sound_enabled,sound_level,sim.paused or in_menu)
	hud.refresh()

func set_speed(value):
	speed = clampf(float(value), 0.5, 3.0)
	hud.refresh()

func toggle_interior():
	if selected_building == "":
		for s in sim.squads:
			if s.id in selected_ids and s.building_id != "":
				selected_building = s.building_id
				break
	if selected_building == "":
		hud.show_notice("先选择一栋建筑，可查看房间与驻防人员。")
		return
	inspect_interior = not inspect_interior
	if inspect_interior:
		var b = sim.building_by_id(selected_building)
		camera_target = Vector3(b.pos.x, inspection_floor*3.4, b.pos.y)
		camera_goal_size = 33
	hud.refresh()

func start_mission():
	sim.start()
	sim.paused = false
	save_game(false,"开始行动",true)
	hud.show_notice("行动开始。占领公寓救援居民，修复变电站，守到撤离窗口。", 5)
	hud.refresh()

func restart_mission():
	if is_instance_valid(combat_audio):combat_audio.stop_all()
	if not review_mode:
		new_operation("trial" if operation_kind=="trial" else "action");return
	for v in soldiers.values(): v.queue_free()
	for v in infected.values(): v.queue_free()
	for v in civilians.values(): v.queue_free()
	civilians.clear()
	soldiers.clear()
	infected.clear()
	sim.reset()
	_rebuild_city()
	selected_ids = ["alpha"]
	selected_building = ""
	inspect_interior = false
	command_mode = ""
	camera_home()
	hud.refresh()

func camera_home():
	orbit_drag=false;pan_drag=false;dragging=false
	tactical_goal_pitch=0.762
	camera_mode="tactical"
	follow_member_id=""
	inspect_interior = false
	selected_building = ""
	inspection_floor = 0
	camera_target = Vector3(48, 0, 44)
	camera_goal_size = 66
	camera_goal_angle = 0.55

func _storage_enabled()->bool:
	return active_operation and (not review_mode or save_root_override!="")

func _snapshot()->Dictionary:
	return {"sim":sim.to_save(),"camera":camera_target,"zoom":camera_goal_size,"angle":camera_goal_angle,"first_command_saved":first_command_saved or pending_command_checkpoint}

func save_game(notice=true,reason="手动保存",checkpoint=false)->bool:
	if not _storage_enabled():return false
	var first=pending_command_checkpoint and not first_command_saved
	var result=save_store.write(operation_kind,operation_id,_snapshot(),"首次下令" if first else reason,checkpoint or first)
	if result.ok and first:first_command_saved=true;pending_command_checkpoint=false
	if notice or not result.ok:
		hud.show_notice("行动已保存。F9 可选择行动或回退检查点。" if result.ok else result.message)
	return result.ok

func load_game():open_operation_menu()

func open_operation_menu():
	if review_mode and save_root_override=="":return
	if active_operation and not in_menu and not save_game(false,"返回行动菜单"):return
	in_menu=true;sim.paused=true;command_mode="";dragging=false;pan_drag=false
	if is_instance_valid(combat_audio):combat_audio.configure(sound_enabled,sound_level,true)
	hud.help_overlay.hide();hud.result_overlay.hide();hud.modal_open=true
	hud.ui_root.hide();operation_menu.open()

func close_operation_menu():
	if not active_operation:return
	in_menu=false;operation_menu.close();hud.ui_root.show();hud.modal_open=false
	sim.paused=true;hud.refresh()

func new_operation(kind:String)->bool:
	if review_mode and save_root_override=="":return false
	if kind not in ["action","trial"]:return false
	if active_operation and not save_game(false,"切换行动"):return false
	var candidate=Simulation.new()
	if kind=="trial":
		preload("res://scripts/escort_scenario.gd").setup(candidate)
	var result=save_store.create(kind,{"sim":candidate.to_save(),"camera":Vector3(48,0,44),"zoom":66.0,"angle":0.55,"first_command_saved":false})
	if not result.ok:
		operation_menu.show_error(result.message);return false
	if not _install_operation(result.data):return false
	selected_ids.assign(["alpha"])
	if kind=="trial":
		camera_target=Vector3(48,0,49);camera_goal_size=36
	hud.show_notice("护送样段：四队各 4 人。带诊所 3 名居民到中央路口，90 秒后接应。选中队伍查看动作与伤员；空格暂停下令。" if kind=="trial" else "行动已建立。先安排小队和楼层，再开始行动。",7)
	hud.refresh();return true

func resume_operation(kind:String,id:String,previous=false)->bool:
	# Select the rollback snapshot before saving the session being left.
	var result=save_store.load_operation(kind,id,previous)
	if not result.ok:operation_menu.show_error(result.message);return false
	if active_operation and not save_game(false,"切换行动"):return false
	if not _install_operation(result.data):return false
	hud.show_notice("已回退行动检查点；当前暂停。" if previous else result.get("warning","")+"行动已恢复；当前暂停。空格继续。",5)
	return true

func import_legacy(path:String)->bool:
	var existing=save_store.imported_operation(path)
	if existing!="":return resume_operation("action",existing)
	var data=save_store.read_legacy(path)
	if data.is_empty():operation_menu.show_error("旧存档无法读取，原文件已保留。");return false
	if active_operation and not save_game(false,"切换行动"):return false
	data["legacy_source"]=path
	var result=save_store.create("action",data)
	if not result.ok:operation_menu.show_error(result.message);return false
	if not _install_operation(result.data):return false
	var marked=save_store.record_legacy_import(path,result.data.operation_id)
	hud.show_notice("旧行动已导入；原存档保留，当前暂停。" if marked else "行动已导入，但导入标记写入失败；请从正式行动列表继续。",5)
	return true

func _install_operation(data:Dictionary)->bool:
	if not _restore_snapshot(data):
		operation_menu.show_error("行动数据无法恢复，当前现场保留。");return false
	operation_id=data.operation_id;operation_kind=data.kind;active_operation=true
	in_menu=false;operation_menu.close();hud.ui_root.show();hud.modal_open=hud.result_overlay.visible
	hud.notice_panel.hide();hud.refresh()
	return true

func _restore_snapshot(data:Dictionary)->bool:
	if not sim.from_save(data.sim):return false
	if is_instance_valid(combat_audio):combat_audio.stop_all()
	_rebuild_city()
	for v in soldiers.values(): v.queue_free()
	for v in infected.values(): v.queue_free()
	for v in civilians.values(): v.queue_free()
	civilians.clear()
	soldiers.clear()
	infected.clear()
	sim.paused = true
	var saved_camera = data.get("camera")
	camera_target = saved_camera if saved_camera is Vector3 and saved_camera.is_finite() else Vector3(48,0,44)
	camera_target = Vector3(clampf(camera_target.x,8,88), 0, clampf(camera_target.z,5,83))
	var saved_zoom = data.get("zoom")
	var saved_angle = data.get("angle")
	camera_goal_size = clampf(float(saved_zoom),20,110) if typeof(saved_zoom) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(saved_zoom)) else 66.0
	camera_goal_angle = fmod(float(saved_angle),TAU) if typeof(saved_angle) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(saved_angle)) else 0.55
	selected_ids.clear()
	selected_building = ""
	inspect_interior = false
	inspection_floor = 0
	camera_mode = "tactical"
	follow_member_id = ""
	command_mode = ""
	first_command_saved=bool(data.get("first_command_saved",false))
	pending_command_checkpoint=false;save_clock=0
	_mission_marker=str([sim.mission.rescued,sim.resources.power,sim.mission.evac_ready])
	focused_member_id=""
	hud.refresh()
	return true

func _on_command_issued(result:Dictionary):
	if result.get("execution_failure",false):hud.show_notice(result.message,5)
	if result.ok and not first_command_saved:pending_command_checkpoint=true

func command_feedback(result:Dictionary):
	if not result.ok or not result.get("rejected",[]).is_empty():hud.show_notice(result.message,6)
	hud.refresh()

func cancel_queue(id:String,index:int):
	var result=sim.cancel_queued(id,index)
	if result.ok:save_game(false,"调整后续命令")
	hud.show_notice(result.message,4);hud.refresh()

func focus_member(id:String,details=false):
	for s in sim.squads:
		for member in s.members:
			if member.id!=id:continue
			select_squad(s.id);focused_member_id=id
			camera_target=Vector3(member.pos.x,member.elevation+0.5,member.pos.y)
			camera_goal_size=minf(camera_goal_size,26)
			if member.building_id!="":
				selected_building=member.building_id;inspect_interior=true;inspection_floor=member.floor
			if camera_mode=="close":follow_member_id=id
			hud.refresh()
			if details:hud._details_open=true;hud.refresh()
			return

func focus_objective(id:String):
	if id=="evac":
		camera_home();camera_goal_size=36
	else:select_building(id)

func target_preview()->Dictionary:
	if command_mode=="":return {}
	var mouse=get_viewport().get_mouse_position();var bid=_pick_building(mouse)
	var point=ground_point(mouse);var level=inspection_floor if bid==selected_building and inspect_interior else 0
	if bid!="" and command_mode in ["garrison","repair"]:point=sim.building_by_id(bid).door
	var result=sim.command_availability(selected_ids,command_mode,point,bid,level,true)
	var names=[]
	for s in sim.squads:
		if s.id in selected_ids:names.append(s.name)
	result["point"]=point;result["text"]="%s · %s → %s"%[" / ".join(names),Commands.LABELS.get(command_mode,command_mode),sim.building_by_id(bid).get("name","街道")+(" %dF"%(level+1) if bid!="" else "")]
	return result

func _rebuild_city():
	var old_city=city
	remove_child(old_city)
	old_city.queue_free()
	city=Visuals.new()
	add_child(city)
	city.setup(sim.buildings)
	for effect in effect_meshes: effect.node.queue_free()
	effect_meshes.clear()

func _make_audio():
	if not review_mode:_load_audio_preferences()
	combat_audio=CombatAudio.new();add_child(combat_audio)
	combat_audio.configure(sound_enabled,sound_level,true)

func _audio_building()->String:
	# Audio occlusion follows the listener's actual room, not the inspected UI.
	if camera_mode!="close":return ""
	for building in sim.buildings:
		if Rect2(building.pos-building.size/2,building.size).has_point(Vector2(camera.position.x,camera.position.z)) and camera.position.y<building.floors*3.4:return building.id
	return ""

func _load_audio_preferences():
	var config=ConfigFile.new()
	if config.load(audio_settings_path)!=OK:return
	var on=config.get_value("sound","enabled",true)
	var value=config.get_value("sound","volume",0.5)
	sound_enabled=on if on is bool else true
	sound_level=clampf(float(value),0,1) if typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(value)) else 0.5

func _save_audio_preferences():
	if review_mode:return
	var config=ConfigFile.new();config.set_value("sound","enabled",sound_enabled);config.set_value("sound","volume",sound_level)
	config.save(audio_settings_path)

func set_sound_level(value:float):
	sound_level=clampf(value,0,1)
	if is_instance_valid(combat_audio):combat_audio.configure(sound_enabled,sound_level,in_menu or sim.paused)
	_save_audio_preferences();hud.refresh()

func toggle_sound():
	sound_enabled=not sound_enabled
	if is_instance_valid(combat_audio):combat_audio.configure(sound_enabled,sound_level,in_menu or sim.paused)
	_save_audio_preferences()
	hud.show_notice("音效已开启 · %d%%"%roundi(sound_level*100) if sound_enabled else "音效已静音")
	hud.refresh()

func _screenshot():
	var path = "user://blockade-screenshot.png"
	get_viewport().get_texture().get_image().save_png(path)
	hud.show_notice("截图已保存到 " + ProjectSettings.globalize_path(path), 6)

func call_medic(patient_id:String):
	var result=sim.issue_aid(["charlie"],patient_id,false)
	command_feedback(result)
	hud.refresh()
