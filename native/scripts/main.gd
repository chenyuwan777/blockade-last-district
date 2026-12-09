extends Node3D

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
var drag_start = Vector2.ZERO
var dragging = false
var pan_drag = false
var drag_position = Vector2.ZERO
var hud_clock = 0.0
var save_clock = 0.0
var sound_clock = 0.0
var effect_meshes: Array = []
var shot_stream: AudioStreamWAV
var audio_pool: Array = []
var audio_cursor = 0
var ambient: AudioStreamPlayer
var _last_phase = ""
var review_mode = false

func _ready():
	if review_mode:AudioServer.set_bus_mute(0,true)
	sim = Simulation.new()
	city = Visuals.new()
	add_child(city)
	city.setup(sim.buildings)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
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
	_make_audio()
	_update_actors(0.01)
	hud.refresh()
	hud.show_notice("选中小队，右键街道移动／右键建筑驻防。空格暂停，滚轮缩放，WASD 移动镜头。", 9)
	get_window().title = "封锁线 · 最后街区 | BLOCKADE"
	get_window().min_size = Vector2i(1000, 680)
	get_tree().auto_accept_quit = false

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if sim != null and not review_mode:
			save_game(false)
		get_tree().quit()

func _exit_tree():
	# Release looping playback before the audio server shuts down.
	if is_instance_valid(ambient):
		ambient.stop()
		ambient.stream = null
	for player in audio_pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	shot_stream = null

func _process(delta):
	if sim == null:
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
	sound_clock = maxf(0.0, sound_clock - dt)
	if hud_clock > 0.12:
		hud_clock = 0.0
		hud.refresh()
		overlay.queue_redraw()
	if save_clock > 20.0 and not review_mode:
		save_clock = 0.0
		save_game(false)
	if _last_phase != sim.phase:
		_last_phase = sim.phase
		if sim.phase in ["victory", "defeat"] and not review_mode:
			save_game(false)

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
	camera_center = camera_center.lerp(camera_target, minf(1, dt * 7))
	camera_size = lerpf(camera_size, camera_goal_size, minf(1, dt * 9))
	camera_angle = lerp_angle(camera_angle, camera_goal_angle, minf(1, dt * 7))
	camera.size = camera_size
	if camera_mode=="close":
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.fov=56
		close_distance=lerpf(close_distance,close_goal_distance,minf(1,dt*10))
		close_pitch=lerpf(close_pitch,close_goal_pitch,minf(1,dt*9))
		var offset=Vector3(sin(camera_angle)*cos(close_pitch),sin(close_pitch),cos(camera_angle)*cos(close_pitch))*close_distance
		var destination=_camera_clear_position(camera_center,camera_center+offset)
		camera.position=camera.position.lerp(destination,minf(1,dt*9)) if camera_transition>0 else destination
		camera_transition=maxf(0,camera_transition-dt)
	else:
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.position = camera_center + Vector3(sin(camera_angle) * 88, 84, cos(camera_angle) * 88)
	camera.look_at(camera_center, Vector3.UP)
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
		hud.show_notice("近景：中键拖动旋转，滚轮拉近。WASD 自由平移，C 跟随队员，Tab 返回战术视角。",6)
	else:
		camera_mode="tactical"
		follow_member_id=""
		camera_target.y=inspection_floor*3.4 if inspect_interior else 0
		hud.show_notice("战术视角：右键下令；Tab 可再次贴近观察。",3)
	hud.refresh()

func follow_selected_soldier():
	if selected_ids.is_empty(): selected_ids.assign(["alpha"])
	for squad in sim.squads:
		if squad.id not in selected_ids: continue
		for member in squad.members:
			if member.hp<=0: continue
			follow_member_id=member.id
			camera_target=Vector3(member.pos.x,member.get("elevation",0)+1.35,member.pos.y)
			camera_goal_angle=member.heading+PI+0.55
			return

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
			if sound_enabled and sound_clock <= 0:
				_play_shot()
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

