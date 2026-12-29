extends "res://tests/test_grip.gd"
## Same south window, different soldiers. Compare the entire run with a
## second simulation that has no scene, rig, camera or presentation state.
var lu
var chen
var matches=true
var crew
var fixture

func inspect_actors():
	lu=app.guards[0]
	chen=app.guards[1]
	crew=app.sim.team
	fixture=app.weather.window_fill
	hero=chen
	man=crew[1]
	check(man.station==1 and man.slot==0 and man.point==Night.DEST[1][0],"Chen at right sash")
	check(lu.identity==0 and chen.identity==1 and chen.role=="gunner" and chen.outfit.gunner,"roles")
	check(chen.rest_error<.001 and chen.skeleton!=lu.skeleton and chen.outfit.take.rig==chen.skeleton,"Chen bind space")
	check(chen.outfit.face.mesh!=lu.outfit.face.mesh and chen.outfit.face.mesh.surface_get_array_index_len(0)==419328,"Chen face topology")
	check(chen.outfit.stubble.mesh!=lu.outfit.stubble.mesh and chen.outfit.stubble.mesh.surface_get_array_len(0)>21699,"beard and lashes")
	check(chen.outfit.skin.get_shader_parameter("age")==.63 and chen.outfit.skin.get_shader_parameter("beard")==.87,"age and beard")
	check(chen.skeleton.find_child("GunnerPouch",true,false)!=null and chen.outfit.hat.find_child("GunnerTape",true,false)!=null and lu.skeleton.find_child("GunnerPouch",true,false)==null,"gunner gear only on Chen")
	check(chen.outfit.get_node("Uniform").mesh==lu.outfit.get_node("Uniform").mesh and chen.outfit.get_node("Uniform").material_override.get_shader_parameter("pattern_offset")!=Vector2.ZERO,"shared cloth geometry with distinct print")
	var belt=chen.skeleton.find_child("Belt",true,false)
	check(belt!=null and belt.get_parent().bone_name=="Hips" and belt.find_child("GunnerPouch",true,false)!=null,"pouch follows pelvis, independent of torso lean")
	check(chen.field!=lu.field and chen.outfit.skin!=lu.outfit.skin and chen.outfit.irises!=lu.outfit.irises and chen.rifle_pose.support_hand!=lu.rifle_pose.support_hand,"private animation state")
	for node in ["Uniform","LeftHand","RightHand"]:
		var mesh=chen.outfit.get_node(node)
		check(mesh.get_node(mesh.skeleton)==chen.skeleton and mesh.material_override!=lu.outfit.get_node(node).material_override,"independent "+node)
	for id in 8:
		var label=chen.outfit.CHANNELS[id]
		check(chen.outfit.face.find_blend_shape_by_name(label)==id and chen.outfit.stubble.find_blend_shape_by_name(label)==id,"expression "+label)
	wrist=hero.skeleton.find_bone("Index1.L")
	elbow=hero.skeleton.find_bone("LowerArm.L")
	probe.setup(hero)
	load_lids(8)

func state(actor):
	var o=actor.outfit
	var values=[o.seconds,o.pupil,o.irises.get_shader_parameter("pupil"),actor.field.gaze,actor.field.illumination,actor.mag_glance,o.eyes[0].rotation,o.eyes[1].rotation,actor.eye_position(),actor.magazine.global_transform,actor.weapon.visible,actor.stowed_rifle.visible,o.get_node("LeftHand").material_override.get_shader_parameter("squeeze")]
	for j in o.face.get_blend_shape_count():
		values.append(o.face.get_blend_shape_value(j))
		values.append(o.stubble.get_blend_shape_value(j))
	for joint in actor.rifle_pose.support_hand.joints:values.append(actor.skeleton.get_bone_global_pose(joint.id))
	return values

func combat_pair(sim):
	var result=[sim.time,sim.kits,sim.pane.phase,sim.pane.boarded,sim.hostiles[0].hp]
	for idx in 2:
		var m=sim.team[idx]
		result.append([m.point,m.target,m.ammo,m.shots,m.reload,m.cooldown,m.attack_flash,m.flinch,m.interacting,m.job,m.elapsed])
	return result

