extends SceneTree
const Main=preload("res://scripts/main.gd")
var checks=0
var failures=0
var game
func _initialize():call_deferred("run")
func check(value,label):
	checks+=1
	if value:print("PASS: ",label)
	else:failures+=1;push_error(label)
func settle():
	game.hud.refresh();await process_frame;await process_frame
func click(control):
	var at=control.get_global_rect().get_center()
	for pressed in [true,false]:
		var e=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;root.push_input(e,true)
func run():
	check(DisplayServer.get_name()=="headless" and AudioServer.get_driver_name()=="Dummy","integration test is windowless and cannot output hardware audio")
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1000,680)
	game=Main.new();game.review_mode=true;game.sound_enabled=false;root.add_child(game);game.set_process(false)
	var patient=game.sim.squads[0].members[3];patient.hp=40
	game.sim.squads[2].members[0].pos=patient.pos+Vector2(1,0)
	game.sim._update_totals(game.sim.squads[0]);game.select_squad("alpha");await settle()
	check(game.hud.personnel_group.visible and game.hud.member_widgets[0].aid.visible and not game.hud.member_widgets[0].aid.disabled,"one squad selection exposes the named casualty's actionable medical request")
	click(game.hud.member_widgets[0].aid);await settle()
	check(game.sim.squads[2].order=="aid" and game.sim.squads[2].medical_job.patient_id==patient.id,"actual casualty-row click dispatches the medical squad to this person")
	for i in range(20):
		game.sim.tick(.05)
		if game.sim.squads[2].medical_job.stage=="treat":break
	var provider=game.sim.member_by_id(game.sim.squads[2].medical_job.provider_id)
	for i in range(12):game.sim.tick(.05);game._update_actors(.05)
	await settle()
	var actor=game.soldiers[provider.id]
	check(actor.current_clip=="Duck" and actor.treatment_kit.visible and actor.stowed_rifle.visible and not actor.weapon.visible,"actual medic rig kneels beside deployed bandages and slings its rifle")
	check(game.soldiers[patient.id].face_detail.pain>0.2,"receiving treatment maintains an actual pain expression")
	check("接受救治" in game.hud.member_widgets[0].detail.text,"casualty panel follows the real in-progress treatment")
	game.sim.paused=true
	var snapshot=game.sim.to_save()
	for i in range(20):game._process(.05)
	check(game.sim.to_save()==snapshot,"tactical pause freezes escort and medical simulation through the real controller")
	game.sim.paused=false
	for i in range(80):game.sim.tick(.05);game._update_actors(.05)
	await settle()
	check(patient.hp==90 and game.sim.squads[2].medkits==2,"UI-issued treatment restores named health and consumes exactly one provider kit")
	check(not actor.treatment_kit.visible and not actor.stowed_rifle.visible and actor.weapon.visible,"finished care clears deployed kit and returns to normal weapon pose")
	game.sim=load("res://scripts/simulation.gd").new();load("res://scripts/escort_scenario.gd").setup(game.sim)
	game.hud.simulation=game.sim;await settle()
	click(game.hud.task_toggle);await settle()
	check("诊所" in game.hud.mission_detail.text and "90 秒" in game.hud.evacuation_label.text,"escort brief identifies the real route and pickup time")
	check(game.hud.objective_buttons.clinic.visible and not game.hud.objective_buttons.power.visible and not game.hud.objective_buttons.apartments.visible,"escort objectives expose its clinic instead of unrelated full-action tasks")
	click(game.hud.objective_buttons.clinic);await settle()
	check(game.selected_building=="clinic","escort clinic objective focuses the actual clinic")
	game.queue_free();await process_frame
	print("Native escort UI: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
