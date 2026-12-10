extends Node2D

var controller
var map_rect = Rect2(14, 600, 160, 112)
var font = SystemFont.new()
var map_input: Control
var map_dragging = false
var ground_route
var route_clock=0.0

func _ready():
	ground_route=preload("res://scripts/ground_route.gd").new()
	ground_route.controller=controller
	controller.add_child.call_deferred(ground_route)
	font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "Arial"])
	z_index = 50
	map_input = Control.new()
	map_input.name = "TacticalMapInput"
	map_input.mouse_filter = Control.MOUSE_FILTER_STOP
	map_input.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	map_input.tooltip_text = "左键点击或拖动：定位镜头\n右键街道：移动小队；右键建筑：驻防\nShift + 右键：追加命令"
	map_input.gui_input.connect(_map_gui_input)
	add_child(map_input)
	get_viewport().size_changed.connect(_layout_map)
	_layout_map()

func _layout_map():
	map_rect = Rect2(14, get_viewport_rect().size.y - 126, 160, 112)
	map_input.position = map_rect.position - Vector2(6, 6)
	map_input.size = map_rect.size + Vector2(12, 12)
	queue_redraw()

func _map_inner() -> Rect2:
	return Rect2(map_rect.position + Vector2(7, 24), map_rect.size - Vector2(14, 29))

func _map_point(local_position: Vector2) -> Vector2:
	var inner = _map_inner()
	var point = (local_position + map_input.position - inner.position) / inner.size * Vector2(96, 88)
	return Vector2(clampf(point.x, 1, 95), clampf(point.y, 1, 87))

func _map_gui_input(event: InputEvent):
	# Consume both press and release here; the world must never receive a second order.
	map_input.accept_event()
	if controller == null or controller.hud == null or controller.hud.modal_open:
		map_dragging = false
		return
	if event is InputEventMouseButton:
		if event.pressed:
			controller.dragging = false
			controller.pan_drag = false
			controller.orbit_drag = false
		if event.button_index == MOUSE_BUTTON_LEFT:
			map_dragging = event.pressed and _map_inner().has_point(event.position + map_input.position)
			if map_dragging:
				_focus_map_point(_map_point(event.position))
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not _map_inner().has_point(event.position + map_input.position):
				return
			if controller.selected_ids.is_empty():
				controller.hud.show_notice("请先选择一支小队（快捷键 1–4）。")
				return
			var point = _map_point(event.position)
			var building_id = ""
			for b in controller.sim.buildings:
				if Rect2(b.pos - b.size / 2, b.size).has_point(point):
					building_id = b.id
					break
			var kind=controller.command_mode if controller.command_mode!="" else "garrison" if building_id!="" else "move"
			if building_id!="" and kind in ["garrison","repair"]:point=controller.sim.building_by_id(building_id).door
			var result = controller.sim.issue(controller.selected_ids, kind, point, building_id, event.shift_pressed)
			controller.command_feedback(result)
			if result.get("ok", false):
				controller.city.mark_target(point)
				controller.command_mode = ""
			controller.hud.refresh()
	elif event is InputEventMouseMotion and map_dragging:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_focus_map_point(_map_point(event.position))
		else:
			map_dragging = false

func _focus_map_point(point: Vector2):
	var close_view = controller.get("camera_mode") == "close"
	if close_view: controller.follow_member_id = ""
	controller.camera_target = Vector3(point.x, 1.35 if close_view else 0, point.y)
	queue_redraw()

func _draw():
	if controller == null or controller.get("in_menu"):
		return
	draw_style_box(_panel(), map_rect.grow(6))
	draw_string(font, map_rect.position + Vector2(5,16), "第七区", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("b9c1bd"))
	var inner = _map_inner()
	var scale2 = inner.size / Vector2(96,88)
	for x in [32,64]:
		draw_line(inner.position + Vector2(x,0)*scale2,inner.position + Vector2(x,88)*scale2,Color("59615f"),3)
	draw_line(inner.position+Vector2(0,44)*scale2,inner.position+Vector2(96,44)*scale2,Color("59615f"),3)
	for b in controller.sim.buildings:
		var rect = Rect2(inner.position+(b.pos-b.size/2)*scale2,b.size*scale2)
		draw_rect(rect,Color("59695c") if b.secured else Color("474d4b"))
		if b.id == controller.selected_building: draw_rect(rect,Color("d9b678"),false,1.5)
	for s in controller.sim.squads:
		if s.hp > 0:
			draw_circle(inner.position+s.pos*scale2,3.0,s.color)
	for e in controller.sim.enemies:
		draw_circle(inner.position+e.pos*scale2,1.6,Color("ce8572"))
	var center = inner.position+Vector2(controller.camera_center.x,controller.camera_center.z)*scale2
	draw_rect(Rect2(center-Vector2(22,16),Vector2(44,32)),Color("bfc3b7"),false,1)
	if controller.dragging and controller.drag_start.distance_to(controller.drag_position)>12:
		var rect=Rect2(controller.drag_start,controller.drag_position-controller.drag_start).abs()
		draw_rect(rect,Color(0.85,0.71,0.47,0.1))
		draw_rect(rect,Color("d9b678"),false,1.1)
	if controller.command_mode!="" and controller.has_method("target_preview"):
		var preview=controller.target_preview()
		var target=Vector3(preview.point.x,0.25,preview.point.y)
		if not controller.camera.is_position_behind(target):
			var at=controller.camera.unproject_position(target);var tint=Color("d9b678") if preview.ok else Color("ce8572")
			draw_arc(at,10,0,TAU,24,tint,1.5,true)
			draw_line(at-Vector2(15,0),at+Vector2(15,0),tint,1)
			draw_line(at-Vector2(0,15),at+Vector2(0,15),tint,1)
	for marker in _world_markers():
		var pos = marker.position
		draw_style_box(_panel(),Rect2(pos-Vector2(11,17),Vector2(22,21)))
		draw_string(font,pos+Vector2(-4,-2),str(marker.number),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("d9b678"))
		draw_rect(Rect2(pos+Vector2(-10,2),Vector2(20*marker.health,2)),Color("93af8e"))

