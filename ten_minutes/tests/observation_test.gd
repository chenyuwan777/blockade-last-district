extends "res://tests/story_test.gd"
## Actual tabletop hand contact, parents' sight lines, and independently remembered conversations.

func suite_name() -> String:
	return "physical handset, look and reach, independent witnesses, door dwell and permission reminders"


func run_cases() -> void:
	test_unseen_contact()
	test_witness("dad", 11.0, "leave_phone")
	test_witness("mom", 17.25, "explain_phone")
	test_wall_occlusion()
	test_slippers_before_camera()
	test_permission_at_door()
	test_watch_with_dad()


func fresh() -> void:
	game.show_title()
	game.on_choice("start")
	check(game.state=="play" and not game.camera_taken, "fresh play before collecting the camera")
	check(game.keepsakes.device.is_visible_in_tree(), "the phone is visible on the dining table")
	check(game.keepsakes.device.global_position.distance_to(game.keepsakes.PHONE)<0.01, "the prop is at its actual tabletop location")


func until_dialogue(limit: float) -> void:
	for i in ceili(limit/FRAME):
		if game.state!="play": return
		game._process(FRAME)


func test_unseen_contact() -> void:
	begin("ring")
	approach_phone()
	var target: Vector3 = game.keepsakes.PHONE
	game.lens.yaw = PI
	advance(0.7)
	check(game.nearest_item()!="phone", "turning away removes the handset prompt")
	press_interact()
	advance(0.4)
	check(game.state=="play" and not game.phone_carried and not game.phone_request, "E cannot pick up the handset behind the player")
	game.lens.yaw = 0.0
	check(not game.parent_sees("mom",target) and not game.parent_sees("dad",target), "both parents face elsewhere at the start")
	advance(1.25)
	check(game.state=="play" and not game.phone_request and not game.phone_carried, "watching an unobserved handset does not read it")
	check(game.reach_amount>0.8 and game.kid.get_hand_position().distance_to(target)<0.235, "the animated hand reaches the handset in world space")
	check(game.keepsakes.device.visible, "the handset stays on the table as the hand hovers")
	press_interact()
	advance(0.20)
	check(game.state=="play" and game.contact_time>0.0, "actual contact must persist before the message appears")
	game.lens.yaw = PI
	advance(0.45)
	check(game.state=="play" and not game.phone_request and game.contact_time==0, "turning away interrupts an unfinished pickup")
	game.lens.yaw = 0
	# Re-enter the stance while both parents are still facing away.
	check(game.nearest_item()=="phone", "returning to the handset offers E again")
	press_interact()
	until_dialogue(1.9)
	reply("phone_read","silent_phone")
	check(game.phone_carried and game.quiet_phone and not game.keepsakes.device.visible, "unseen contact and E collect the silenced phone")
	check(not game.memories.knows("mom","saw_hand") and not game.memories.knows("dad","saw_hand"), "no off-screen knowledge is granted")


func test_witness(observer: String, at_time: float, answer: String) -> void:
	begin("ring")
	# Stay in the bedroom until one parent has a clear sight line to the table.
	advance(at_time)
	approach_phone()
	var target: Vector3 = game.keepsakes.PHONE + Vector3.UP*0.035
	var other := "mom" if observer=="dad" else "dad"
	check(game.parent_sees(observer,target) and not game.parent_sees(other,target), observer+" alone can see the phone at this stage of the routine")
	game.lens.yaw = PI
	advance(0.35)
	check(game.state=="play" and game.reach_amount<0.05, "standing nearby with one's back to the phone causes no warning")
	game.lens.yaw = 0
	until_dialogue(1.75)  # No E. Body + hand + witness are enough here.
	check(game.state=="talk" and game.dialogue_id=="phone_reach" and game.witness_speaker==observer, "the observer notices an unprompted reach: "+observer)
	check(game.kid.get_hand_position().distance_to(game.keepsakes.PHONE)<0.235, "a witness reacts to the animated hand near the handset")
	check(game.memories.knows(observer,"saw_hand") and not game.memories.knows(other,"saw_hand"), "saw-hand memory belongs only to "+observer)
	check(game.keepsakes.device.visible and not game.phone_carried, "witness interrupts before acquisition")
	reply("phone_reach",answer)
	if answer=="leave_phone":
		check(game.memories.knows(observer,"left_phone") and not game.memories.knows(other,"left_phone"), "only the witness remembers putting it back")
		check(not game.phone_carried and game.keepsakes.device.visible, "pulling the hand back leaves the phone on the table")
	else:
		check(game.memories.knows(observer,"waiting_friend") and not game.memories.knows(other,"waiting_friend"), "only the person told about the friend knows")
		check(game.phone_carried and not game.keepsakes.device.visible, "the explanatory answer permits taking the phone")


func test_wall_occlusion() -> void:
	fresh()
	# Control eye position and facing to isolate the wall from the viewing cone.
	game.father = Vector2(-3.45,-1.0)
	game.father_facing = Vector2.RIGHT
	check(not game.parent_sees("dad",Vector3(-1.4,1.26,-1.0)), "the bedroom partition hides a hand in Dad's viewing direction")
	game.father = Vector2(-3.45,0.9)
	check(game.parent_sees("dad",Vector3(-1.4,1.26,0.9)), "the same direction is visible through the open doorway")


func test_slippers_before_camera() -> void:
	fresh()
	travel_to(game.EXIT)
	advance(1.2)
	check(game.state=="play" and game.memories.noticed.is_empty(), "lingering at the exit out of sight creates no memory")
	travel_to(game.START)
	advance(4.3-game.clock)
	travel_to(game.EXIT)
	advance(0.25)
	check(game.state=="play", "one quick glimpse at the child in slippers is insufficient")
	travel_to(game.START)
	advance(0.3)
	travel_to(game.EXIT)
	advance(0.30)
	check(game.state=="play", "separated glimpses do not accumulate")
	until_dialogue(0.6)
	check(game.witness_speaker=="mom" and not game.camera_taken, "Mom notices the pre-camera doorstep visit")
	reply("door_before","friend")
	check(game.memories.knows("mom","waiting_friend") and not game.memories.knows("dad","waiting_friend"), "the unwitnessed parent does not know why the child was at the door")


func test_permission_at_door() -> void:
	begin("silent")
	interact_at(game.MOM_SPOT,"mom")
	reply("mom","honest")
	reply("dinner","okay")
	travel_to(game.START)
	advance(4.3)
	travel_to(game.EXIT)
	until_dialogue(1.0)
	reply("door_check","return")
	check(game.promised_table and not game.set_table and not game.shoes_on, "reminder returns the child to the unfinished table errand")
	interact_at(game.TABLE,"table")
	reply("permission","okay")
	wear_shoes()
	travel_to(game.EXIT)
	advance(0.65)
	check(game.state=="play" and game.memories.noticed.has("mom/door/allowed"), "Mom recognises the permitted departure")
	finish_photo()

func test_watch_with_dad() -> void:
	fresh()
	travel_to(Vector2(-0.38,-2.03))
	var screen:=Vector2(-0.56,-3.79)
	var look: Vector2=(screen-game.player).normalized()
	game.lens.yaw=atan2(look.x,-look.y)+PI
	advance(1.3)
	check(game.state=="play","standing near the TV while looking away does not interrupt play")
	game.lens.yaw=atan2(look.x,-look.y)
	until_dialogue(1.45)
	reply("match","tell")
	check(game.memories.knows("dad","waiting_friend") and not game.memories.knows("mom","waiting_friend"),"a quiet moment with Dad can explain the friend's invitation")