func _unhandled_input(event):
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
			command_mode = ""
			inspect_interior = false
			selected_building = ""
		elif event.keycode == KEY_F12: _screenshot()
		elif event.keycode == KEY_F10:
			sound_enabled = not sound_enabled
			hud.show_notice("音效已开启" if sound_enabled else "音效已静音")
			ambient.volume_db = -31 if sound_enabled else -80
	if hud.modal_open:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if camera_mode=="close": close_goal_distance=maxf(1.4,close_goal_distance*0.86)
			else: camera_goal_size = maxf(20, camera_goal_size * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if camera_mode=="close": close_goal_distance=minf(28,close_goal_distance*1.16)
			else: camera_goal_size = minf(110, camera_goal_size * 1.13)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			pan_drag = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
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
		if pan_drag:
			if camera_mode=="close":
				camera_goal_angle-=event.relative.x*0.008
				close_goal_pitch=clampf(close_goal_pitch+event.relative.y*0.005,-0.05,1.1)
			else:
				var right = Vector3(cos(camera_angle), 0, -sin(camera_angle))
				var down = Vector3(sin(camera_angle), 0, cos(camera_angle))
				camera_target -= (right * event.relative.x + down * event.relative.y * 1.3) * camera_size / get_viewport().get_visible_rect().size.y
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
			hud.show_notice(result.get("message",""))
		elif marker.kind=="stairs":
			order_garrison_floor(marker.floor)
		elif marker.kind=="door":
			var result=sim.issue(selected_ids,"move",marker.point,"",append)
			hud.show_notice(result.get("message",""))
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
		hud.show_notice(result.get("message", "命令已下达"))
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
	hud.show_notice(result.get("message",""))
	hud.refresh()

func order_interior_position(point):
	if selected_building=="": return
	var result=sim.issue_floor_position(selected_ids,selected_building,inspection_floor,point,false)
	hud.show_notice(result.get("message",""))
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
	command_mode = kind
	hud.show_notice({"move":"点击街道下达移动命令", "attack_move":"点击目标位置，沿途接敌开火", "garrison":"点击建筑，将从入口进入并分配窗位", "repair":"工程组：点击需要修复的建筑", "grenade":"点击投掷区域，消耗手雷"}.get(kind,"请选择目标"))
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
	hud.show_notice(result.get("message", "命令已下达"))
	hud.refresh()

func toggle_pause():
	sim.paused = not sim.paused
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
	hud.show_notice("行动开始。占领公寓救援居民，修复变电站，守到撤离窗口。", 5)
	hud.refresh()

func restart_mission():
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
	camera_mode="tactical"
	follow_member_id=""
	inspect_interior = false
	selected_building = ""
	inspection_floor = 0
	camera_target = Vector3(48, 0, 44)
	camera_goal_size = 66
	camera_goal_angle = 0.55

func save_game(notice = true):
	var file = FileAccess.open("user://blockade-v05-save.tmp", FileAccess.WRITE)
	if file == null:
		if notice: hud.show_notice("保存失败：无法写入本机存档目录。")
		return false
	file.store_var({"version":4, "sim":sim.to_save(), "camera":camera_target, "zoom":camera_goal_size, "angle":camera_goal_angle})
	file.close()
	var result = DirAccess.rename_absolute("user://blockade-v05-save.tmp", "user://blockade-v05-save.dat")
	if notice: hud.show_notice("进度已保存。F9 可恢复，恢复后自动暂停。" if result == OK else "保存失败。")
	return result == OK

func load_game():
	var save_path = "user://blockade-v05-save.dat" if FileAccess.file_exists("user://blockade-v05-save.dat") else "user://blockade-v04-save.dat" if FileAccess.file_exists("user://blockade-v04-save.dat") else "user://blockade-save.dat"
	if not FileAccess.file_exists(save_path):
		hud.show_notice("尚无原生版本存档。")
		return
	var file = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		hud.show_notice("无法读取存档。")
		return
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version",0) not in [3,4] or not data.get("sim") is Dictionary:
		hud.show_notice("存档不兼容或已损坏。")
		return
	if not sim.from_save(data.sim):
		hud.show_notice("存档不兼容或已损坏。")
		return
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
	hud.show_notice("存档已恢复，战斗暂停。按空格继续。")
	hud.refresh()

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
	var data = PackedByteArray()
	var rng = RandomNumberGenerator.new()
	rng.seed = 46
	for i in range(3300):
		var t = i / 22050.0
		var envelope = exp(-t * 35)
		var sample = (rng.randf_range(-1,1) * 0.65 + sin(t * 220) * 0.35) * envelope
		data.append(int(clampf(sample * 110 + 128, 0, 255)))
	shot_stream = AudioStreamWAV.new()
	shot_stream.format = AudioStreamWAV.FORMAT_8_BITS
	shot_stream.mix_rate = 22050
	shot_stream.data = data
	for i in range(8):
		var player = AudioStreamPlayer.new()
		player.stream = shot_stream
		player.volume_db = -25
		add_child(player)
		audio_pool.append(player)
	var wind = PackedByteArray()
	var value = 0.0
	for i in range(44100):
		value = lerpf(value, rng.randf_range(-1,1), 0.035)
		wind.append(int(clampf(value * 100 + 128, 0,255)))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 22050
	stream.data = wind
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 44100
	ambient = AudioStreamPlayer.new()
	ambient.stream = stream
	ambient.volume_db = -31
	add_child(ambient)
	# Headless rule checks have no audio device to consume the looping playback.
	if DisplayServer.get_name() != "headless":
		ambient.play()

func _play_shot():
	sound_clock = 0.055
	var player = audio_pool[audio_cursor % audio_pool.size()]
	audio_cursor += 1
	player.pitch_scale = 0.86 + fmod(float(audio_cursor) * 0.17, 0.3)
	player.play()

func _screenshot():
	var path = "user://blockade-screenshot.png"
	get_viewport().get_texture().get_image().save_png(path)
	hud.show_notice("截图已保存到 " + ProjectSettings.globalize_path(path), 6)
