extends SceneTree

const City = preload("res://scripts/world_data.gd")
const Visuals = preload("res://scripts/city_visuals.gd")
var game
var failures := 0
var checks := 0

func _initialize():
	call_deferred("run")

func check(condition: bool, label: String):
	checks += 1
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error(label)

func run():
	root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate()
	# Never call save_game/load_game or access user:// from this suite.
	game.review_mode = true
	game.sound_enabled = false
	root.add_child(game)
	game.set_process(false)
	await process_frame
	await process_frame
	_test_casualty_follow()
	await _test_rebuild_and_restart()
	game.queue_free()
	await process_frame
	await process_frame
	print("Native lifecycle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_casualty_follow():
	game.selected_ids.assign(["alpha"])
	game.toggle_camera_mode()
	game._update_camera(1.0)
	var squad = game.sim.squads[0]
	check(game.camera_mode == "close" and game.follow_member_id == squad.members[0].id, "close view starts following the selected living soldier")
	squad.members[0].hp = 0.0
	game._update_camera(1.0)
	var replacement = squad.members[1]
	check(game.follow_member_id == replacement.id and game._followed_member() == replacement, "a followed casualty is replaced by a living member of the selected squad")
	var expected = Vector3(replacement.pos.x, replacement.elevation + 1.35, replacement.pos.y)
	check(game.camera_target.is_equal_approx(expected), "the replacement soldier's actual position drives the camera target")
	for member in squad.members:
		member.hp = 0.0
	game._update_camera(1.0)
	var stopped_target: Vector3 = game.camera_target
	check(game.follow_member_id == "" and game._followed_member().is_empty(), "losing the whole selected squad stops following")
	game.sim.squads[1].members[0].pos += Vector2(4, 0)
	game._update_camera(1.0)
	check(game.camera_target.is_equal_approx(stopped_target) and game.selected_ids == ["alpha"], "a destroyed squad leaves a stable camera instead of switching to an unrelated squad")

func _spawn_visible_effects() -> Array:
	game.sim.effects.append({"type":"shot", "from":Vector2(30,44), "to":Vector2(36,44), "life":0.1})
	game.sim.effects.append({"type":"grenade", "from":Vector2(30,44), "to":Vector2(36,44), "life":0.9})
	game._update_effects(0.0)
	var nodes: Array = []
	for effect in game.effect_meshes:
		nodes.append(effect.node)
	check(nodes.size() == 2 and nodes.all(func(node): return node.is_inside_tree()), "shot and blast fixtures create real attached effect meshes")
	return nodes

func _city_count() -> int:
	var count := 0
	for child in game.get_children():
		if child is Visuals:
			count += 1
	return count

func _geometry_matches(building: Dictionary) -> bool:
	if not game.city.building_roots.has(building.id):
		return false
	if game.city.floors[building.id].size() != building.floors or game.city.floor_shells[building.id].size() != building.floors:
		return false
	if not is_equal_approx(game.city.roofs[building.id].position.y, building.floors * City.FLOOR_HEIGHT + 0.35):
		return false
	# Check an actual rendered ground slab, not just the renderer's bookkeeping.
	var expected = Vector3(building.size.x - 0.2, 0.1, building.size.y - 0.2)
	for node in game.city.floors[building.id][0].get_children():
		if node is MeshInstance3D and node.mesh is BoxMesh and node.mesh.size.is_equal_approx(expected) and is_equal_approx(node.position.y, -0.05):
			return true
	return false

func _test_rebuild_and_restart():
	# Restore an in-memory older map shape without touching a disk save.
	var saved = game.sim.to_save()
	var legacy = saved.buildings[2]
	legacy.size = Vector2(18, 18)
	legacy.floors = 3
	legacy.slots.clear()
	for side in [1.0, -1.0]:
		for x in [-6.0, -2.0, 2.0, 6.0]:
			legacy.slots.append(legacy.pos + Vector2(x, side * 8.35))
	check(game.sim.from_save(saved), "the simulation accepts a valid saved city with its previous building dimensions")
	var initial_city = game.city
	var effects = _spawn_visible_effects()
	game._rebuild_city()
	check(game.city != initial_city and initial_city.get_parent() == null and _city_count() == 1, "rebuilding detaches the previous city and attaches exactly one replacement")
	check(_geometry_matches(legacy), "the rebuilt rendered slab, floors, shells and roof match the restored 18-by-18 three-floor building")
	check(game.effect_meshes.is_empty(), "rebuilding immediately clears the effect registry")
	await process_frame
	check(not is_instance_valid(initial_city) and effects.all(func(node): return not is_instance_valid(node)), "the old city and its shot/blast meshes are actually freed after rebuilding")
	game._update_effects(0.0)
	check(game.effect_meshes.is_empty(), "already consumed simulation effects do not reappear after rebuilding")
	game.selected_building = "apartments"
	game.inspection_floor = 2
	game.inspect_interior = true
	game.command_mode = "grenade"
	game.camera_mode = "close"
	game.follow_member_id = "alpha_0"
	# Clear consumed fixture events before producing the restart effects.
	game.sim.effects.clear()
	effects = _spawn_visible_effects()
	var legacy_city = game.city
	var old_actors: Array = game.soldiers.values()
	game.restart_mission()
	check(game.sim.phase == "preparation" and is_zero_approx(game.sim.time), "restart resets the real mission to preparation")
	var all_geometry_matches := true
	for canonical in City.create_buildings():
		var actual = game.sim.building_by_id(canonical.id)
		all_geometry_matches = all_geometry_matches and actual.size == canonical.size and actual.floors == canonical.floors and _geometry_matches(canonical)
	check(all_geometry_matches, "restart rebuilds every rendered footprint and floor count from the current City data")
	check(game.city != legacy_city and legacy_city.get_parent() == null and _city_count() == 1, "restart removes the old map rather than retaining overlapping scene geometry")
	check(game.camera_mode == "tactical" and game.follow_member_id == "" and game.inspection_floor == 0 and not game.inspect_interior and game.selected_building == "", "restart resets follow mode and all building inspection state")
	check(game.command_mode == "" and game.selected_ids == ["alpha"], "restart cancels pending commands and restores the initial selection")
	check(game.effect_meshes.is_empty() and game.sim.effects.is_empty(), "restart clears both scene effects and simulation events")
	await process_frame
	check(not is_instance_valid(legacy_city) and effects.all(func(node): return not is_instance_valid(node)), "restart frees old geometry and visual effects after the scene frame")
	check(old_actors.all(func(node): return not is_instance_valid(node)), "restart releases the previous soldier visuals")
	game._update_actors(0.01)
	game._update_camera(1.0)
	game._update_effects(0.0)
	check(game.soldiers.size() == 16 and game.soldiers.values().all(func(node): return node.is_inside_tree()), "the next update recreates exactly sixteen current soldier actors")
	check(game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(game.camera.fov,32.0) and game.effect_meshes.is_empty() and _city_count() == 1, "the restarted frame remains tactical with one clean city and no stale effects")
