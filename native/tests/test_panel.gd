extends "res://tests/test_gate.gd"
## Audit the skinned vertices against the rendered south sash in the live drill.
const WindowPanel=Night.WindowPanel
var visual
var energy
var revision
var glass_parts
var min_head=INF
var exit_step=0.
var exit_angle=0.

func start():
	if app.sim.mode!="ready":app.reset()
	if not app.drill:key(KEY_M)
	app.toggle()
	hero=app.guards[1]
	man=app.sim.team[1]
	bar=app.sim.panel
	visual=app.effects.panel_view
	for j in 25*60:app.sim.tick(STEP)
	app._sync(STEP)
	check(app.drill and app.sim.pane.phase==2 and not app.sim.pane.boarded,"second hit in M drill")
	energy=app.weather.window_fill.light_energy
	revision=app.sim.pane.revision
	glass_parts=app.effects.shard_nodes.duplicate()
	check(glass_parts.size()>0 and bar.beam.origin.is_equal_approx(WindowPanel.STORE),"old shards and stored timber")
	key(KEY_F2)
	key(KEY_T)
	key(KEY_5)
	check(app.sim.board_worker==1 and man.point==Night.DEST[1][0] and app.sim.kits==2,"F2/T at right sash")
	hold_shots=man.shots
	hold_ammo=man.ammo
	probe=[Hand.new(hero,1.),Hand.new(hero,-1.)]
	previous.clear()

func ray(slot):
	var pos=Night.DEST[1][slot]
	var start=pos+Vector3.UP*1.44
	var hole=Vector3(pos.x,Night.H+Night.Pane.AIM.y,Night.Pane.Z)
	return app.sim.pane.ray(start,start.lerp(hole,2.))

func measure(i):
	var results=[]
	for j in 2:
		var hand=probe[j]
		var pose=hand.sample(visual,bar.support(hand.side),WindowPanel)
		results.append([snappedf(hand.bottom_gap,.01),snappedf(hand.touch,.01),snappedf(hand.pin_gap,.01),hand.intrusions])
		if previous.size()<=j:previous.append(pose)
		var motion=pose.origin.distance_to(previous[j].origin)*1000.
		var turn=rad_to_deg(pose.basis.get_rotation_quaternion().angle_to(previous[j].basis.get_rotation_quaternion()))
		peak_angle=maxf(peak_angle,turn)
		peak_step=maxf(peak_step,motion)
		previous[j]=pose
		collisions+=hand.intrusions
		if i>=33 and (j==0 and i<=87 or i<=53):
			samples+=1
			gap_range=Vector2(minf(gap_range.x,hand.bottom_gap),maxf(gap_range.y,hand.bottom_gap))
			peak_contact=maxf(peak_contact,hand.touch)
			if hand.touch>1.5:misses+=1
			projection=projection and app.camera.is_position_in_frustum(hand.contact)
		if i>=74 and i<=87 and j==1:
			pins+=1
			if hand.pin_gap<INF:peak_pin_center=maxf(peak_pin_center,hand.pad.distance_to(bar.pin(hand.side))*1000.)
			pin_range=Vector2(minf(pin_range.x,hand.pin_gap),maxf(pin_range.y,hand.pin_gap))
			projection=projection and hand.pin_gap<INF and app.camera.is_position_in_frustum(hand.pad)
	if i in [33,37,53,63,75,85,95] or probe[0].intrusions+probe[1].intrusions>0:print("PANEL step ",i," bottom/target/pin mm, intersections ",results)
	if i>=33:
		var forward=hero._head_transform().basis*(hero.outfit.eyes[0].get_parent().basis*hero.outfit.eyes[0].basis.z+hero.outfit.eyes[1].get_parent().basis*hero.outfit.eyes[1].basis.z)
		max_aim=maxf(max_aim,rad_to_deg(forward.angle_to(hero.construction.goal-hero.eye_position())))
		min_head=minf(min_head,bar.beam.origin.z-WindowPanel.HALF.z-hero.eye_position().z)
	if i in [33,37,53,63,76,85,96]:
		for item in [visual.timber,app.effects.braces.timber]:
			for original in item.moving_finishes:
				var surface=item.moving_finishes[original]
				var frame=surface.get_shader_parameter("world_to_part")
				check(surface!=original and surface.get_shader_parameter("moving_part") and (frame*item.global_transform).is_equal_approx(Transform3D.IDENTITY),"grain and patina anchored")
		for j in 2:
			var loads=hero.tool_hands[j].get_shader_parameter("work_pressure")
			check(loads.is_equal_approx(bar.pressure(1.-j*2.)),"pressure follows load")
			if i==37:check(loads==Vector2.RIGHT,"palms loaded")
			if i==85:check(loads==(Vector2.RIGHT if j==0 else Vector2(0.,1.)),"one palm, one finger")
			if i==96:check(loads==Vector2.ZERO,"pressure released")
	check(visual.timber.global_transform.is_equal_approx(bar.beam) and visual.catches[0].global_position.is_equal_approx(bar.pin(-1.)) and app.camera.get_cull_mask_value(app.effects.SASH_LAYER),"visible panel and catch "+str(i))
	check(man.interacting and man.station==-1 and man.target==-1 and man.shots==hold_shots and man.ammo==hold_ammo and not hero.weapon.visible and hero.stowed_rifle.visible and not hero.flash.visible,"occupied "+str(i))

