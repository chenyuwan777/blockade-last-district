extends SceneTree

# Render the real game scene for visual review without loading or saving player progress.
const Main = preload("res://scripts/main.gd")
var game
var output_path = ""

func _init():
	var args = OS.get_cmdline_user_args()
	output_path = args[0] if not args.is_empty() else "/tmp/blockade-render"
	call_deferred("_run")

func _run():
	AudioServer.set_bus_mute(0,true)
	DirAccess.make_dir_recursive_absolute(output_path)
	root.size = Vector2i(1440, 900)
	game = Main.new()
	game.review_mode = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_unhandled_input(false)
	game.ambient.stop()
	game.sim.paused = true
	await create_timer(1.5).timeout
	await _capture("01-city")
	print("RENDER: city captured, positioning squads")
	game.sim.issue_floor(["alpha"], "apartments", 1)
	game.sim.issue(["bravo"], "garrison", Vector2.ZERO, "warehouse")
	game.sim.issue(["charlie"], "garrison", Vector2.ZERO, "clinic")
	game.sim.issue(["delta"], "repair", Vector2.ZERO, "power")
	for _i in range(650):
		game.sim.tick(0.1)
	print("RENDER: garrison complete")
	game.select_building("apartments")
	game.set_inspection_floor(1)
	game.selected_ids.assign(["alpha"])
	game.camera_goal_size = 29
	game._update_camera(1)
	game._update_actors(0.1)
	game.hud.refresh()
	game.overlay.queue_redraw()
	await create_timer(0.8).timeout
	for marker in game.room_markers():
		if marker.id=="up":
			var motion=InputEventMouseMotion.new()
			motion.position=game.camera.unproject_position(marker.world)
			motion.global_position=motion.position
			root.push_input(motion,true)
	await _capture("02-upper-floor")
	print("RENDER: interior captured, advancing combat")
	game.sim.start()
	for _i in range(160):
		game.sim.tick(0.1)
	game.selected_building = ""
	game.inspect_interior = false
	game.camera_home()
	game.camera_target = Vector3(32, 0, 22)
	game.camera_goal_size = 45
	game._update_camera(1)
	game._update_actors(0.1)
	game.hud.refresh()
	game.overlay.queue_redraw()
	await create_timer(0.8).timeout
	await _capture("03-combat")
	game.restart_mission()
	await process_frame
	game.sim.issue(["alpha"],"move",Vector2(32,15))
	for _i in range(160): game.sim.tick(0.1)
	game.sim.start()
	for _i in range(65): game.sim.tick(0.1)
	game.selected_ids.assign(["alpha"])
	game.toggle_camera_mode()
	game.camera_goal_angle=0.3
	game.close_goal_distance=5.4
	game.close_goal_pitch=0.13
	for _i in range(90):
		game.sim.tick(1.0/60)
		game._update_camera(1.0/60)
		game._update_actors(1.0/60)
		game._update_effects(1.0/60)
		await process_frame
	game.hud.refresh()
	game.overlay.queue_redraw()
	await _capture("04-close-combat")
	# Back view uses the same actor/kit as live play, not a promotional model.
	game.sim.paused=true
	game.camera_goal_angle=game.sim.squads[0].members[0].heading+PI+0.55
	game.close_goal_distance=2.6
	game.close_goal_pitch=0.12
	game._update_camera(1)
	game._update_actors(0.1)
	await _capture("05-field-equipment")
	game.restart_mission()
	await process_frame
	game.sim.issue_floor(["alpha"],"market",0)
	for _i in range(650):game.sim.tick(0.1)
	game.select_building("market")
	game.inspect_interior=true
	game.camera_goal_size=24
	game.camera_goal_angle=-0.4
	game._update_camera(1)
	game._update_actors(0.1)
	game.hud.refresh()
	await create_timer(0.9).timeout
	await _capture("06-restaurant")
	var item=game.sim.City.floor_layout(game.sim.building_by_id("market"),0).furniture[6]
	game.sim.issue_interaction(["alpha"],item.id)
	for _i in range(1200):
		game.sim.tick(0.05)
		if game.sim.squads[0].members[0].interacting:break
	game.toggle_camera_mode()
	game.camera_goal_angle=0.4
	game.close_goal_distance=4.7
	game.close_goal_pitch=0.40
	for _i in range(65):
		game.sim.tick(1.0/60)
		game._update_camera(1.0/60)
		game._update_actors(1.0/60)
		await process_frame
	game.hud.refresh()
	await _capture("07-object-search")
	game.camera_home()
	game.sim.issue_floor(["bravo"],"laundry",0)
	for _i in range(650):game.sim.tick(0.1)
	game.select_squad("bravo")
	game.select_building("laundry")
	game.inspect_interior=true
	game.camera_goal_size=17
	game.camera_goal_angle=0.35
	game._update_camera(1)
	game._update_actors(0.1)
	game.hud.refresh()
	await create_timer(0.9).timeout
	await _capture("08-laundry")
	game.restart_mission()
	await process_frame
	game.sim.start()
	for _i in range(65):game.sim.tick(0.1)
	var citizen=game.sim.civilians[0]
	var infected=game.sim.enemies[0]
	citizen.pos=Vector2(32,10);citizen.path=[];citizen.state="walking";citizen.timer=3
	infected.pos=citizen.pos+Vector2(0,-0.7);infected.path=[];infected.repath=0;infected.cooldown=0;infected.target_member="";infected.last_goal=Vector2(-100,-100)
	game.camera_mode="close"
	game.follow_member_id=""
	game.camera_target=Vector3(32,1.3,10)
	game.camera_goal_angle=0.8
	game.close_goal_distance=4.5
	game.close_goal_pitch=0.1
	for _i in range(22):
		game.sim.tick(1.0/60)
		game._update_camera(1.0/60)
		game._update_actors(1.0/60)
		await process_frame
	game.selected_ids.clear()
	game.hud.refresh()
	await _capture("09-street-attack")
	print("RENDER PASS: %d soldiers, %d visible infected; captures: %s" % [game.soldiers.size(), game.infected.size(), output_path])
	print("DRAW CALLS: ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," PRIMITIVES: ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	game.queue_free()
	await process_frame
	quit()

func _capture(label: String):
	await process_frame
	RenderingServer.force_draw(false)
	var frame = root.get_texture().get_image()
	var result = frame.save_png(output_path.path_join(label + ".png"))
	print("FRAME ",label," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," cpu_ms=",Performance.get_monitor(Performance.TIME_PROCESS)*1000)
	if result != OK:
		push_error("Unable to write render capture: " + label)
		quit(1)
