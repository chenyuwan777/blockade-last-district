extends "res://tests/test_eyes.gd"
var g

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<18:printerr("ORDERS FAIL ",label)

func mouse(button,at,down=true,value=1.):
	var e=InputEventMouseButton.new()
	e.position=at
	e.button_index=button
	e.pressed=down
	e.factor=value
	if down:app._unhandled_input(e)
	else:app._input(e)

func move(at):
	var e=InputEventMouseMotion.new()
	e.position=at
	app._unhandled_input(e)

func route(sim,id,post):
	var a=sim.team[id]
	var slot=sim.free_slot(id,post)
	var path=sim.plan(a,Night.route_for(post,slot))
	check(sim.assign(id,post),"accept")
	var start=sim.time
	for i in 1800:
		if not a.moving:break
		sim.tick(STEP)
	var actual=sim.time-start
	print("TRAVEL ",id," ",sim.style_of(a)," to ",post," estimated ",path.seconds," actual ",actual)
	check(a.station==post and absf(actual-path.seconds)<.2,"travel estimate")

func simulation():
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	route(sim,0,1)
	sim.team[1].gait="walk"
	route(sim,0,2)
	route(sim,0,1)
	sim.team[0].hp=42.
	route(sim,0,3)
	sim.team[0].hp=100.
	route(sim,0,1)
	sim.assign(2,3)
	while sim.stair_owner<0:sim.tick(STEP)
	check("等林野" in sim.forecast(3,3),"names stair owner")
	var released_slot=sim.team[2].slot
	sim.halt(2)
	for i in 340:sim.tick(STEP)
	check(sim.stair_owner==-1 and not sim.team[2].moving,"stop clears flight")
	check(sim.seat_open(0,3,released_slot),"stopped guard leaves door free")
	sim.assign(2,2)
	for i in 14:sim.tick(STEP)
	route(sim,2,2)
	sim=Night.new()
	sim.door=75.
	sim.kits=1
	check(sim.assign(1,1,"panel") and sim.kits==1,"reserve last kit")
	check(not sim.assign(2,3,"gate") and sim.door_worker<0 and sim.team[2].station==2,"second worker must wait")
	sim.halt(1)
	check(sim.team[1].station==1 and sim.kits==1 and sim.assign(2,3,"gate"),"halt returns kit and keeps physical seat")
	sim.halt(2)
	check(sim.team[2].station==2 and sim.team[2].goal==2,"cancel before first footstep")
	sim.toggle()
	sim.assign(0,1)
	for i in 25:sim.tick(STEP)
	sim.halt(0)
	check(sim.assign(2,1,"",1) and not sim.assign(0,1),"empty seat reclaimed and respected on repeat order")
	for gait in ["rush","walk","crouch"]:
		sim=Night.new()
		sim.schedule.clear()
		sim.toggle()
		sim.team[2].wound={"serial":1,"side":"R","part":"shoulder"}
		sim.team[2].hp=76.
		sim.selected=2
		sim.team[3].gait=gait
		check(sim.aid.request(sim,2),"medical dispatch")
		for i in 1000:
			if sim.aid.elapsed>0.:break
			sim.tick(STEP)
		print("APPROACH ",gait," ",sim.aid.approach.seconds," actual ",sim.time)
		check(absf(sim.time-sim.aid.approach.seconds)<.2 and sim.team[3].gait==gait,"medical ETA")
		sim.assign(2,1)
		check(sim.aid.patient==-1 and sim.aid.stocked()==3,"patient leaves")

func planning():
	key(KEY_SPACE)
	var when=g.time
	var prior=g.history.duplicate()
	var post=man.station
	var change=InputEventKey.new()
	change.keycode=KEY_Z
	change.meta_pressed=true
	change.pressed=true
	key(KEY_F1)
	key(KEY_3)
	check(man.goal==2 and app.hud.undo_order.visible,"paused order")
	key(KEY_F2)
	key(KEY_Z)
	app._unhandled_input(change)
	check(g.team[1].gait=="rush" and man.goal==2,"undo per-person gait")
	app._unhandled_input(change)
	check(man.station==post and g.history==prior and app.hud.redo_order.visible,"undo route")
	change.shift_pressed=true
	app._unhandled_input(change)
	check(man.goal==2 and g.selected==1 and g.time==when,"redo without moving camera or time")
	key(KEY_T)
	check(g.board_worker==1 and g.available_kits(2)==1 and g.edits.future.is_empty(),"replacement clears redo")
	app.revise()
	app.revise()
	check(g.board_worker<0 and g.kits==2 and man.station==post and g.history==prior,"undo reservation")
	key(KEY_SPACE)
	check(g.edits.past.is_empty() and g.edits.future.is_empty() and not app.hud.undo_order.visible,"resume seals orders")

