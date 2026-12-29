extends "res://tests/test_eyes.gd"
## Full live drill through F3/R. Reconstruct both weighted hand surfaces,
## independently of the target coordinates used by the arm solver.
const Brace=Night.GateBrace
var bar
var probe=[]
var previous=[]
var gap_range=Vector2(INF,0.)
var pin_range=Vector2(INF,0.)
var peak_step=0.
var peak_angle=0.
var collisions=0
var samples=0
var pins=0
var misses=0
var peak_contact=0.
var peak_pin_center=0.
var max_aim=0.
var hold_shots=0
var hold_ammo=0
var projection=true

class Hand:
	var mesh
	var rig
	var vertices:PackedVector3Array
	var weights:PackedFloat32Array
	var bones:PackedInt32Array
	var side
	var wrist
	var pad
	var pin_gap
	var bottom_gap
	var intrusions
	var touch
	var contact

	func _init(actor,s):
		side=s
		mesh=actor.outfit.get_node("LeftHand" if side>0 else "RightHand")
		rig=actor.skeleton
		wrist=rig.find_bone("Index1.L" if side>0 else "Index1.R")
		var a=mesh.mesh.surface_get_arrays(0)
		vertices=a[Mesh.ARRAY_VERTEX]
		weights=a[Mesh.ARRAY_WEIGHTS]
		bones=a[Mesh.ARRAY_BONES]

	func sample(visual,target_world,shape=Brace):
		var matrices:Array[Transform3D]=[]
		for j in mesh.skin.get_bind_count():
			matrices.append(rig.get_bone_global_pose(mesh.skin.get_bind_bone(j))*mesh.skin.get_bind_pose(j))
		var world=rig.global_transform
		var face=visual.timber.global_transform.affine_inverse()
		var bolt=visual.catches[1 if side>0 else 0].global_position
		intrusions=0
		pin_gap=INF
		bottom_gap=INF
		touch=INF
		var target=visual.timber.to_local(target_world)
		for i in vertices.size():
			var p=Vector3.ZERO
			for j in range(i*4,i*4+4):
				if weights[j]>0.:p+=weights[j]*(matrices[bones[j]]*vertices[i])
			var point=world*p
			var q=face*point
			var span=q.abs()-shape.HALF
			if maxf(span.x,maxf(span.y,span.z))<0.:intrusions+=1
			if span.x<=0. and span.z<=0.:
				bottom_gap=minf(bottom_gap,(-shape.HALF.y-q.y)*1000.)
			var d=q.distance_to(target)*1000.
			if d<touch:
				touch=d
				contact=point
			var offset=point-bolt
			if Vector2(offset.x,offset.y).length()<=shape.PIN_RADIUS:
				if -offset.z*1000.<pin_gap:
					pin_gap=-offset.z*1000.
					pad=point
		return world*rig.get_bone_global_pose(wrist)

func start():
	if app.sim.mode!="ready":app.reset()
	if not app.drill:app.switch_drill()
	app.toggle()
	man=app.sim.team[2]
	hero=app.guards[2]
	bar=app.sim.brace
	for j in 38*60:app.sim.tick(STEP)
	app._sync(STEP)
	key(KEY_F3)
	key(KEY_R)
	key(KEY_7)
	check(app.sim.door<100. and app.sim.kits==2 and app.sim.door_worker==2 and app.lower,"F3/R in live drill")
	check(hero.identity==2 and hero.role=="engineer" and hero.rest_error<.001 and hero.outfit.engineer and hero.skeleton.find_child("EngineerTools",true,false)!=null,"Lin kit and bind pose")
	check(hero.outfit.face.mesh==preload("res://sentinel/lin_face.res") and hero.outfit.face.mesh!=app.guards[1].outfit.face.mesh and hero.outfit.skin!=app.guards[1].outfit.skin,"independent Lin head")
	for i in 500:
		app.sim.tick(STEP)
		if man.point.z>5.5 or i%8==0:app._sync(STEP if man.point.z>5.5 else STEP*8.)
		if man.interacting:break
	check(man.interacting and man.elapsed==STEP and man.point==Night.DEST[3][0],"reached gate")
	hold_shots=man.shots
	hold_ammo=man.ammo
	probe=[Hand.new(hero,1.),Hand.new(hero,-1.)]
	previous.clear()

