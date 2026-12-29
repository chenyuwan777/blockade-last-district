extends "res://tests/story_test.gd"

func suite_name() -> String:
	return "shoe-first exploration, private promises, independent parent responses and both playable replays"

func run_cases() -> void:
	test_shoes_first()
	test_private_departure()
	test_unknown_witness()
	test_known_witness()
	test_phone_to_door_memory()
	test_door_to_phone_memory()
	test_yield_to_walking_parent()
	for conflict in [false,true]:
		test_replay(conflict)

func promise_to_mom() -> void:
	interact_at(game.MOM_SPOT,"mom")
	reply("mom","honest")
	reply("dinner","okay")
	check(game.memories.knows("mom","table_promise"),"Mom heard the promise")
	check(not game.memories.knows("dad","table_promise"),"Dad did not acquire a promise through the kitchen wall")

func shutter_required() -> void:
	check(game.state=="yard" and game.yard.visible,"reaching the courtyard frames the friends")
	advance(0.5)
	check(game.state=="yard","the photo waits for a human action")
	press_interact()
	check(game.state=="end" and game.ending_kind=="photo","E releases the shutter")

func test_shoes_first() -> void:
	game.show_title()
	game.on_choice("start")
	wear_shoes()
	check(not game.camera_taken,"outdoor shoes can be put on before picking up the camera")
	interact_at(game.EXIT,"exit")
	check(game.state=="play" and not game.yard.visible,"cannot leave the apartment without the camera")
	interact_at(game.DESK,"camera")
	reply("camera","silent")
	check(game.shoes_on,"retrieving the camera does not reset shoes")
	finish_photo()

func test_private_departure() -> void:
	begin("silent")
	promise_to_mom()
	wear_shoes()
	interact_at(game.EXIT,"exit")
	check(game.witness_speaker=="" and game.hud.talk_name.text.contains("玄关"),"neither parent speaks when the door is out of view")
	reply("door_check","return")
	check(game.state=="play" and game.promised_table and not game.set_table,"choosing to return keeps the errand open")
	interact_at(game.EXIT,"exit")
	reply("door_check","leave_first")
	check(not game.set_table,"a private decision does not magically set the table")
	shutter_required()

func test_unknown_witness() -> void:
	begin("silent")
	promise_to_mom()
	wear_shoes()
	travel_to(game.START)
	# On his second circuit Dad faces the entrance while Mom returns to the stove.
	advance(26.5-game.clock)
	interact_at(game.EXIT,"exit")
	check(game.witness_speaker=="dad" and not game.memories.knows("dad","table_promise"),"Dad observes the doorway without knowing Mom's agreement")
	check(not game.hud.talk_line.text.contains("碗") and not game.hud.talk_line.text.contains("小满"),"an uninformed parent asks what is happening")
	reply("door_check","leave_first")
	check(game.memories.knows("dad","waiting_friend"),"the explanation reaches only the parent at the door")
	shutter_required()

func test_known_witness() -> void:
	begin("silent")
	promise_to_mom()
	wear_shoes()
	travel_to(game.START)
	advance(4.4-game.clock)
	travel_to(game.EXIT)
	advance(0.60)
	check(game.witness_speaker=="mom" and game.hud.talk_line.text.contains("刚才应下"),"Mom remembers her own table promise after seeing the player linger")
	reply("door_check","leave_first")
	shutter_required()

func test_phone_to_door_memory() -> void:
	begin("ring")
	travel_to(game.START)
	advance(11.0-game.clock)
	approach_phone()
	advance(1.0)
	reply("phone_reach","explain_phone")
	check(game.memories.knows("dad","waiting_friend"),"Dad learned about Xiaoman during the reach")
	interact_at(game.father,"dad")
	check(game.hud.talk_line.text.contains("小满"),"the later conversation acknowledges what Dad actually heard")
	reply("dad","explain")
	reply("dinner","okay")
	check(game.memories.knows("dad","table_promise") and not game.memories.knows("mom","table_promise"),"an agreement made with Dad stays with Dad")

func test_door_to_phone_memory() -> void:
	game.show_title()
	game.on_choice("start")
	advance(4.4)
	travel_to(game.EXIT)
	advance(0.65)
	reply("door_before","friend")
	travel_to(game.START)
	advance(17.25-game.clock)
	approach_phone()
	advance(1.0)
	check(game.witness_speaker=="mom" and game.hud.talk_line.text.contains("小满"),"Mom remembers what the child told her at the door when the hand reaches for the phone")
	reply("phone_reach","explain_phone")
	check(not game.memories.knows("dad","waiting_friend"),"Dad did not hear either conversation")
	interact_at(game.DESK,"camera")
	reply("camera","silent")
	check(game.phone_carried and not game.quiet_phone,"the earlier physical phone choice survives the camera pickup")

func test_yield_to_walking_parent() -> void:
	begin("silent")
	travel_to(Vector2(0.6,0.42))
	var closest:=INF
	for i in 270:
		game._process(FRAME)
		closest=minf(closest,game.player.distance_to(game.father))
	check(game.state=="play" and closest>=0.479,"a stationary child moves aside as Dad walks from the sofa (minimum %.3f m)" % closest)

func test_replay(conflict: bool) -> void:
	game.show_title()
	game.on_choice("memory_demo" if conflict else "demo")
	var closest:=INF
	for i in 4500:
		game._process(FRAME)
		if game.state=="play": closest=minf(closest,minf(game.player.distance_to(game.mother),game.player.distance_to(game.father)))
		if game.state=="end": break
	var expected := "retry" if conflict else "photo"
	check(game.state=="end" and game.ending_kind==expected,"replay has a complete %s ending (state %s, dialogue %s)" % [expected,game.state,game.dialogue_id])
	check(closest>=0.479,"a walking child keeps clearance from both parents during the %s replay (minimum %.3f m)" % [expected,closest])
