extends SceneTree
const Main=preload("res://scripts/main.gd")
var game
var output=""
func _initialize():call_deferred("run")
func capture(label):
	game.hud.refresh();game._update_camera(1);game._update_actors(0.01);game.overlay.queue_redraw()
	await create_timer(0.3).timeout;RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
	print("RENDER ",label)
func run():
	AudioServer.set_bus_mute(0,true)
	output=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	game=Main.new();game.review_mode=true;game.sound_enabled=false;game.save_root_override=output.path_join("isolated-saves")
	root.add_child(game);game.set_process(false);game.ambient.stop()
	for extent in [Vector2i(1280,800),Vector2i(1000,680)]:
		root.size=extent;var prefix="%dx%d-"%[extent.x,extent.y]
		game.restart_mission();game.selected_ids.clear();game.hud.notice_panel.hide();await capture(prefix+"01-unselected")
		game.select_squad("alpha");await capture(prefix+"02-single")
		game.set_command("garrison")
		var motion=InputEventMouseMotion.new();motion.position=game.camera.unproject_position(Vector3(47,1,64));motion.global_position=motion.position;root.push_input(motion,true)
		await capture(prefix+"03-targeting");game.command_mode=""
		game.sim.squads[0].members[3].hp=48.0;game.sim._update_totals(game.sim.squads[0]);game.focus_member("alpha_3",true);await capture(prefix+"04-injured")
		game.sim.issue_floor(["charlie"],"apartments",1)
		for i in range(700):game.sim.tick(0.1)
		game.select_squad("charlie");game.select_building("apartments");game.set_inspection_floor(1)
		await capture(prefix+"05-floor")
		game.camera_home();game.select_squad("alpha");game.sim.paused=true
		game.sim.issue(["alpha"],"move",Vector2(32,44));game.sim.issue_floor(["alpha"],"clinic",1,true);game.sim.issue(["alpha"],"retreat",Vector2.ZERO,"",true)
		game.hud.queue_open=true;await capture(prefix+"06-queue");game.hud.queue_open=false
		if game.save_store.list_operations().is_empty():
			game.save_store.create("action",game._snapshot());game.save_store.create("trial",game._snapshot())
		game.open_operation_menu();await capture(prefix+"07-menu")
		game.in_menu=false;game.operation_menu.close();game.hud.ui_root.show();game.hud.modal_open=false
	game.queue_free();await process_frame;quit()