func inputs():
	app.building_view()
	key(KEY_F2)
	key(KEY_Z)
	key(KEY_F1)
	check(g.gait=="rush" and "跑步" in app.hud.gait.text,"button uses Lu")
	app.order(2)
	check(man.gait=="rush" and g.team[1].gait=="walk","gait stays personal")
	key(KEY_F2)
	var at=app.camera.unproject_position(man.point+Vector3.UP*1.17)
	var start=app.camera.global_transform
	key(KEY_F2)
	check(not app.following and app.camera.global_transform==start,"repeated selection")
	var visible=0
	for b in app.hud.ui.find_children("*","Button",true,false):
		if b.is_visible_in_tree():visible+=1
	print("ORDER HUD ",visible," view ",root.size)
	check(visible<20,"collapsed HUD")
	for i in 10:
		var before=app.camera.unproject_position(man.point)
		app.follow()
		var pan=InputEventPanGesture.new()
		pan.delta=Vector2(1.5,0.)
		var prev=app.center
		app._unhandled_input(pan)
		var moved=app.center
		app._sync(STEP)
		check(not app.following and moved==app.center and prev!=moved,"take over")
		if i==0:print("FOLLOW delta before/after ",prev.distance_to(moved)," / ",prev.distance_to(app.center))
		key(KEY_ESCAPE)
		var drift=before.distance_to(app.camera.unproject_position(man.point))
		check(drift<3. and app.camera.global_transform.is_equal_approx(start),"restore lens")
		if i==9:print("FOLLOW returned ",drift," px")
	for lens in [KEY_8,KEY_V,KEY_9,KEY_U]:
		key(KEY_5)
		var scene=app.camera.global_transform
		key(lens)
		app.follow()
		check(not app.following and app.camera.global_transform.is_equal_approx(scene),"return to south window "+str(lens))
	app.building_view()
	var prior=g.history.size()
	app.preview_post(3)
	mouse(2,at)
	mouse(2,at,false)
	check(app.preview<0 and app.has_selection and g.history.size()==prior,"right short press only dismisses preview")
	app.confirm_reset()
	key(KEY_ESCAPE)
	check(not app.confirming and app.sim==g and g.mode=="running","escape cancels restart")
	for i in 100:
		app.building_view()
		var b=MOUSE_BUTTON_LEFT if i%5!=3 else MOUSE_BUTTON_RIGHT
		mouse(b,at)
		check(g.selected==1,"no down pick")
		match i%5:
			0:move(at+Vector2(8.,0.));move(at)
			1:move(Vector2(64,32))
			2:app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			4:move(at+Vector2(12.,0.))
		mouse(b,at,false)
		check(g.history.size()==prior and g.selected==1,"drag or cancel "+str(i))
	app.building_view()
	mouse(1,at)
	print("CLICK down ",g.selected," candidate ",app.pointer.pending)
	mouse(1,at,false)
	check(g.selected==0,"release selects only on same actor")
	key(KEY_F1)
	app.change_floor()
	for hp in [100.,75.]:
		g.door=hp
		var spot=app.camera.unproject_position(Vector3(0,1.,Night.GATE))
		mouse(2,spot)
		mouse(2,spot,false)
		check(g.history.size()==prior and not g.repair,"right gate")
		key(KEY_F1)
		mouse(1,spot)
		print("GATE ",hp," ",spot," candidate ",app.pointer.pending," hud ",app.hud.bottom.get_rect())
		mouse(1,spot,false)
		check(man.goal==3 and man.job=="" and g.kits==2 and not g.repair,"left gate only")
		app.order(2)
		prior=g.history.size()
	app.change_floor()
	check(app.camera.global_transform.is_equal_approx(start),"preserve floor")
	for f in [.05,1.]:
		app.building_view()
		var point=Vector3(-2.,Night.H,2.)
		var px=app.camera.unproject_position(point)
		mouse(MOUSE_BUTTON_WHEEL_UP,px,true,f)
		print("WHEEL ",f," ",app.distance)
		check(absf(app.distance-23.6*pow(.89,f))<.0001 and app.camera.unproject_position(point).distance_to(px)<.1,"floor anchor")
	app.building_view()
	app.order(1,0)
	check(man.goal==2,"occupied seat preserves order")
	app.order(1,1)
	check(man.goal==1 and man.slot==1,"exact seat")
	for size in [Vector2i(1000,680),Vector2i(1440,900),Vector2i(2880,1800)]:
		root.size=size
		await process_frame
		app.hud.menu()
		app.hud.refresh()
		check(app.hud.extra.get_rect().end.x<=size.x and app.hud.bottom.size.x<=size.x,"menu width "+str(size))
		app.hud.close_menu()

func run():
	AudioServer.set_bus_mute(0,true)
	simulation()
	setup()
	await process_frame
	g=app.sim
	planning()
	await inputs()
	print("ORDERS: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