func measure(i):
	var visual=app.effects.braces
	var results=[]
	for j in 2:
		var hand=probe[j]
		var pose=hand.sample(visual,bar.support(hand.side))
		results.append([snappedf(hand.bottom_gap,.01),snappedf(hand.touch,.01),snappedf(hand.pin_gap,.01),hand.intrusions])
		if previous.size()<=j:previous.append(pose)
		var motion=pose.origin.distance_to(previous[j].origin)*1000.
		var turn=rad_to_deg(pose.basis.get_rotation_quaternion().angle_to(previous[j].basis.get_rotation_quaternion()))
		peak_angle=maxf(peak_angle,turn)
		peak_step=maxf(peak_step,motion)
		previous[j]=pose
		collisions+=hand.intrusions
		if i>=15 and (j==0 or i<=51):
			samples+=1
			gap_range=Vector2(minf(gap_range.x,hand.bottom_gap),maxf(gap_range.y,hand.bottom_gap))
			peak_contact=maxf(peak_contact,hand.touch)
			if hand.touch>1.5:misses+=1
			if app.hands_view:projection=projection and app.camera.is_position_in_frustum(hand.contact)
		if i>=79 and j==1:
			pins+=1
			if hand.pin_gap<INF:peak_pin_center=maxf(peak_pin_center,hand.pad.distance_to(bar.pin(hand.side))*1000.)
			pin_range=Vector2(minf(pin_range.x,hand.pin_gap),maxf(pin_range.y,hand.pin_gap))
			projection=projection and hand.pin_gap<INF and app.camera.is_position_in_frustum(hand.pad)
	if i in [15,40,51,69,80,95]:print("BEAM step ",i," gaps/target/pin mm, penetrations ",results)
	if i>=22:
		var forward=hero._head_transform().basis*(hero.outfit.eyes[0].get_parent().basis*hero.outfit.eyes[0].basis.z+hero.outfit.eyes[1].get_parent().basis*hero.outfit.eyes[1].basis.z)
		max_aim=maxf(max_aim,rad_to_deg(forward.angle_to(hero.construction.goal-hero.eye_position())))
	if i in [15,40,55,81]:
		for j in 2:
			var s=2*j-1
			var cable=visual.cables[j]
			var attachment=visual.timber.to_global(Vector3(s*.923,.115,0.))
			check(cable.global_position.distance_to(attachment)<.0001 and cable.to_global(Vector3.UP).distance_to(Vector3(s*.923,2.367,7.489))<.0001,"cable endpoints attached")
	if i in [21,49,84,95]:
		for j in 2:
			var mat=hero.tool_hands[j]
			var loads=mat.get_shader_parameter("work_pressure")
			check((mat.get_shader_parameter("world_to_beam")*bar.beam).is_equal_approx(Transform3D.IDENTITY),"hand material in timber space")
			check(loads.x==1. if j==0 or i<52 else loads.x==0. and loads.y>0. and mat.get_shader_parameter("latch_center").is_equal_approx(bar.pin(-1.)),"load follows support and press")
	check(visual.timber.global_transform.is_equal_approx(bar.beam) and visual.catches[0].global_position.is_equal_approx(bar.pin(-1.)),"actual timber and pin "+str(i))
	check(man.interacting and man.station==-1 and man.target==-1 and man.shots==hold_shots and man.ammo==hold_ammo and not hero.weapon.visible and hero.stowed_rifle.visible and not hero.flash.visible,"both hands occupied "+str(i))

func advance_one():
	app.sim.tick(STEP)
	app._sync(STEP)

func freeze_state():
	var visual=app.effects.braces
	var list=[app.sim.time,app.sim.kits,app.sim.door,man.point,man.shots,man.ammo,man.elapsed,hero.eye_position(),hero.outfit.seconds,hero.outfit.blink,hero.outfit.pupil,hero.outfit.eyes[0].rotation,visual.timber.global_transform,visual.catches[0].global_transform,visual.locked.visible,hero.stowed_rifle.visible]
	for j in hero.skeleton.get_bone_count():list.append(hero.skeleton.get_bone_global_pose(j))
	return list

func pause_and_switch():
	var state=freeze_state()
	key(KEY_SPACE)
	for code in [KEY_7,KEY_8,KEY_7,KEY_8]:
		key(code)
		var shot=app.camera.global_transform
		for j in 5:
			app._process(.17)
			app._sync(STEP)
		check(app.lower and app.hands_view==(code==KEY_8) and app.sim.selected==2,"7/8 follow Lin downstairs")
		check(state==freeze_state() and app.camera.global_transform.is_equal_approx(shot),"both arms, face, latch and camera frozen")
		check(app.camera.is_position_in_frustum(bar.support(1.)) and app.camera.is_position_in_frustum(bar.pin(-1.)),"support and lock framed")
	key(KEY_SPACE)

func complete():
	start()
	var first=bar.beam
	for i in range(1,97):
		if i==15:key(KEY_8)
		if i in [19,41,65,88]:pause_and_switch()
		measure(i)
		check(not bar.secured and app.sim.kits==2 and app.sim.finished_work==0 and not app.effects.braces.locked.visible,"no early commit "+str(i))
		if i==40:check(bar.beam.origin.y>first.origin.y and bar.beam.origin.y<Brace.SEAT.y and bar.pushed==0.,"moving beam before engagement")
		if i==59:check(bar.beam.origin.is_equal_approx(Brace.SEAT) and bar.pushed==0.,"seated before fastening")
		if i==87:check(bar.pushed>0. and bar.pushed<1.,"plunger travel")
		advance_one()
	check(max_aim<3.,"eyes follow visible edge and plunger")
	check(samples==119 and pins==18 and gap_range.x>.05 and gap_range.y<1.6 and misses==0,"two bearing surfaces")
	check(pin_range.x>.05 and pin_range.y<1.2 and peak_pin_center<1.6,"index reaches latch face")
	check(peak_angle<9. and peak_step<30. and projection and collisions==0,"smooth wrists, in frame and clear")
	check(app.sim.kits==1 and app.sim.finished_work==1 and bar.secured and app.effects.braces.locked.visible and not app.sim.repair,"committed once on step 97")
	check(not hero.pressing and hero.tool_hands.all(func(material):return material.get_shader_parameter("work_pressure")==Vector2.ZERO),"pressure released")
	check(man.job=="" and man.goal==2 and not man.interacting and man.moving,"returns to post")
	for i in 30:advance_one()
	check(app.sim.kits==1 and app.sim.finished_work==1 and not hero.stowed_rifle.visible and hero.weapon.visible,"no repeat debit and rifle restored")
	print("BEAM contact samples ",samples," underside mm ",gap_range," target ",peak_contact," pin mm ",pin_range," center ",peak_pin_center," collisions ",collisions," max wrist mm / deg ",[peak_step,peak_angle]," aim deg ",max_aim)

