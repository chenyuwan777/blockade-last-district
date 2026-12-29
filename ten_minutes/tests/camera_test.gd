extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(result: bool, description: String) -> void:
	if not result: failures.append(description)

func run() -> void:
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await physics_frame
	await physics_frame
	var lens = game.lens
	lens.yaw=0
	lens.rotate_mouse(Vector2(100,0))
	check(lens.forward_xz().x>0,"mouse right should turn right")
	lens.rotate_mouse(Vector2(0,-10000))
	check(lens.pitch<deg_to_rad(50),"mouse pitch is limited")
	lens.pitch=deg_to_rad(-7.0)
	lens.yaw=PI/2
	check(lens.camera_relative(Vector2.UP).distance_to(Vector2.RIGHT)<0.001,"forward follows view")
	check(lens.camera_relative(Vector2.RIGHT).distance_to(Vector2.DOWN)<0.001,"strafe stays perpendicular")
	check(not game.clear_view(Vector3(-3.45,1.23,-1.0),Vector3(-1.4,1.23,-1.0)),"solid bedroom wall blocks the hall")
	check(game.clear_view(Vector3(-3.45,1.23,0.9),Vector3(-1.4,1.23,0.9)),"open bedroom doorway allows sight")
	check(not game.clear_view(Vector3(5.85,1.23,-1.07),Vector3(5.85,1.23,-2.2)),"sealed kitchen divider blocks view")
	lens.follow(Vector3(-1.99,0,-1.0),1,true)
	check(lens.position.x>-2.4 and lens.reach<0.65,"trailing camera retracts against bedroom wall")
	lens.follow(Vector3(-1.9,0,0.9),1,true)
	check(lens.reach>1.40,"camera extends through clear doorway")
	var anchor:=Vector3(-1.99,1.23,-1.0)
	for i in 60:
		lens.yaw=TAU*i/60.0
		lens.follow(anchor-Vector3.UP*1.23,0.02,true)
		check(game.clear_view(anchor,lens.position),"orbit crossed a wall at sample %d" % i)
	check(game.kid.visible,"avatar stays on screen in exploration")
	for channel in game.audio.get_children(): channel.stop()
	await create_timer(0.55).timeout
	game.free()
	if failures.is_empty():
		print("PASS: camera-relative movement, mouse look, walls, doorways, 60 orbit sweeps")
		quit(0)
	else:
		for issue in failures: printerr("FAIL: ",issue)
		quit(1)
