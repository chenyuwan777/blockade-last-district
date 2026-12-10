extends SceneTree
const Main=preload("res://scripts/main.gd")
var game
var checks=0
var failures=0
func _initialize():call_deferred("run")
func check(value,label):
	checks+=1
	if not value:failures+=1;push_error(label)
	else:print("PASS: ",label)
func click(control):
	var at=control.get_global_rect().get_center()
	for pressed in [true,false]:
		var event=InputEventMouseButton.new();event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;root.push_input(event,true)
func key(code):
	for pressed in [true,false]:
		var event=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed;root.push_input(event,true)
func settle():
	game.hud.refresh();await process_frame;await process_frame
func bounds(control,label):
	check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(control.get_global_rect()),label)
func run():
	AudioServer.set_bus_mute(0,true)
	game=Main.new();game.review_mode=true;game.sound_enabled=false;root.add_child(game);game.set_process(false)
	for extent in [Vector2i(1280,800),Vector2i(1000,680)]:
		root.size=extent;game.restart_mission();game.selected_ids.clear();await settle()
		var tag=" [%dx%d]"%[extent.x,extent.y]
		check(not game.hud.selection_panel.visible and not game.hud.command_panel.visible,"no-selection state keeps contextual panels hidden"+tag)
		bounds(game.hud.top_bar,"top strip fits"+tag);bounds(game.hud.bottom_bar,"squad strip fits"+tag)
		game.select_squad("alpha");await settle()
		check(game.hud.personnel_group.visible and game.hud.member_widgets.size()==4,"selecting a squad opens its four real named members"+tag)
		check("4/4" in game.hud.squad_cards.alpha.title.text and "存活 4/4" in game.hud.member_title.text,"roster shows living count and full establishment separately"+tag)
		bounds(game.hud.selection_panel,"personnel panel fits"+tag)
		check(not game.hud.selection_panel.get_global_rect().intersects(game.hud.command_panel.get_global_rect()),"personnel does not cover orders"+tag)
		var reloading=game.sim.squads[0].members[0];reloading.reload=1.7;await settle()
		check("更换弹匣" in game.hud.member_widgets[0].detail.text and "1.7" in game.hud.member_widgets[0].detail.text,"personnel shows the actual reload state and remaining duration"+tag)
		reloading.reload=0
		var victim=game.sim.squads[0].members[3];victim.hp=0;game.sim._update_totals(game.sim.squads[0]);await settle()
		check("3/4" in game.hud.squad_cards.alpha.title.text and "存活 3/4" in game.hud.member_title.text,"casualty changes live count rather than pretending all squads remain full"+tag)
		victim.hp=victim.max_hp;game.sim._update_totals(game.sim.squads[0]);await settle()
		check(game.hud.command_buttons.heal.disabled and "没有伤员" in game.hud.command_buttons.heal.tooltip_text,"healthy squad disables healing with a reason"+tag)
		var state=game.sim.to_save();key(KEY_H)
		check(game.sim.to_save()==state,"H uses the same healthy-squad rule"+tag)
		var positions=[]
		for button in game.hud.command_buttons.values():positions.append(button.get_global_rect())
		key(KEY_M);await settle()
		check(game.command_mode=="move" and game.hud.target_strip.visible and game.sim.squads[0].name in game.hud.target_label.text,"targeting shows command and receiving squad"+tag)
		bounds(game.hud.target_strip,"target preview fits"+tag)
		key(KEY_ESCAPE);await settle()
		check(game.command_mode=="" and not game.hud.target_strip.visible and game.selected_ids==["alpha"],"Escape cancels targeting and preserves selection"+tag)
		var m=game.sim.squads[0].members[3];m.hp=50.0;game.sim._update_totals(game.sim.squads[0]);await settle()
		check(not game.hud.command_buttons.heal.disabled and "1 名伤员" in game.hud.command_buttons.heal.tooltip_text and game.hud.squad_cards.alpha.event.visible,"injured state shows real wound and medical cost"+tag)
		click(game.hud.squad_cards.alpha.event);await settle()
		check(game.focused_member_id==m.id and game.hud.personnel_group.visible and game.camera_target.distance_to(Vector3(m.pos.x,m.elevation+0.5,m.pos.y))<0.01,"injury event focuses the actual wounded soldier"+tag)
		check(m.name in game.hud.member_widgets[0].title.text,"injured soldier is first in personnel list"+tag)
		click(game.hud.command_buttons.heal);await settle()
		check(game.sim.squads[0].order=="heal","healing button starts treatment"+tag)
		m.hp=m.max_hp;game.sim._update_totals(game.sim.squads[0]);game.sim.issue(["alpha"],"hold");await settle()
		check(not game.hud.squad_cards.alpha.event.visible,"resolved injury removes its event"+tag)
		var index=0;var stable=true
		for button in game.hud.command_buttons.values():stable=stable and button.get_global_rect()==positions[index];index+=1
		check(stable,"nine command slots never move between states"+tag)
		game.select_squad("charlie");game.select_building("apartments");game.set_inspection_floor(1);await settle()
		var before=game.sim.to_save();click(game.hud.floor_buttons[2]);await settle()
		check(game.inspection_floor==2 and game.sim.to_save()==before,"viewing another floor does not issue orders"+tag)
		check("3F" in game.hud.selected_title.text and "医疗" in game.hud.floor_order.text and "3F" in game.hud.floor_order.text,"floor heading and deployment identify distinct view and recipients"+tag)
		bounds(game.hud.selection_panel,"building panel fits"+tag)
		check(not game.hud.selection_panel.get_global_rect().intersects(game.hud.command_panel.get_global_rect()),"building and command panels do not overlap"+tag)
		click(game.hud.floor_order);await settle()
		check(game.sim.squads[2].target_floor==2 and game.sim.squads[2].target_building=="apartments","floor button dispatches actual medical squad to 3F"+tag)
		game.camera_home();game.select_squad("bravo");game.sim.paused=true
		game.sim.issue(["bravo"],"move",Vector2(32,44));game.sim.issue(["bravo"],"move",Vector2(64,44),"",true);game.sim.issue_floor(["bravo"],"clinic",1,true)
		await settle();click(game.hud.queue_button);await settle()
		var path=game.sim.squads[1].members[0].path.duplicate()
		var cancel=game.hud.queue_rows.get_child(1).get_child(1);click(cancel);await settle()
		check(game.sim.squads[1].queue.size()==1 and game.sim.squads[1].queue[0].building_id=="clinic" and game.sim.squads[1].members[0].path==path,"queue UI cancels exactly one paused future order"+tag)
		bounds(game.hud.queue_panel,"queue drawer fits"+tag)
		game.hud.queue_open=false;game.hud._tasks_open=false;game.hud.task_panel.hide();click(game.hud.task_toggle);await settle()
		click(game.hud.objective_buttons.power);await settle()
		check(game.selected_building=="power","objective location focuses the actual power station"+tag)
		game.sim.mission.rescued=8;game.sim.mission.street_rescued=3;game.sim.mission.evac_ready=true;game.sim.time=481;await settle()
		check("楼内搜救 8 人" in game.hud.mission_detail.text and "街道救援 3 人" in game.hud.mission_detail.text and "窗口剩余 59" in game.hud.evacuation_label.text,"objective display keeps building and street rescues distinct and shows real evacuation countdown"+tag)
		game.hud.task_panel.hide();game.hud._tasks_open=false;game.hud.notice_panel.hide()
	game.queue_free();await process_frame
	print("Native command UI: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