func _route_path(squad: Dictionary) -> Array:
	if controller.get("camera_mode")=="close" or squad.id not in controller.selected_ids or squad.hp<=0:return []
	var member={}
	for candidate in squad.get("members",[]):
		if candidate.hp>0 and not candidate.get("path",[]).is_empty():
			member=candidate
			break
	if member.is_empty():return []
	var points:Array=[_route_point(member.pos,float(member.get("elevation",0)))]
	var elevations=member.get("path_heights",[])
	for i in range(member.path.size()):
		points.append(_route_point(member.path[i],float(elevations[i]) if i<elevations.size() else float(member.get("elevation",0))))
	return points

func _route_segments(squad: Dictionary) -> Array:
	# Projection query retained for picking/review; rendering uses depth-tested soles.
	var segments:Array=[]
	var points=_route_path(squad)
	for i in range(points.size()-1):
		var camera=controller.camera
		if camera.is_position_behind(points[i]) or camera.is_position_behind(points[i+1]):continue
		var a=camera.unproject_position(points[i]);var b=camera.unproject_position(points[i+1])
		if a.is_finite() and b.is_finite() and a.distance_to(b)<get_viewport_rect().size.length()*2:segments.append(PackedVector2Array([a,b]))
	return segments

func _route_point(point: Vector2, elevation: float) -> Vector3:
	# Imported asphalt is at -0.01 m; pavement slabs top out at +0.16 m.
	# Use their actual surfaces rather than the old screen-overlay lift.
	var surface=-0.006
	for x in [16.0,48.0,80.0]:
		for z in [23.0,65.0]:
			if Rect2(Vector2(x-13.5,z-13.5),Vector2(27,27)).has_point(point):surface=0.166
	for building in controller.sim.buildings:
		if Rect2(building.pos-building.size/2,building.size).has_point(point):
			surface = 0.53
			break
	return Vector3(point.x,elevation+surface,point.y)

func _world_markers() -> Array:
	var markers: Array = []
	if controller.get("camera_mode") == "close": return markers
	# Only the selected squads get floating markers, leaving architecture readable.
	for i in range(controller.sim.squads.size()):
		var s = controller.sim.squads[i]
		if s.hp <= 0 or s.id not in controller.selected_ids: continue
		var elevation = 0.0
		if not s.members.is_empty(): elevation = float(s.members[0].get("elevation",float(s.members[0].get("floor",0))*3.4))
		if s.building_id != "":
			if not controller.inspect_interior or controller.selected_building != s.building_id: continue
			var viewed_floor = controller.get("inspection_floor")
			if int(s.members[0].get("floor",0)) != (0 if viewed_floor == null else int(viewed_floor)): continue
		var world = Vector3(s.pos.x,2.8+elevation,s.pos.y)
		if controller.camera.is_position_behind(world): continue
		var pos = controller.camera.unproject_position(world)
		if not pos.is_finite(): continue
		markers.append({"position":pos,"number":i+1,"health":s.hp/maxf(1,s.max_hp)})
	return markers

func _panel():
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.075,0.09,0.095,0.9)
	s.border_color = Color("3b4445")
	s.set_border_width_all(0)
	s.set_corner_radius_all(2)
	return s

func _process(delta):
	if controller==null:return
	if controller.command_mode!="":queue_redraw()
	if not is_instance_valid(ground_route) or ground_route.multimesh==null:return
	var enabled=not controller.in_menu and controller.camera_mode!="close" and not controller.hud.modal_open
	ground_route.visible=enabled
	route_clock+=delta
	if route_clock<0.1:return
	route_clock=0.0
	var paths:Array=[]
	for squad in controller.sim.squads:paths.append(_route_path(squad))
	ground_route.update_paths(paths,enabled)