func freeze_state():
	return super.freeze_state()+[bar.beam,bar.location,bar.lift,bar.pushed,bar.release,visual.timber.global_transform,visual.catches[0].global_transform,visual.locked.visible,energy,app.sim.pane.revision,app.weather.window_fill.light_energy,hero.tool_hands[0].get_shader_parameter("work_pressure")]

func pause_and_switch():
	var state=freeze_state()
	key(KEY_SPACE)
	for code in [KEY_5,KEY_8,KEY_5,KEY_8]:
		key(code)
		var shot=app.camera.global_transform
		for j in 4:
			app._process(.17)
			app._sync(STEP)
		check(not app.lower and app.hands_view==(code==KEY_8) and app.sim.selected==1,"5/8 follow Chen")
		check(state==freeze_state() and app.camera.global_transform.is_equal_approx(shot),"hands, face, timber, spring and camera frozen")
		check(app.camera.is_position_in_frustum(bar.support(1.)) and app.camera.is_position_in_frustum(bar.pin(-1.)),"support and lock framed")
	key(KEY_SPACE)

func complete():
	start()
	key(KEY_8)
	check(app.hands_view and app.camera.position.z<Night.Pane.Z-.134,"8 before the first movement stays indoors")
	for i in range(1,97):
		advance_one()
		if i in [19,37,62,83,94]:pause_and_switch()
		measure(i)
		check(not bar.secured and not app.sim.pane.boarded and not visual.locked.visible and app.sim.kits==2 and app.sim.finished_work==0,"no early commit "+str(i))
		check(ray(0)=="open" and ray(1)=="open" and app.sim.pane.revision==revision and app.weather.window_fill.light_energy==energy,"aperture stays live "+str(i))
		if i==37:check(bar.lift>0. and bar.lift<1. and bar.pushed==0.,"two hands on moving wood")
		if i==56:check(bar.beam.origin.is_equal_approx(WindowPanel.SEAT) and bar.pushed==0.,"registered before press")
		if i==81:check(bar.pushed>0. and bar.pushed<1.,"depressing catch")
		if i==96:check(bar.release==1. and probe[0].touch>30. and probe[1].pin_gap>25.,"both hands clear after seating")
	print("PANEL contacts ",samples," underside mm ",gap_range," target ",peak_contact," pin mm ",pin_range," center ",peak_pin_center," collisions ",collisions," max wrist mm / deg ",[peak_step,peak_angle]," aim deg ",max_aim," min eye setback ",min_head," projection ",projection)
	check(max_aim<3. and min_head>.06,"gaze follows edge then catch")
	check(samples==76 and pins==14 and gap_range.x>.05 and gap_range.y<1.6 and misses==0,"both bearing surfaces")
	check(pin_range.x>.05 and pin_range.y<1.2 and peak_pin_center<1.6,"index reaches the pin")
	check(peak_angle<15. and peak_step<55. and projection and collisions==0,"smooth wrists and no timber penetration")
	advance_one()
	check(app.sim.kits==1 and app.sim.finished_work==1 and bar.secured and visual.locked.visible and app.sim.pane.boarded and app.sim.pane.revision==revision+1,"committed exactly at 97")
	check(ray(0)=="board" and ray(1)=="open" and app.weather.window_fill.light_energy<energy,"same-step light and LOS")
	check(app.sim.pane.phase==2 and glass_parts==app.effects.shard_nodes and visual.timber==app.effects.board,"original shards and board retained")
	inspect_exit(0,"done")
	for i in 38:
		advance_one()
		inspect_exit(i+1,"done")
	print("PANEL return to guard peak mm / deg ",[exit_step,exit_angle])
	check(exit_step<55. and exit_angle<15.,"smooth return to the rifle")
	check(app.sim.kits==1 and app.sim.finished_work==1 and hero.weapon.visible and not hero.pressing and not hero.stowed_rifle.visible,"no repeat debit and rifle restored")

