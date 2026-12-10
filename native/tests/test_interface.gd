extends SceneTree
var game
var failures = 0

class FloorProbe extends Node:
	var sim
	var selected_ids = ["alpha"]
	var selected_building = "apartments"
	var inspection_floor = 0
	var inspect_interior = true
	var speed = 1.0
	var command_mode = ""
	var floor_orders = []
	func set_inspection_floor(level): inspection_floor = level
	func order_garrison_floor(level): floor_orders.append(level)
func _initialize():
	call_deferred("run")
func check(value, label):
	if not value:
		failures += 1
		push_error(label)
	else:
		print("PASS: ", label)
func click(point: Vector2, button: int, shift = false):
	var motion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event = InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = button
		event.pressed = pressed
		event.shift_pressed = shift
		root.push_input(event, true)
func at(point: Vector2) -> Vector2:
	var inner = game.overlay._map_inner()
	return inner.position + point / Vector2(96, 88) * inner.size
func key(code: int):
	for pressed in [true, false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
func run():
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate()
	game.review_mode = true
	root.add_child(game)
	game.set_process(false)
	await process_frame
	await process_frame
	check(game.hud.top_bar.size.y <= 56, "top strip stays below 56 pixels")
	check(game.hud.bottom_bar.size.y <= 100, "default squad strip stays below 100 pixels")
	check(not game.hud.task_panel.visible and not game.hud.log_panel.visible, "objectives and radio do not occupy persistent side panels")
	check(not game.hud.selection_panel.visible and not game.hud.command_row.visible, "details and commands stay hidden without selection")
	var occupied = game.hud.top_bar.size.x * game.hud.top_bar.size.y + game.hud.bottom_bar.size.x * game.hud.bottom_bar.size.y + 342 * 32 + 106 * 32 + 172 * 124
	check(occupied < 1440 * 900 * 0.25, "default interface leaves over 75 percent of the battlefield visible")
	check(not game.hud.bottom_bar.get_global_rect().intersects(game.overlay.map_rect.grow(6)), "minimap does not overlap squad controls")
	game.select_squad("alpha")
	await process_frame
	check(game.hud.command_row.visible and game.hud.selection_panel.visible and game.hud.personnel_group.visible, "selecting a squad opens its live personnel roster")
	click(game.hud.details_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	check(not game.hud.selection_panel.visible, "personnel button can fold the live roster away")
	click(game.hud.details_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	check(game.hud.selection_panel.visible, "personnel button reopens the live roster")
	var paused_before = game.sim.paused
	var pause_key = InputEventKey.new()
	pause_key.keycode = KEY_SPACE
	pause_key.physical_keycode = KEY_SPACE
	pause_key.pressed = true
	root.push_input(pause_key, true)
	check(game.sim.paused != paused_before, "clicking a command control does not steal the pause shortcut")
	click(at(Vector2(32,44)), MOUSE_BUTTON_LEFT)
	check(game.camera_target.distance_to(Vector3(32,0,44)) < 0.01, "map left click focuses camera")
	check(game.selected_ids == ["alpha"] and not game.dragging, "map event does not change world selection or leave drag active")
	click(at(Vector2(32,44)), MOUSE_BUTTON_RIGHT)
	check(game.sim.squads[0].order == "move", "map right click issues movement")
	check(game.sim.squads[0].target.distance_to(Vector2(32,44)) < 0.01, "movement target uses map coordinates")
	click(at(Vector2(64,44)), MOUSE_BUTTON_RIGHT, true)
	check(game.sim.squads[0].queue.size() == 1, "Shift adds exactly one queued order; no duplicate world input")
	click(at(Vector2(48,24)), MOUSE_BUTTON_RIGHT)
	check(game.sim.squads[0].order == "garrison" and game.sim.squads[0].target_building == "warehouse", "map right click building reserves garrison")
	game.hud.show_help()
	await process_frame
	var target = game.camera_target
	click(at(Vector2(10,10)), MOUSE_BUTTON_LEFT)
	check(game.camera_target == target, "help modal blocks map input")
	var panel = game.hud.help_overlay.get_child(0)
	check(panel.size.y <= 650 and panel.position.y >= 0, "help panel stays inside viewport")
	game.hud.hide_help()
	var probe = FloorProbe.new()
	probe.sim = game.sim
	root.add_child(probe)
	game.hud.controller = probe
	game.hud.refresh()
	await process_frame
	await process_frame
	check(game.hud.selection_panel.size.y <= 360 and is_equal_approx(game.hud.selection_panel.size.y,game.hud.selection_panel.get_combined_minimum_size().y), "first building selection fits its content after one refresh without stale blank space")
	var actual_floors = game.sim.building_by_id("apartments").floors
	var correct_floors = true
	for i in range(game.hud.floor_buttons.size()):
		correct_floors = correct_floors and game.hud.floor_buttons[i].visible == (i < actual_floors)
	check(correct_floors, "building exposes precisely its actual floors")
	click(game.hud.floor_buttons[1].get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	check(probe.inspection_floor == 1 and probe.floor_orders.is_empty(), "viewing a floor does not issue a movement order")
	click(game.hud.floor_order.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	check(probe.floor_orders == [1], "explicit floor deployment issues exactly one order to the viewed floor")
	game.hud.controller = game
	probe.queue_free()
	await _test_real_floor_controls()
	await _test_building_plan()
	await _test_camera_controls()
	await _test_progression_ui()
	await _test_scene_room_markers()
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _test_real_floor_controls():
	# Exercise the actual controller and simulation, beyond the UI callback probe.
	game.selected_ids.clear()
	game.selected_building = ""
	game.inspect_interior = false
	game.hud.refresh()
	game.select_building("apartments")
	await process_frame
	await process_frame
	check(game.hud.selection_panel.visible and not game.hud.command_row.visible, "building details open without selecting a squad")
	check(game.hud.floor_order.disabled, "floor deployment is disabled until a squad is selected")
	check(not game.hud.selection_panel.get_global_rect().intersects(game.hud.bottom_bar.get_global_rect()), "unselected building panel is not covered by the squad strip")
	var before_view = game.sim.to_save()
	click(game.hud.floor_buttons[1].get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	check(game.inspection_floor == 1 and game.selected_building == "apartments", "real floor button changes the inspected apartment floor")
	check(game.sim.to_save() == before_view, "real floor viewing leaves all simulation orders and paths unchanged")
	game.select_squad("alpha")
	await process_frame
	check(game.inspection_floor == 1 and game.inspect_interior and game.selected_building == "apartments", "selecting occupants preserves the inspected floor")
	check(not game.hud.selection_panel.get_global_rect().intersects(game.hud.bottom_bar.get_global_rect()), "building panel remains clear of the expanded command strip")
	click(game.hud.floor_order.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var squad = game.sim.squads[0]
	check(squad.order == "garrison" and squad.target_building == "apartments" and squad.target_floor == 1, "real floor deployment sends the selected squad to 2F")
	check(squad.members.all(func(m): return m.target_floor == 1), "floor deployment assigns every soldier the requested floor")
	for _i in range(1200):
		game.sim.tick(0.1)
		if squad.order == "hold" and squad.building_id == "apartments" and squad.floor == 1:
			break
	check(squad.order == "hold" and squad.building_id == "apartments" and squad.floor == 1, "deployed soldiers actually arrive on the requested floor")
	game._update_camera(1.0)
	game._update_actors(0.1)
	game.hud.refresh()
	await process_frame
	var building = game.sim.building_by_id("apartments")
	var room_point = building.pos + Vector2(0, -2)
	check(game.sim.is_interior_walkable(building, room_point, 1), "interior right-click fixture is clear floor rather than furniture")
	var screen_point = game.camera.unproject_position(Vector3(room_point.x, 3.4 + 0.48, room_point.y))
	check(not game.hud.selection_panel.get_global_rect().has_point(screen_point) and not game.hud.bottom_bar.get_global_rect().has_point(screen_point), "interior right-click target lies in the exposed battlefield")
	click(screen_point, MOUSE_BUTTON_RIGHT)
	check(squad.order == "room_move" and squad.target_floor == 1 and squad.target_building == "apartments", "right-click on an inspected upper floor issues room_move on that floor")
	check(squad.target.distance_to(room_point) < 0.03, "interior cursor is projected onto the inspected floor plane")
	check(squad.members.all(func(m): return m.target_floor == 1), "room movement does not redirect soldiers to ground-floor garrison")
	var orders_before_help = game.sim.to_save()
	game.hud.show_help()
	await process_frame
	click(game.hud.floor_buttons[0].get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	click(screen_point + Vector2(20, 0), MOUSE_BUTTON_RIGHT)
	check(game.inspection_floor == 1 and game.sim.to_save() == orders_before_help, "help modal blocks both real floor controls and interior movement")
	game.hud.hide_help()

func _test_camera_controls():
	var squad = game.sim.squads[0]
	check(not game.overlay._route_segments(squad).is_empty(), "active selected movement exposes a tactical route")
	game.selected_ids.clear()
	check(game.overlay._route_segments(squad).is_empty(), "unselected squads do not display route overlays")
	game.selected_ids.assign(["alpha"])
	var camera_transform = game.camera.global_transform
	game.camera.look_at(game.camera.global_position + game.camera.global_basis.z, Vector3.UP)
	check(game.overlay._route_segments(squad).is_empty() and game.overlay._world_markers().is_empty(), "points behind the camera produce neither route lines nor floating labels")
	game.camera.global_transform = camera_transform
	var before_camera = game.sim.to_save()
	click(game.hud.camera_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	game._update_camera(1.0)
	check(game.camera_mode == "close" and game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "top camera button enables the real perspective camera")
	check(game.hud.camera_button.text == "近景跟随" and game.hud.top_bar.size.y <= 56, "camera mode is visible without enlarging the top strip")
	check(game.follow_member_id == squad.members[0].id and not game._followed_member().is_empty(), "close camera follows an actual living selected soldier")
	check(game.sim.to_save() == before_camera, "switching camera mode leaves battle state and movement orders unchanged")
	check(game.overlay._route_segments(squad).is_empty() and game.overlay._world_markers().is_empty(), "close view suppresses world routes and squad labels")
	check(game.overlay.map_input.visible, "close view retains the tactical minimap")
	var old_angle = game.camera_goal_angle
	var old_pitch = game.close_goal_pitch
	var middle = InputEventMouseButton.new()
	middle.position = Vector2(600, 400)
	middle.global_position = middle.position
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	root.push_input(middle, true)
	var orbit = InputEventMouseMotion.new()
	orbit.position = Vector2(640, 420)
	orbit.global_position = orbit.position
	orbit.relative = Vector2(40, 20)
	orbit.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	root.push_input(orbit, true)
	middle.pressed = false
	root.push_input(middle, true)
	check(not is_equal_approx(game.camera_goal_angle, old_angle) and not is_equal_approx(game.close_goal_pitch, old_pitch) and not game.pan_drag, "middle drag orbits the close camera and releases cleanly")
	var old_distance = game.close_goal_distance
	click(Vector2(640,420), MOUSE_BUTTON_WHEEL_UP)
	check(game.close_goal_distance < old_distance, "scroll wheel brings the close camera nearer")
	check(game.sim.to_save() == before_camera, "orbiting and zooming do not move soldiers or issue orders")
	click(at(Vector2(32,44)), MOUSE_BUTTON_LEFT)
	game._update_camera(1.0)
	check(game.follow_member_id == "" and Vector2(game.camera_target.x,game.camera_target.z).distance_to(Vector2(32,44)) < 0.01, "minimap navigation releases close follow and keeps the chosen location")
	key(KEY_C)
	game._update_camera(1.0)
	check(game.follow_member_id == squad.members[0].id, "C resumes following the selected soldier")
	game.hud.show_help()
	await process_frame
	click(game.hud.camera_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	key(KEY_TAB)
	check(game.camera_mode == "close", "help modal blocks both the camera button and Tab switching")
	game.hud.hide_help()
	key(KEY_TAB)
	game._update_camera(1.0)
	check(game.camera_mode == "tactical" and game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(game.camera.fov,32.0), "Tab returns from close view to the tactical camera")
	check(game.sim.to_save() == before_camera, "the complete camera interaction preserves the simulation")
	game.sim.issue(["alpha"], "hold")
	check(game.overlay._route_segments(squad).is_empty(), "holding position removes the active route overlay")

func _test_building_plan():
	var plan = game.hud.building_plan
	var squad = game.sim.squads[0]
	var building = game.sim.building_by_id("apartments")
	check(game.hud.selection_panel.size.x <= 220 and game.hud.selection_panel.size.y <= 360, "building command card remains at most 220 by 360 pixels")
	check(game.hud.building_group.visible and not game.hud.personnel_group.visible, "building view shows a live floor plan rather than automatic personnel cards")
	check(plan.building.id == "apartments" and plan.floor_index == 1 and not plan.layout.walls.is_empty() and not plan.layout.furniture.is_empty(), "floor plan reads the real selected geometry and furniture")
	var floor_tips_match = true
	for level in range(building.floors):
		var tip = game.hud.floor_buttons[level].tooltip_text
		floor_tips_match = floor_tips_match and plan.City.floor_layout(building,level).floor_name in tip and "当前" in tip and "点击只查看，不移动士兵" in tip
	check(floor_tips_match, "floor tooltips show real floor purpose, occupancy and view-only behavior")
	check(plan.floor_members().size() == 4, "floor plan contains the four soldiers actually inside this level")
	var member = squad.members[0]
	var previous_floor = member.floor
	member.floor = 0
	game.hud.refresh()
	check(plan.floor_members().size() == 3 and game.hud.floor_buttons[0].text.ends_with("·1"), "floor plans and floor tabs filter soldiers by their actual level")
	member.floor = previous_floor
	game.sim.enemies.append({"id":"interface_enemy","hp":20.0,"pos":building.pos,"building_id":building.id,"floor":1})
	game.hud.refresh()
	check(plan.floor_enemies().size() == 1 and "敌1" in game.hud.selected_subtitle.text, "current-floor threats appear in the plan and compact status")
	game.sim.enemies[-1].floor = 0
	game.hud.refresh()
	check(plan.floor_enemies().is_empty(), "enemies on other floors are not drawn on this plan")
	game.sim.enemies.pop_back()
	game.selected_ids.clear()
	game.hud.refresh()
	await process_frame
	var before_selection = game.sim.to_save()
	click(plan.global_position+plan.point_to_screen(member.pos),MOUSE_BUTTON_LEFT)
	check(game.selected_ids == ["alpha"] and game.inspection_floor == 1, "clicking a real soldier in the floor plan selects the squad without changing floors")
	check(game.sim.to_save() == before_selection, "selecting a plan marker does not issue a movement order")
	check(game.focused_member_id == member.id and game.hud.personnel_group.visible, "floor-plan member click opens the actual soldier profile")
	click(game.hud.profile_back.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	await process_frame
	var room_point = building.pos+Vector2(0,2)
	check(game.sim.is_interior_walkable(building,room_point,1), "plan movement fixture is valid open floor")
	check(plan.layout.floor_name in plan._get_tooltip(plan.point_to_screen(room_point)), "open floor tooltip identifies the actual current-floor purpose without an extra HUD row")
	click(plan.global_position+plan.point_to_screen(room_point),MOUSE_BUTTON_LEFT)
	check(squad.order == "room_move" and squad.target_floor == 1 and squad.target.distance_to(room_point) < 0.03, "clicking floor-plan ground dispatches real same-floor room movement")
	check(squad.queue.is_empty(), "floor-plan input does not create a duplicate world order")
	var target = squad.target
	var furniture = plan.layout.furniture[0].pos
	click(plan.global_position+plan.point_to_screen(furniture),MOUSE_BUTTON_LEFT)
	check(squad.order == "room_move" and squad.target == target, "furniture in the floor plan is blocked by the real movement rules")
	var searchable=plan.layout.furniture.filter(func(f):return f.action!="")[0]
	click(plan.global_position+plan.point_to_screen(searchable.pos),MOUSE_BUTTON_LEFT)
	check(squad.order=="interact" and squad.object_id==searchable.id,"clicking a searchable cabinet sends the squad to that physical object")
	check(squad.queue.is_empty(),"search clicks do not leak into duplicate world movement")
	var worked=false
	for _i in range(800):
		game.sim.tick(0.1)
		if squad.members.any(func(m):return m.interacting):worked=true;break
	check(worked,"the UI search order produces a real soldier interaction after walking there")
	game.sim.issue(["alpha"],"hold")
	game.hud.show_help()
	await process_frame
	var before_help = game.sim.to_save()
	click(plan.global_position+plan.point_to_screen(building.pos+Vector2(0,-2)),MOUSE_BUTTON_RIGHT)
	check(game.sim.to_save() == before_help, "help overlay blocks floor-plan commands")
	game.hud.hide_help()
	await _test_building_purpose_actions()
	game.select_building("apartments")
	game.set_inspection_floor(1)
	game.select_squad("alpha")
	game.sim.issue_floor_position(["alpha"],"apartments",1,building.pos+Vector2(0,-2))
	game._update_camera(1.0)
	await process_frame

func _test_building_purpose_actions():
	var squad = game.sim.squads[1]
	var original = squad.duplicate(true)
	game.select_squad("bravo")
	for bid in ["warehouse","police"]:
		game.select_building(bid)
		await process_frame
		check("弹药" in game.hud.building_primary.text, "%s offers its actual ammunition action" % bid)
		click(game.hud.building_primary.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
		check(squad.order == "resupply" and squad.target_building == bid, "%s supply button issues the real building-specific resupply order" % bid)
	var clinic = game.sim.building_by_id("clinic")
	var was_secured = clinic.secured
	game.select_building("clinic")
	await process_frame
	check("药包" in game.hud.building_primary.text and "到 1F" in game.hud.floor_order.text, "clinic keeps supply and explicit floor deployment distinct")
	clinic.secured = true
	game.hud.refresh()
	click(game.hud.building_primary.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	check(squad.order == "resupply" and squad.target_building == "clinic", "medical supply button routes the selected squad to the clinic")
	squad.members[0].hp -= 10
	squad.hp -= 10
	game.hud.refresh()
	click(game.hud.command_buttons.heal.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	check(squad.order == "heal", "stable healing command starts the actual finite-kit action from a clinic view")
	clinic.secured = was_secured
	game.select_building("power")
	await process_frame
	check("恢复供电" in game.hud.building_primary.text and "到 1F" in game.hud.floor_order.text, "power building presents electrical restoration and repair")
	click(game.hud.building_primary.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	check(squad.order == "repair" and squad.target_building == "power", "power restoration uses the real engineering repair order")
	game.select_building("market")
	await process_frame
	check(game.hud.floor_order.text.contains("到 1F"), "market presents a control-supplies action")
	click(game.hud.floor_order.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	check(squad.order == "garrison" and squad.target_building == "market", "market control enters the actual building")
	game.select_building("apartments")
	game.set_inspection_floor(1)
	await process_frame
	check("搜救" in game.hud.building_primary.text and "到 2F" in game.hud.floor_order.text, "residence separates rescue entry from the inspected-floor window order")
	click(game.hud.floor_order.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	check(squad.order == "garrison" and squad.target_floor == 1, "window action respects the inspected apartment floor")
	squad.clear()
	squad.merge(original,true)

func _test_progression_ui():
	game.camera_home()
	game.select_squad("alpha")
	await process_frame
	check(game.hud.personnel_group.visible,"selecting a squad keeps progression roster available")
	var squad = game.sim.squads[0]
	var originals = squad.members.duplicate(true)
	var top_height = game.hud.top_bar.size.y
	var bottom_height = game.hud.bottom_bar.size.y
	for member in squad.members:
		for field in ["xp","rank","rank_name","kills"]: member.erase(field)
	game.hud.refresh()

	check(game.hud.member_widgets[0].career.text.begins_with("新兵 · 弹匣") and "经验 0 · 击杀 0" in game.hud.member_widgets[0].career.tooltip_text, "legacy soldiers without progression fields display safe defaults")
	check("老兵 0" in game.hud.squad_cards.alpha.title.tooltip_text, "squad cards omit an empty veteran count")
	var member = squad.members[0]
	member.merge({"xp":135,"rank":2,"rank_name":"老兵","kills":9},true)
	squad.members[1].merge({"xp":null,"rank":null,"rank_name":null,"kills":null},true)
	game.hud.refresh()
	check(game.hud.member_widgets[0].career.text.begins_with("老兵 · 弹匣") and "经验 135 · 击杀 9" in game.hud.member_widgets[0].career.tooltip_text, "personnel details display real rank name experience and kills")
	check(game.hud.member_widgets[0].health.text == "健康" and "生命" in game.hud.member_widgets[0].row.tooltip_text, "healthy personnel use a compact condition label with exact health in the tooltip")
	check(game.hud.member_widgets[1].career.text.begins_with("新兵 · 弹匣") and "经验 0 · 击杀 0" in game.hud.member_widgets[1].career.tooltip_text, "null optional progression values remain safe to display")
	check("老兵 1" in game.hud.squad_cards.alpha.title.tooltip_text, "squad cards count living promoted soldiers")
	member.rank = 1
	game.hud.refresh()
	check("老兵 0" in game.hud.squad_cards.alpha.title.tooltip_text, "rank-one soldiers are not mislabeled as veterans")
	member.rank = 2
	check(game.hud.top_bar.size.y == top_height and game.hud.bottom_bar.size.y == bottom_height, "progression details do not enlarge persistent HUD strips")
	member.hp = 0
	game.hud.refresh()
	check("老兵 0" in game.hud.squad_cards.alpha.title.tooltip_text, "casualties are excluded from the active veteran count")
	for i in range(squad.members.size()):
		squad.members[i].clear()
		squad.members[i].merge(originals[i],true)
	game.hud.refresh()


func _scene_marker(id: String) -> Dictionary:
	for marker in game.room_markers():
		if marker.id == id: return marker
	return {}

func _test_scene_room_markers():
	game.camera_home()
	game.select_squad("alpha")
	game.select_building("apartments")
	game.set_inspection_floor(1)
	game._update_camera(1.0)
	await process_frame
	var squad = game.sim.squads[0]
	var building = game.sim.building_by_id("apartments")
	var up = _scene_marker("up")
	click(game.camera.unproject_position(up.world),MOUSE_BUTTON_RIGHT)
	var up_ok = squad.order == "garrison" and squad.target_floor == 2
	game.set_inspection_floor(2)
	game._update_camera(1.0)
	var down = _scene_marker("down")
	click(game.camera.unproject_position(down.world),MOUSE_BUTTON_RIGHT)
	check(up_ok and squad.order == "garrison" and squad.target_floor == 1, "projected stair markers issue real adjacent-floor orders in both directions")
	game.set_inspection_floor(1)
	game._update_camera(1.0)
	var window = _scene_marker("window_0")
	click(game.camera.unproject_position(window.world),MOUSE_BUTTON_RIGHT)
	check(squad.order == "room_move" and squad.target_floor == 1 and squad.target.distance_to(window.point) < 0.03 and squad.members.all(func(m): return m.target_floor == 1 and not m.path.is_empty()), "projected window marker creates valid same-floor paths for the entire squad")
	game.set_inspection_floor(0)
	game._update_camera(1.0)
	var door = _scene_marker("door")
	click(game.camera.unproject_position(door.world),MOUSE_BUTTON_RIGHT)
	check(squad.order == "move" and squad.target.distance_to(building.exit) < 0.03 and squad.members.all(func(m): return m.path_heights.has(0.0) and m.path_heights.max() >= 3.4), "projected exit marker routes upstairs soldiers down to the exterior without teleporting")
	game.set_inspection_floor(1)
	game.toggle_camera_mode()
	game._update_camera(1.0)
	# Deliberately place an otherwise hittable world marker underneath the real top HUD.
	window = _scene_marker("window_0")
	var before_ui = game.sim.to_save()
	# Continuous orbit preserves heading: explicitly face this fixture marker.
	game.camera.look_at(window.world,Vector3.UP)
	var hud_point = game.hud.top_bar.get_global_rect().get_center()
	var depth = -game.camera.to_local(window.world).z
	var projected_world = game.camera.project_position(hud_point,depth)
	game.camera.global_position += window.world-projected_world
	var marker_under_ui = not game.room_marker_at(hud_point).is_empty()
	click(hud_point,MOUSE_BUTTON_RIGHT)
	var hud_protected = game.sim.to_save() == before_ui
	game.follow_member_id = ""
	game.camera_target = Vector3(building.pos.x,3.4+1.35,building.pos.y)
	game.close_goal_distance = 8.0
	game.close_goal_pitch = 0.6
	game.camera_goal_angle = 0.55
	game._update_camera(1.0)
	var ground_ok = false
	for offset in [Vector2.ZERO,Vector2(-1,-2),Vector2(0,2),Vector2(-1,4)]:
		var point = building.pos+offset
		if not game.sim.is_interior_walkable(building,point,1): continue
		var world = Vector3(point.x,3.4+0.48,point.y)
		if game.camera.is_position_behind(world): continue
		var screen = game.camera.unproject_position(world)
		if not Rect2(200,110,960,600).has_point(screen) or not game.room_marker_at(screen).is_empty(): continue
		click(screen,MOUSE_BUTTON_RIGHT)
		ground_ok = squad.order == "room_move" and squad.target_floor == 1 and squad.target.distance_to(point) < 0.03
		break
	check(marker_under_ui and hud_protected and ground_ok, "close-view markers neither steal HUD clicks nor replace ordinary floor movement")