func cancel():
	start()
	for j in 39:advance_one()
	key(KEY_8)
	pause_and_switch()
	check(bar.lift>0. and bar.lift<1.,"redirect mid-lift")
	key(KEY_3)
	check(app.sim.door_worker==-1 and man.goal==2 and not man.interacting and app.sim.kits==2,"F3 worker released")
	for j in 80:
		advance_one()
		check(not bar.secured and app.sim.kits==2 and app.sim.finished_work==0 and not app.effects.braces.locked.visible,"no phantom brace "+str(j))
	check(bar.beam.origin.is_equal_approx(Brace.STORE) and bar.pushed==0. and hero.weapon.visible,"carriage returns to upper stop")

func shop_route(start):
	return [start,Vector3(start.x,0,6.15),Vector3(.74,0,Night.LOWER),Vector3(.74,Night.H,Night.UPPER),Vector3(.74,Night.H,-4.28)]

func blocked():
	start()
	for j in 65:advance_one()
	var blocker=app.sim.spawn(1,994)
	blocker.stage="shop"
	blocker.hp=10000.
	blocker.cooldown=50.
	var here=Vector3(.59,0,Night.GATE-.094)
	blocker.route=shop_route(here)
	blocker.node=1
	key(KEY_8)
	for j in 55:
		Night.place(blocker,here)
		advance_one()
		if j>=17:
			check(man.task=="门洞有人 · 等待" and man.elapsed==Brace.WAIT and app.sim.work==Brace.WAIT and app.sim.kits==2 and not bar.secured and bar.pushed==0. and man.shots==hold_shots and not hero.weapon.visible,"wait with pin out "+str(j))
			if j in [19,38,52]:
				probe[0].sample(app.effects.braces,bar.support(1.))
				probe[1].sample(app.effects.braces,bar.support(-1.))
				check(absf(probe[0].bottom_gap-.67)<.1 and absf(probe[1].pin_gap-.8)<.1,"held contacts while waiting")
			if j==30:
				pause_and_switch()
				check("等待" in app.hud.supply.text,"waiting state in HUD")
	Night.place(blocker,Vector3(.59,0,6.4))
	advance_one()
	check(bar.pushed>0. and not bar.secured and app.sim.kits==2,"resumes final movement after clearance")
	for j in 28:advance_one()
	check(bar.secured and app.sim.kits==1 and app.sim.finished_work==1 and not app.sim.repair,"one kit after wait")

func guard_at_door():
	# An engineer already on the shop post should stay there, even if
	# another guard changed the UI focus while the task was pending.
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	sim.assign(2,3)
	# This flight alone now consumes 324 ticks. Check the approach
	# separately from the original obstruction and work clocks below.
	for i in 456:sim.tick(STEP)
	check(sim.team[2].moving and sim.team[2].station<0,"not at door before last step")
	sim.tick(STEP)
	var guard=sim.team[2]
	check(guard.station==3 and guard.point==Night.DEST[3][0],"already guarding the door")
	sim.door=40.
	sim.focus=2
	sim.assign(2,3,"gate")
	for i in 88:sim.tick(STEP)
	var progress=sim.work
	var blocker=sim.spawn(1,996)
	blocker.stage="shop"
	blocker.cooldown=50.
	var pos=Vector3(.4,0,Night.GATE-.08)
	blocker.route=shop_route(pos)
	blocker.node=1
	var pin=sim.brace.pushed
	for j in 8:
		Night.place(blocker,pos)
		sim.tick(STEP)
	check(pin>0. and pin<1. and sim.brace.pushed==pin and sim.work==progress and sim.kits==2,"late obstruction holds partial travel")
	Night.place(blocker,Vector3(.4,0,6.3))
	for j in 22:sim.tick(STEP)
	check(guard.station==3 and not guard.moving and sim.door==85. and sim.kits==1 and sim.brace.secured,"repair leaves gate guard in place")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	guard_at_door()
	complete()
	await process_frame
	cancel()
	await process_frame
	blocked()
	app.reset()
	check(not app.sim.brace.secured and app.sim.kits==2 and app.sim.brace.beam.origin==Brace.STORE,"clean reset")
	print("GATE: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
