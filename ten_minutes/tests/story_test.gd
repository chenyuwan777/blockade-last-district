extends SceneTree
## Run with Godot --headless --path ten_minutes --script res://tests/story_test.gd.
## Interactions use the same E-key and dialogue handlers as a human player.
## Travel follows validated floor paths; time advances deterministically for the
## parents' routine, attention, pauses and the shoe animation.

const MAIN := preload("res://main.tscn")
const FRAME := 1.0 / 30.0

var game
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	game = MAIN.instantiate()
	root.add_child(game)
	game.set_process(false)
	await physics_frame
	await physics_frame
	check(game.state == "title", "application starts on the title screen")
	run_cases()
	game.audio.set_process(false)
	for voice in game.audio.get_children():
		voice.stop()
	# A dummy audio driver still releases its playback objects on the mix thread.
	await create_timer(0.55).timeout
	game.free()
	if failures.is_empty():
		print("PASS: ", suite_name())
		quit(0)
	else:
		for message in failures:
			printerr("FAIL: ", message)
		quit(1)


func suite_name() -> String:
	return "permission, stealth, both carried-phone choices, staged conflict/retry and courtyard shutter"


func run_cases() -> void:
	test_permission()
	test_stealth()
	test_phone()
	test_checkpoint()


func check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func advance(seconds: float) -> void:
	for step in ceili(seconds / FRAME):
		game._process(FRAME)


func travel_to(destination: Vector2) -> void:
	var path: Array[Vector2] = game.find_path(game.player, destination)
	if path.is_empty():
		check(false, "no walkable path to %s" % destination)
		return
	for next in path:
		var start: Vector2 = game.player
		var distance := start.distance_to(next)
		if distance > 0.37:
			check(false, "disconnected path from %s to %s" % [start, next])
			return
		var samples := maxi(1, ceili(distance / 0.04))
		for sample in range(1, samples + 1):
			var pos := start.lerp(next, float(sample) / samples)
			if not game.house.walk_allowed(pos):
				check(false, "walk through obstacle at %s en route to %s" % [pos, destination])
				return
		game.player = next
	check(game.player.distance_to(destination) < 0.66, "destination reachable: %s" % destination)


func press_interact() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_E
	press.pressed = true
	game._unhandled_key_input(press)


func interact_at(destination: Vector2, item: String) -> void:
	travel_to(destination)
	check(game.nearest_item() == item, "%s is actionable at %s" % [item, game.player])
	press_interact()


func reply(dialogue: String, id: String) -> void:
	check(game.state == "talk" and game.dialogue_id == dialogue, "expected dialogue: " + dialogue)
	check(game.answers.any(func(option): return option["id"] == id), "choice offered: " + id)
	game.on_choice(id)


func begin(phone_choice: String) -> void:
	game.show_title()
	game.on_choice("start")
	check(game.state == "play" and not game.demo, "interactive game starts")
	check(not game.camera_taken and not game.shoes_on and not game.phone_carried, "fresh inventory")
	check(game.keepsakes.device.visible, "phone begins on the dining table")
	interact_at(game.DESK, "camera")
	reply("camera", phone_choice)
	check(game.state == "play" and game.camera_taken, "camera can be collected")
	check(not game.phone_carried and game.quiet_phone and game.keepsakes.device.visible, "camera choice leaves the phone physically on the table")


func approach_phone() -> void:
	travel_to(game.PHONE_SPOT)
	game.lens.yaw = 0.0  # The phone lies north of the clear standing spot.


func collect_unseen_phone(answer: String) -> void:
	approach_phone()
	check(game.nearest_item() == "phone", "face the handset at arm's length to take it")
	press_interact()
	check(game.phone_request and not game.phone_carried, "E starts a reach, not an instant pickup")
	advance(1.7)
	reply("phone_read", answer)
	check(game.phone_carried and not game.keepsakes.device.visible, "reading the SMS removes the handset from the table")
	check(game.quiet_phone == (answer=="silent_phone"), "actual text-message choice sets ringer")


