extends SceneTree
const Store=preload("res://scripts/operation_store.gd")
const Sim=preload("res://scripts/simulation.gd")
const Main=preload("res://scripts/main.gd")
var failures=0
var checks=0
var base=""
func _initialize():call_deferred("run")
func check(value,label):
	checks+=1
	if not value:failures+=1;push_error(label)
	else:print("PASS: ",label)
func payload(sim):return {"sim":sim.to_save(),"camera":Vector3(48,0,44),"zoom":66.0,"angle":0.55}
func run():
	AudioServer.set_bus_mute(0,true)
	base=ProjectSettings.globalize_path("res://../artifacts/v08/storage-tests-"+str(Time.get_ticks_usec()))
	var store=Store.new();store.root_path=base;store.legacy_paths=[]
	var sim=Sim.new()
	check(store.list_operations().is_empty() and not DirAccess.dir_exists_absolute(base),"listing an empty menu does not create or write saves")
	var action=store.create("action",payload(sim));check(action.ok,"a new action publishes a valid generation")
	var action_id=action.data.operation_id
	var original_hash=FileAccess.get_sha256(action.path)
	var trial=store.create("trial",payload(sim));var trial_id=trial.data.operation_id
	check(trial.ok and trial_id!=action_id and FileAccess.get_sha256(action.path)==original_hash,"trial is a separate operation and leaves the action untouched")
	sim.issue_floor(["alpha"],"apartments",1)
	for i in range(1000):
		sim.tick(0.1)
		if sim.squads[0].order=="hold":break
	sim.squads[0].members[3].hp-=30.0;sim._update_totals(sim.squads[0])
	sim.issue(["bravo"],"move",Vector2(32,44))
	sim.issue_floor(["bravo"],"clinic",1,true)
	var checkpoint=store.write("action",action_id,payload(sim),"部署完成",true)
	check(checkpoint.ok,"checkpoint accepts actual upstairs, wounded, moving and queued state")
	for i in range(5):
		sim.tick(0.1);store.write("action",action_id,payload(sim),"自动保存")
	var previous=store.load_operation("action",action_id,true)
	check(previous.ok and previous.data.generation==checkpoint.data.generation,"many autosaves retain the preceding milestone")
	check(store.generations("action",action_id).size()==4,"two valid autosaves and two milestones are retained independently")
	var loaded=Sim.new();var latest=store.load_operation("action",action_id)
	check(loaded.from_save(latest.data.sim) and loaded.squads[0].floor==1 and loaded.squads[0].members[3].hp==sim.squads[0].members[3].hp and loaded.squads[1].queue==sim.squads[1].queue and loaded.squads[1].target==sim.squads[1].target,"roundtrip preserves floor, injury, active target and queue")
	var before=latest.data.generation
	store.fail_before_publish=true
	var interrupted=store.write("action",action_id,payload(sim),"故障测试",true)
	check(not interrupted.ok and store.load_operation("action",action_id).data.generation==before,"interrupted temporary file does not replace a readable generation")
	store.fail_before_publish=false
	var after=store.write("action",action_id,payload(sim),"故障后保存")
	check(after.ok and after.data.generation>before+1,"new save never reuses an interrupted generation number")
	var corrupt=FileAccess.open(after.path,FileAccess.READ_WRITE);corrupt.seek(50);corrupt.store_8(123);corrupt.close()
	var fallback=store.load_operation("action",action_id)
	check(fallback.ok and fallback.data.generation<after.data.generation and fallback.warning!="","checksum corruption falls back with an explicit warning")
	check(FileAccess.file_exists(after.path),"corrupt generations are preserved for diagnosis")
	var legacy=base.path_join("legacy.dat");var f=FileAccess.open(legacy,FileAccess.WRITE);f.store_var({"version":4,"sim":sim.to_save()});f.close()
	store.legacy_paths=[legacy];var legacy_hash=FileAccess.get_sha256(legacy)
	check(store.legacy_entries().size()==1,"a compatible legacy save is offered for explicit import")
	var migrated=store.create("action",store.read_legacy(legacy));store.record_legacy_import(legacy,migrated.data.operation_id)
	check(migrated.ok and store.legacy_entries().is_empty() and FileAccess.get_sha256(legacy)==legacy_hash,"legacy import is recorded once and leaves original bytes unchanged")
	check(store.read_legacy(base.path_join("unlisted.dat")).is_empty(),"legacy reader only accepts enumerated paths")
	check(not store.write("action","../escape",payload(sim),"invalid").ok,"operation IDs cannot escape their directory")
	await test_controller()
	print("Native operations: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func test_controller():
	root.size=Vector2i(1000,680)
	var game=Main.new();game.review_mode=true;game.save_root_override=base.path_join("controller")
	root.add_child(game);game.set_process(false)
	await process_frame;await process_frame
	var original_sim=game.sim
	game.open_operation_menu()
	check(game.in_menu and game.sim.paused and not game.active_operation and game.save_store.list_operations().is_empty(),"boot menu pauses without an autosave or implicit new action")
	var before=game.sim.to_save();game.save_clock=21;game._process(0.05)
	check(game.sim.to_save()==before and game.save_store.list_operations().is_empty(),"idle menu cannot advance simulation or autosave")
	check(game.new_operation("action"),"new action starts from the menu")
	var first_id=game.operation_id
	check(game.sim==original_sim and game.hud.simulation==game.sim,"restore preserves the shared simulation reference")
	game.sim.issue_floor(["alpha"],"apartments",1)
	game.sim.issue(["bravo"],"move",Vector2(32,44));game.sim.issue(["bravo"],"move",Vector2(64,44),"",true)
	game._process(0.05)
	check(game.first_command_saved and game.save_store.load_operation("action",first_id).data.checkpoint,"first complete command batch creates a milestone")
	check(game.new_operation("trial"),"independent trial can be entered from an active action")
	check(game.operation_kind=="trial" and game.sim.squads[0].members[3].hp==100 and game.sim.mission.has("escort"),"trial starts its own actual escort with healthy four-person squads")
	var trial_id=game.operation_id
	game.sim.squads[0].members[3].hp=42;game.sim._update_totals(game.sim.squads[0]);game.save_game(false)
	game.open_operation_menu();await process_frame;await process_frame
	var menu_rect=game.operation_menu.panel.get_global_rect()
	check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(menu_rect),"action dossier stays within the 1000 by 680 viewport")
	check(game.resume_operation("action",first_id) and game.sim.paused and game.sim.squads[0].target_floor==1 and game.sim.squads[1].queue.size()==1,"leaving trial and continuing action restores its own pending floor and queue, paused")
	check(game.resume_operation("trial",trial_id) and game.sim.squads[0].members[3].hp==42,"trial resumes its own progress independently")
	var current_id=game.operation_id;var current=game.sim.to_save()
	game.save_store.fail_before_publish=true
	check(not game.new_operation("action") and game.operation_id==current_id and game.sim.to_save()==current,"a failed switch preserves the active action")
	game.save_store.fail_before_publish=false
	# Exercise the actual player restart branch against the same isolated store.
	game.review_mode=false
	game.restart_mission()
	check(game.operation_kind=="trial" and game.operation_id!=trial_id and game.sim.mission.has("escort") and game.sim.squads.all(func(s):return s.members.all(func(m):return m.hp==m.max_hp)),"replaying a trial creates another healthy escort instead of switching to the full action")
	check(game.save_store.load_operation("trial",trial_id).data.sim.squads[0].members[3].hp==42,"replaying does not overwrite the previous wounded trial")
	game.review_mode=true
	game.queue_free();await process_frame;await process_frame