func strike_board():
	key(KEY_5)
	var fill=app.weather.window_fill.light_energy
	var ammo=man.ammo
	var shots=man.shots
	var old=app.sim.pane.revision
	app.strike(2)
	var dent=visual.dents
	var record=app.sim.pane.events.back()
	check(record.material=="board" and dent.pieces==8 and dent.get_parent()==visual.timber,"bruise and torn fibres on the plank")
	check(app.sim.impact(record.point,record.id)=="repeat" and app.sim.pane.revision==old+1,"no duplicate impact")
	var travel=0.
	var closed=0.
	for i in 18:
		advance_one()
		travel=maxf(travel,absf(bar.beam.origin.z-WindowPanel.SEAT.z))
		closed=maxf(closed,hero.outfit.blink)
		if i==4:
			key(KEY_SPACE)
			var snapshot=freeze_state()
			for j in 6:app._sync(STEP)
			check(snapshot==freeze_state(),"impact and blink frozen")
			key(KEY_SPACE)
		check(dent.global_transform==visual.timber.global_transform and app.effects.sash.position.z==0. and glass_parts==app.effects.shard_nodes,"marks stay with timber, glass remains")
		check(man.ammo==ammo and man.shots==shots and man.flinch==0. and ray(0)=="board" and ray(1)=="open" and app.weather.window_fill.light_energy==fill,"impact leaves combat unchanged")
	check(travel>.002 and travel<.005 and bar.beam.origin==WindowPanel.SEAT,"spring returns to rest")
	check(closed>.98 and hero.timber_blink==0. and app.guards[0].timber_blink==0. and app.sim.kits==1,"blink and kit count")
	print("PANEL board impulse mm ",1000.*travel," blink ",closed)

func inspect_exit(i,mode):
	if mode=="done":
		check(hero.weapon.visible!=hero.stowed_rifle.visible and (i>=16 or hero.stowed_rifle.visible),"one rifle while lifting hands")
		check(app.camera.position.z<Night.Pane.Z-.134 and app.camera.get_cull_mask_value(app.effects.SASH_LAYER),"8 stays inside the room on release")
	for hand in probe:
		var wrist=hand.sample(visual,bar.support(hand.side),WindowPanel)
		var j=0 if hand.side==1. else 1
		if mode=="done":
			var delta=wrist.origin.distance_to(previous[j].origin)*1000.
			var angle=rad_to_deg(wrist.basis.get_rotation_quaternion().angle_to(previous[j].basis.get_rotation_quaternion()))
			previous[j]=wrist
			exit_step=maxf(delta,exit_step)
			exit_angle=maxf(angle,exit_angle)
		check(hand.intrusions==0,"EXIT "+str([mode,i,hand.side,hand.intrusions]))

func cancel_at(step):
	start()
	for j in step:advance_one()
	pause_and_switch()
	key(KEY_3)
	check(man.goal==2 and app.sim.board_worker==-1 and app.sim.kits==2,"redirect mid-lift")
	for j in 64:
		advance_one()
		inspect_exit(j,"cancel")
		check(not bar.secured and not app.sim.pane.boarded and app.sim.kits==2 and app.sim.finished_work==0 and not visual.locked.visible and ray(0)=="open","no phantom plank "+str(j))
	check(bar.beam.origin.is_equal_approx(WindowPanel.STORE) and hero.weapon.visible and glass_parts==app.effects.shard_nodes and app.sim.pane.revision==revision and app.weather.window_fill.light_energy==energy,"return without debit or change to glass")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	complete()
	strike_board()
	await process_frame
	cancel_at(37)
	await process_frame
	cancel_at(82)
	await process_frame
	cancel_at(95)
	app.reset()
	check(app.sim.kits==2 and not app.sim.panel.secured and app.sim.panel.beam.origin==WindowPanel.STORE,"reset")
	print("PANEL: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