func tick_pair():
	step()
	matches=matches and combat_pair(app.sim)==combat_pair(reference)
	for j in 8:
		var o=chen.outfit
		matches=matches and o.face.get_blend_shape_value(j)==o.stubble.get_blend_shape_value(j)

func switches(start,hand):
	var before=[state(lu),state(chen),combat_pair(app.sim)]
	for idx in [1-start,start]:
		key(KEY_F1+idx)
		var actor=app.guards[idx]
		var target=app._hand_point(actor) if hand else actor.eye_position()+Vector3.DOWN*.014
		check(app.following and app.hands_view==hand and app.portrait!=hand and app.sim.selected==idx,"selected close-up "+str(idx))
		check(app.center.distance_to(target)<.0001 and app.camera.is_position_in_frustum(target),"camera follows "+str(idx))
	check(before==[state(lu),state(chen),combat_pair(app.sim)],"cut preserves both actors")

func pause_cuts(who):
	app.toggle()
	var frozen=[state(lu),state(chen),combat_pair(app.sim)]
	var shot=app.camera.global_transform
	key(KEY_L)
	for j in 6:
		app._process(.23)
		app._sync(STEP)
	check(shot.is_equal_approx(app.camera.global_transform),"portrait pause")
	switches(who,false)
	key(KEY_8)
	switches(who,true)
	shot=app.camera.global_transform
	for j in 5:app._sync(.16)
	check(shot.is_equal_approx(app.camera.global_transform),"hand pause")
	key(KEY_V)
	check(frozen==[state(lu),state(chen),combat_pair(app.sim)],"L/V/8 freeze across both")
	app.toggle()

func left_reload():
	var shots=[]
	var dark=[]
	var lit=[]
	var before=[]
	var unlinked=false
	key(KEY_V)
	for i in range(1,220):
		var old=crew[0].shots
		tick_pair()
		if crew[0].shots!=old:shots.append(i)
		if i==30:
			switches(0,false)
			key(KEY_F2)
			check(pupil_rays()==2,"Chen eyes clear behind closed glass")
			check(not app.camera.get_cull_mask_value(app.effects.SASH_LAYER),"intervening sash cut away in V")
			key(KEY_F1)
		if i==60:
			check(lu.mag_glance>.9 and chen.mag_glance==0. and chen.magazine.position==Vector3.ZERO,"Lu reload only")
			before=[lu.outfit.pupil,chen.outfit.pupil]
			pause_cuts(0)
		if i==61:dark=[lu.outfit.pupil,chen.outfit.pupil]
		if i==132:
			lit=[lu.outfit.pupil,chen.outfit.pupil]
			key(KEY_L)
		if i==133:
			for j in 2:
				var actor=app.guards[j]
				check(before[j]<dark[j] and dark[j]<lit[j] and actor.outfit.pupil<lit[j] and actor.outfit.pupil>before[j],"separate pupil response "+str(j))
				check(is_equal_approx(actor.field.illumination,app.weather.illumination_at(actor.eye_position())),"sample at own eyes")
		unlinked=unlinked or absf(lu.outfit.blink-chen.outfit.blink)>.8
	check(unlinked and absf(lit[0]-lit[1])>.0001,"distinct blink and local adaptation")
	check(shots==[31,131,213] and crew[0].ammo==16 and man.shots==0,"original shots with glass")
	key(KEY_F2)
	print("DUO left shots ",shots," pupils on/off ",before,lit)

func fracture():
	var right=chen.eye_position()
	var left=lu.eye_position()
	var weather=app.weather
	var before=[fixture.light_energy,weather.illumination_at(right),weather.illumination_at(left)]
	for impact_id in ["crack","breach"]:
		for sim in [app.sim,reference]:sim.impact(Night.Pane.AIM,impact_id)
		for i in 30:
			tick_pair()
			if i==4:
				if impact_id=="crack":
					closed_lids()
					var lines=app.effects.signs.find_children("*","GeometryInstance3D",true,false)
					check(lines.size()>0 and lines.all(func(item):return (item.layers & app.camera.cull_mask)==0),"no floating cracks in cutaway")
				check(chen.outfit.blink>.99 and pupil_rays()==0,"Chen eyelids cover both pupils on "+impact_id)
		if impact_id=="crack":check(fixture.light_energy==before[0],"crack has no missing glass")
	check(pupil_rays()==2,"Chen reopens eyes")
	check(fixture.light_energy>before[0] and weather.illumination_at(right)>before[1] and is_equal_approx(weather.illumination_at(left),before[2]),"aperture spill local to right sash")
	check(app.sim.can_hit(man,app.sim.hostiles[0]),"Chen clear through polygon")
	print("DUO window fill intact/breach ",[before[0],fixture.light_energy])