func wear_shoes() -> void:
	interact_at(game.SHOES, "shoes")
	check(game.retry_shoes and not game.shoes_on, "tying shoes takes time")
	advance(1.30)
	check(game.shoes_on and not game.retry_shoes, "finished tying shoes")


func finish_photo() -> void:
	interact_at(game.EXIT, "exit")
	check(game.state == "yard" and game.yard.visible, "door opens into the courtyard")
	press_interact()
	check(game.state == "end" and game.ending_kind == "photo", "shutter completes the photo ending")
	game.on_choice("continue")
	check(game.state == "title", "photo ending can return to the title")


func test_permission() -> void:
	begin("silent")
	interact_at(game.EXIT, "exit")
	check(game.state == "play" and not game.shoes_on, "door requires outdoor shoes")
	interact_at(game.MOM_SPOT, "mom")
	reply("mom", "honest")
	reply("dinner", "okay")
	check(game.promised_table and not game.set_table, "parent asks for help before the child goes")
	wear_shoes()
	check(game.promised_table and not game.set_table, "changing shoes does not cancel a table promise")
	interact_at(game.TABLE, "table")
	reply("permission", "okay")
	check(game.set_table and game.shoes_on, "setting the table grants permission and keeps the outdoor shoes on")
	finish_photo()


func test_stealth() -> void:
	begin("silent")
	wear_shoes()
	check(not game.promised_table and not game.set_table, "quiet exit is possible without negotiating")
	finish_photo()


func watch_from_hall() -> void:
	# Wait in the bedroom until Dad faces the hall, then stay in his line of sight.
	advance(maxf(0.0,8.1-game.clock))
	check(game.watching, "Dad looks up from TV")
	travel_to(game.SHOES)
	advance(1.2)


func test_phone() -> void:
	for id in ["pocket", "listen"]:
		begin("ring")
		collect_unseen_phone("keep_ring")
		travel_to(game.DESK)
		watch_from_hall()
		reply("phone_warn", id)
		check(game.seated_warning, "Dad remembers warning about the phone")
		if id == "listen":
			reply("broken", "go_on")
			check(game.phone_broken, "playing the voice message breaks the phone")
		else:
			check(not game.phone_broken, "putting the phone away keeps it intact")
		check(game.quiet_phone and game.state == "play", "phone interruption returns to play")
		wear_shoes()
		finish_photo()


func test_checkpoint() -> void:
	begin("silent")
	# An actual conversation before crossing the hall gives Dad a story to remember.
	interact_at(game.father, "dad")
	reply("dad", "excuse")
	check(game.told_dad and game.memories.knows("dad","garbage"), "Dad remembers the earlier excuse")
	check(not game.memories.knows("mom","garbage"), "Mom did not hear the same excuse")
	travel_to(game.DESK)
	watch_from_hall()
	check(game.state == "conflict" and game.ending_kind == "retry", "recognised excuse begins the two-parent scene")
	if game.state == "conflict":
		var dad_before: Vector2 = game.scene_positions["dad"]
		var mom_before: Vector2 = game.scene_positions["mom"]
		advance(1.5)
		check(game.state == "conflict" and game.shot_phase == 1, "Dad speaks during the walk to the doorway")
		check(dad_before.distance_to(game.scene_positions["dad"]) > 0.2 and mom_before.distance_to(game.scene_positions["mom"]) > 0.2, "both adults approach on their own paths")
		advance(2.0)
		check(game.state == "conflict" and game.shot_phase == 2, "Mom's line follows Dad's")
		advance(2.0)
		check(game.state == "conflict" and game.shot_phase == 3, "child's reaction precedes the result")
		advance(3.0)
	check(game.state == "end" and game.ending_kind == "retry", "joint scene reaches the checkpoint result")
	game.on_choice("continue")
	check(game.state == "play" and game.camera_taken, "retry restores the camera checkpoint")
	check(not game.told_dad and not game.shoes_on, "retry resets the excuse and shoes")
	wear_shoes()
	finish_photo()
