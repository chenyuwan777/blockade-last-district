extends "res://tests/test_eyes.gd"
## All primary samples come from actual fixed-step actor rigs. A separate
## drill below forces adverse ordering and simultaneous blows.
func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<12:printerr("ENTRY FAIL ",msg)

func outside():
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_7
	e.shift_pressed=true
	app._unhandled_input(e)

func verify_view(g,actor):
	key(KEY_SPACE)
	var h=app.building
	var old=app.camera.global_transform
	var state=[g.time,g.door,g.kits,g.door_hits.duplicate(true),h.shutter_flex.duplicate(),h.wood_flex.duplicate(),actor.contact_surface.joint("Index1.R"),actor.pupil,g.tracks.road_contact.duplicate(true)]
	outside()
	var cam=app.camera
	var street=cam.transform
	check(app.street_view and not app.lower and h.lintel.visible and h.gate.visible,"opposite camera, intact gate")
	check(cam.position.z>Night.GATE+.6 and cam.get_cull_mask_value(app.Evidence.GATE_LAYER),"real outside face")
	for point in [actor.contact_surface.joint("Head_2"),actor.contact_surface.joint("Index1.R"),actor.motion.soles[1].origin,g.door_hits.back().point]:
		check(cam.is_position_in_frustum(point),"contact, shoe and head in frame")
	check(actor.enemy_face.tier==0 and actor.enemy_face.tailor.close.visible,"near head and nails")
	var eye=actor.enemy_face.eyes[0].global_position
	var light=app.weather.illumination_at(eye)
	key(KEY_L)
	var dark=app.weather.illumination_at(eye)
	check(light>dark and not h.gate_light.visible and app.weather.stair_battery.visible,"mains and standby")
	key(KEY_L)
	check(app.weather.illumination_at(eye)==light and h.gate_light.visible,"power restored")
	for i in 7:
		g.tick(STEP)
		app._sync(.13)
	app.hud.street_button.pressed.emit()
	check(not app.street_view and app.lower and cam.transform.is_equal_approx(old),"button restores 7")
	app.hud.street_button.pressed.emit()
	check(cam.transform.is_equal_approx(street),"button returns to same angle")
	key(KEY_ESCAPE)
	check(not app.street_view and cam.transform.is_equal_approx(old),"Esc restores camera")
	check(state==[g.time,g.door,g.kits,g.door_hits,h.shutter_flex,h.wood_flex,actor.contact_surface.joint("Index1.R"),actor.pupil,g.tracks.road_contact],"paused actor and water")
	print("ENTRY optics ",[light,dark,street,cam.fov])
	key(KEY_SPACE)

func route(group):
	app.reset()
	if not app.drill:key(KEY_M)
	key(KEY_SPACE)
	key(KEY_7)
	var g=app.sim
	var house=app.building
	var sample=[]
	var first=-1
	var spray=0
	var bends=0
	var worker=-1
	var printed=false
	var high=0.
	for i in range(1,3081):
		if i==2281:
			key(KEY_F4)
			key(KEY_R)
			check(g.door_worker==3 and g.kits==2,"Zhou accepts the repair from 7")
		var old=g.door
		g.tick(STEP)
		if i%group==0 and i>2200:app._sync(STEP*group)
		if g.finished_work==1 and worker<0:worker=i
		if not app.infected.has(982):continue
		var a=app.infected[982]
		if a.ram==null:continue
		if old>g.door:
			var h=g.door_hits.back()
			check(h.id==982 and h.tick==i and h.sample>=0 and absf(h.gap)<=.0011,"live rig committed once")
			check(a.ram.loaded and a.ram.spent and a.motion.loaded.has(true),"weight bearing")
			check(h.board==g.facade.board_at(h.point.y,old) and old-g.door==6.,"first support / exact debit")
			check(absf(a.ram.gap)<.0011,"pad follows dent")
			check(h.board==(1 if old>33. else -1),"board threshold")
			if group==1:
				check(Array(house.shutter_flex).min()<-.02 and (Array(house.wood_flex).min()<-.008)==(h.board>=0),"same step surface flex")
				if first<0:verify_view(g,a)
			if first<0:first=i
			bends+=1
		high=maxf(high,a.press.pressure)
		if i%group==0:
			var rain=app.weather.street
			spray=maxi(spray,rain.toes.visible_instance_count)
			check(rain.steps.visible_instance_count==g.tracks.road_contact.size(),"rings tied to loaded steps")
			for t in g.tracks.road_contact:
				if t.id==1982:printed=true
		if i%6==0:sample.append([i,g.door,g.kits,g.team[3].point,g.work,g.shot_serial,a.contact_surface.joint("Index1.R"),a.contact_surface.joint("Head_2"),house.shutter_flex.duplicate(),house.wood_flex.duplicate(),a.motion.soles.duplicate()])
	check(printed and spray>0 and high>.85,"water and pressure")
	check(first==2242 and worker==3017 and bends==16 and g.door==49. and g.kits==1 and g.finished_work==1,"unchanged drill timing")
	print("ENTRY route ",[group,first,bends,worker,g.kits,g.door,spray,high,sample.size()])
	return [g.door_hits,sample]