func right_reload():
	for sim in [app.sim,reference]:
		Night.place(sim.hostiles[0],Vector3(4.055,0.,11.8))
		sim.team[1].ammo=1
		sim.team[1].cooldown=.5
	var shots=[]
	var eyes_ok=true
	for i in range(1,220):
		var old=man.shots
		tick_pair()
		if man.shots!=old:shots.append(i)
		if i>=30 and i<=131:sample(i)
		if i in [30,50,70,96,120,155,212] and chen.outfit.blink<.25:
			eyes_ok=eyes_ok and pupil_rays()==2 and app.camera.is_position_in_frustum(chen.eye_position())
		if i==60:
			check(chen.mag_glance>.9 and lu.mag_glance==0. and lu.magazine.position==Vector3.ZERO,"Chen reload only")
			check(chen.outfit.eyes[0].rotation.x>.09 and chen.outfit.eyes[0].rotation.x>lu.outfit.eyes[0].rotation.x+.05,"Chen gaze down only")
			pause_cuts(1)
		if i==73:
			key(KEY_8)
			switches(1,true)
		if i==91:
			key(KEY_V)
			key(KEY_L)
		if i==120:check(man.reload>0. and chen.mag_glance==0.,"Chen refocus")
	check(eyes_ok and framed and views>10,"lens follows eyes and fingertips")
	check(grips.size()>=58 and slides.size()==52 and grips.front()<slides.front() and grips.back()>slides.back(),"grasp and release order")
	check(tracked==102 and closest>.02 and farthest<1.25 and overlaps==0 and max_turn<13. and max_relative<20.,"Chen wrist and pads throughout reload")
	check(shots==[31,131,213] and man.ammo==16,"Chen shot schedule")
	print("DUO right shots ",shots," pads mm ",[closest,farthest]," intersections ",overlaps," peak wrist degrees ",max_turn)

func boarding():
	key(KEY_V)
	check(not app.following and app.camera.get_cull_mask_value(app.effects.SASH_LAYER),"sash restored outside portrait")
	var energy=fixture.light_energy
	var kits=app.sim.kits
	key(KEY_T)
	reference.assign(1,1,"panel")
	var complete=-1
	for i in range(1,118):
		tick_pair()
		if i==35:check(man.interacting and chen.stowed_rifle.visible and not chen.weapon.visible and not lu.stowed_rifle.visible,"working with own gun slung")
		if app.sim.pane.boarded and complete<0:complete=i
	check(complete==97 and app.sim.kits==kits-1 and app.effects.board.visible,"single board installation")
	check(chen.weapon.visible and not chen.stowed_rifle.visible and not app.sim.can_hit(man,app.sim.hostiles[0]) and app.sim.can_hit(crew[0],app.sim.hostiles[0]),"right blocked, left open")
	check(fixture.light_energy<energy,"installed timber limits sky spill")
	print("DUO board tick ",complete," fill ",fixture.light_energy)

func run():
	setup()
	await process_frame
	inspect_actors()
	check_fit()
	left_reload()
	fracture()
	right_reload()
	boarding()
	check(matches,"both vs simulation and groom vs expression at every step")
	app.reset()
	check(app.guards[0]!=lu and app.guards[1]!=chen and app.weather.pane==app.sim.pane and not app.sim.pane.boarded,"reset clears both rigs and window")
	for j in 2:check(app.guards[j].outfit.seconds==0. and app.guards[j].lighting==app.weather,"fresh lighting "+str(j))
	print("SOUTH DUO: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
