extends SceneTree
const GroundRoute=preload("res://scripts/ground_route.gd")
var game
var checks=0
var failures=0

func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if ok:print("PASS: ",label)
	else:failures+=1;push_error(label)

func run():
	if AudioServer.get_driver_name()!="Dummy":
		push_error("Camera review requires --audio-driver Dummy");quit(1);return
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,800)
	game=load("res://main.tscn").instantiate()
	game.review_mode=true;game.sound_enabled=false
	root.add_child(game);game.set_process(false)
	await process_frame
	await process_frame
	game.sim.paused=true
	game.select_squad("alpha")
	game.focused_member_id="alpha_2"
	game.command_mode="garrison"
	var before=game.sim.to_save()
	game.toggle_camera_mode()
	var max_fov_step=0.0
	var max_scale_step=1.0
	var last_fov=game.camera.fov
	var last_scale=0.0
	for frame in range(64):
		game._update_camera(1.0/60.0)
		max_fov_step=maxf(max_fov_step,absf(game.camera.fov-last_fov));last_fov=game.camera.fov
		var foot=Vector3(game.camera_center.x,game.camera_center.y,game.camera_center.z)
		var scale=game.camera.unproject_position(foot+Vector3(0,1.7,0)).distance_to(game.camera.unproject_position(foot))
		if last_scale>0:max_scale_step=maxf(max_scale_step,maxf(scale/last_scale,last_scale/scale))
		last_scale=scale
	check(game.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(game.camera.fov,56),"camera reaches the close lens without a projection swap")
	check(max_fov_step<1.0 and max_scale_step<1.22,"60 Hz view transition has bounded lens and subject-scale changes")
	check(game.follow_member_id=="alpha_2" and game.command_mode=="garrison","close camera keeps the chosen person and pending command")
	game.toggle_camera_mode()
	game._update_camera(1.0)
	game.toggle_camera_mode()
	game._update_camera(1.0)
	check(game.follow_member_id=="alpha_2","round-trip view switching keeps the same personnel-row focus")
	var old_target=game.camera_target
	var pan=InputEventPanGesture.new();pan.delta=Vector2(1.8,0.4)
	game._unhandled_input(pan)
	check(game.camera_target!=old_target and game.follow_member_id=="","two-finger pan moves the camera and releases follow")
	var angle=game.camera_goal_angle
	pan.shift_pressed=true;game._unhandled_input(pan)
	check(game.camera_goal_angle!=angle,"Shift plus two-finger pan orbits")
	var distance=game.close_goal_distance
	var pinch=InputEventMagnifyGesture.new();pinch.factor=1.2
	game._unhandled_input(pinch)
	check(game.close_goal_distance<distance,"pinch-to-zoom works in close view")
	pinch.factor=0;distance=game.close_goal_distance;game._unhandled_input(pinch)
	check(game.close_goal_distance==distance,"invalid gesture factors cannot corrupt zoom")
	var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.alt_pressed=true;press.position=Vector2(640,400)
	game._unhandled_input(press)
	var motion=InputEventMouseMotion.new();motion.relative=Vector2(20,-8);motion.position=Vector2(660,392)
	angle=game.camera_goal_angle;game._unhandled_input(motion)
	press.pressed=false;game._unhandled_input(press)
	check(game.camera_goal_angle!=angle and not game.orbit_drag and not game.dragging,"Option plus drag orbits without starting box selection")
	press.pressed=true;game._unhandled_input(press)
	press.pressed=false;press.position=game.hud.top_bar.get_global_rect().get_center()
	root.push_input(press,true)
	check(not game.orbit_drag and not game.dragging,"releasing an orbit over the HUD cannot leave a stuck drag")
	check(game.sim.to_save()==before and game.command_mode=="garrison","all camera gestures preserve the battle and pending order")
	game.camera_home();game._update_camera(1.0)
	var zoom=game.camera_goal_size
	pinch.factor=1.2;game._unhandled_input(pinch)
	check(game.camera_goal_size<zoom,"pinch also zooms the tactical view")
	game.hud.show_help();old_target=game.camera_target;game._unhandled_input(pan)
	check(game.camera_target==old_target,"help modal consumes camera gestures")
	game.hud.hide_help()
	game.sim.issue(["alpha"],"move",Vector2(31,44))
	game.overlay._process(0.2)
	var renderer=game.overlay.ground_route
	check(renderer.footprint_count>4 and renderer.footprint_count<=192,"active route produces bounded real 3D boot prints")
	check(is_equal_approx(game.overlay._route_point(Vector2(32,44),0).y,-.006) and is_equal_approx(game.overlay._route_point(Vector2(3,23),0).y,.166),"street and sidewalk traces sit on their physical surfaces")
	check(not renderer.multimesh.mesh.surface_get_material(0).no_depth_test,"footprints use the same depth occlusion as buildings")
	var samples=GroundRoute.sample_steps([Vector3(0,.53,0),Vector3(0,3.93,6)])
	check(samples.size()>3 and samples.back().origin.y>3.0,"stair footprints follow actual navigation elevations")
	check(samples[0].origin.x*samples[1].origin.x<0,"left and right soles alternate along the route")
	var apartment=game.sim.building_by_id("apartments")
	var inside=Vector3(apartment.pos.x,3.93,apartment.pos.y)
	check(not renderer._floor_is_visible(inside),"closed interiors never expose a planned route through the roof")
	game.inspect_interior=true;game.selected_building="apartments";game.inspection_floor=1
	check(renderer._floor_is_visible(inside) and not renderer._floor_is_visible(inside-Vector3(0,3.4,0)),"cutaway routes belong to the inspected storey")
	game.toggle_camera_mode();game.overlay._process(0.2)
	check(not renderer.visible,"close observation hides planning traces")
	game.queue_free();await process_frame
	print("Camera and ground routes: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