func fixture(variant):
	app.reset()
	var g=app.sim
	g.schedule.clear()
	g.gate_drill=true
	key(KEY_SPACE)
	outside()
	var n=2 if variant=="pair" else 1
	var units=[]
	for idx in n:
		var m=g.spawn(0,12+idx*2)
		m.speed=3.75
		g.place(m,Vector3(m.slot,0,9.65))
		m.route=[m.point,Vector3(m.slot,0,Night.GATE+.57)]
		m.node=1
		m.heading=PI
		units.append(m)
	var first=-1
	for i in range(1,50):
		if i==24:
			if variant=="out":g.place(units[0],units[0].point+Vector3.BACK*.86)
			if variant=="lost":units[0].hp=0.
			if variant=="broken":g.door=0.
		g.tick(STEP)
		if first<0 and g.door<100.:
			first=i
			if n==2:
				app._sync(STEP)
				check(g.door==88 and g.door_hits.size()==2 and g.facade.loads.size()==2,"two simultaneous palms")
				check(g.door_hits[0].id!=g.door_hits[1].id and g.door_hits[0].tick==g.door_hits[1].tick,"unique casters")
				var wood=app.building.wood_flex
				check(wood[17]<-.008 and wood[24]<-.008,"local dents left and right")
	if n==1:check(g.door_hits.is_empty() and g.door==(0. if variant=="broken" else 100.),"no phantom damage "+variant)
	else:check(first>0 and g.door==88.,"pair recovery")
	print("ENTRY fixture ",[variant,first,g.door,g.door_hits.size()])

func sector():
	app.reset()
	var g=app.sim
	key(KEY_F2)
	var shooter=g.team[1]
	var targets=[]
	for j in 2:
		var m=g.spawn(1,70+j)
		g.place(m,Vector3(2.94 if j==0 else 5.21,0.,11.8))
		m.speed=0.
		targets.append(m)
	check(not g.can_hit(shooter,targets[1]),"intact glass")
	g.pane.phase=3
	g.schedule.clear()
	check(g.can_hit(shooter,targets[0]) and g.can_hit(shooter,targets[1]),"two visible opponents")
	key(KEY_I)
	app.hud.sector_button.pressed.emit()
	check(shooter.sector==2 and g.team[0].sector==0,"independent sector")
	app.revise()
	check(shooter.sector==1,"undo")
	app.revise(true)
	check(shooter.sector==2,"redo")
	key(KEY_SPACE)
	g.tick(STEP)
	check(shooter.target==71 and shooter.shots==1,"east preference")
	var cd=shooter.cooldown
	key(KEY_I)
	g.tick(STEP)
	check(shooter.target==70 and shooter.cooldown<cd and shooter.shots==1,"cooldown cannot be reset")
	shooter.sector=2
	targets[1].hp=0.
	g.tick(STEP)
	check(shooter.target==70,"fallback")
	g.pane.boarded=true
	check(not g.can_hit(shooter,targets[0]),"panel blocks preferred sector")
	print("ENTRY fire ",[shooter.shots,shooter.target,shooter.cooldown])

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	sector()
	await process_frame
	for mode in ["pair","out","lost","broken"]:
		fixture(mode)
		await process_frame
	var one=route(1)
	await process_frame
	var six=route(6)
	check(one==six,"all common frames at 1 / 6")
	app.queue_free()
	await process_frame
	print("ENTRY: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
