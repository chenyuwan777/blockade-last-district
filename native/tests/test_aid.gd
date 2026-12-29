extends "res://tests/test_grapple.gd"
var medic
var bag

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<=14:printerr("AID FAIL ",label)

func frame():
	g.tick(STEP)
	app._sync(STEP)

func pause_check():
	key(KEY_SPACE)
	var still=[g.time,g.aid.elapsed,g.aid.used,man.hp,app.care.band.fraction,app.care.focus,app.care.roll_frame,bag.body.transform,medic.eye_position(),app.care.contact.duplicate()]
	for cut in [KEY_8,KEY_9,KEY_6]:
		if cut==KEY_6:shift_six()
		else:key(cut)
		for j in 3:
			app._process(.1)
			g.tick(STEP)
			app._sync(.12)
		if cut==KEY_8:check(app.camera.is_position_in_frustum(app.care.focus),"hand frame")
		check(still==[g.time,g.aid.elapsed,g.aid.used,man.hp,app.care.band.fraction,app.care.focus,app.care.roll_frame,bag.body.transform,medic.eye_position(),app.care.contact],"frozen on camera cut")
	key(KEY_SPACE)

func scene():
	key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F3)
	shift_six()
	key(KEY_J)
	g=app.sim
	man=g.team[2]
	medic=app.guards[3]
	bag=medic.outfit.aid_bag
	var aid=g.aid
	for j in 150:
		frame()
		if man.has("wound"):break
	print("INJURY ",g.time," ",man.shots," ",g.melee_log," ",g.mode," ",g.hostiles.size())
	check(man.hp==76. and man.wound.side=="R","J shoulder wound")
	var start=g.time
	key(KEY_Y)
	key(KEY_Y)
	check(aid.patient==2 and g.team[3].station==-1 and aid.serial==1,"left station once")
	for j in 480:
		frame()
		if aid.elapsed>0. or aid.patient==-1:break
	print("AID arrived ",g.time-start," hp ",man.hp," doc ",g.team[3].point," ",g.last_notice)
	check(aid.elapsed>0. and g.team[3].point.distance_to(man.point)<.75,"at the patient")
	if aid.elapsed<=0.:return
	var hp=man.hp
	var shots=g.team[3].shots
	var worst=Vector2.ZERO
	var count=0
	for j in range(1,215):
		if j in [18,55,86,170]:pause_check()
		if j==92:
			key(KEY_SPACE)
			key(KEY_F4)
			key(KEY_3)
			check(aid.patient==-1 and aid.packets.back().discarded and aid.used==1,"opened roll already spent")
			app.revise()
			check(aid.patient==2 and is_same(aid.casualty,man) and aid.used==1 and man.hp==hp and not aid.packets.back().discarded,"undo redirect, never refund roll")
			app.revise(true)
			check(aid.patient==-1 and aid.stocked()==2,"redo cancellation")
			app.revise()
			key(KEY_F3)
			key(KEY_SPACE)
		if j in [36,42,52,78,95,121,160,185,200]:print("AID contact ",j," ",app.care.contact," ",app.care.site)
		if j>=100 and j<=185 and app.care.contact.size()==2:
			count+=1
			worst=worst.max(Vector2(app.care.contact.L,app.care.contact.R))
		if j==42:check(app.care.contact.R<.005,"pinch before extraction")
		if j in [36,70,167]:check(not medic.weapon.visible and medic.stowed_rifle.visible and g.team[3].shots==shots,"hands occupied")
		check(man.hp==hp and aid.used==int(j>=81),"no early healing or duplicate inventory "+str(j))
		if j==214:check(app.care.band.fraction==1.,"wrapped before release")
		frame()
	check(man.hp==hp+24. and aid.completed==1 and aid.used==1 and aid.stocked()==2,"finish once")
	check(app.care.settled and app.care.band.visible and app.care.band.side=="R" and app.care.packets.size()==1,"right arm dressing and one wrapper")
	check(bag.rolls.filter(func(roll):return roll.visible).size()==2,"two packed rolls")
	print("AID peak mm ",worst*1000.," samples ",count," hp ",man.hp)
	check(count==86 and worst.x<.005 and worst.y<.006,"fingertip gaps")
	key(KEY_Y)
	for j in 250:frame()
	check(g.team[3].station==0 and g.team[3].slot==1 and man.hp==hp+24. and aid.used==1,"return home once")
	key(KEY_2)
	for j in 96:frame()
	check(app.care.band.skin==app.guards[2].outfit.take.skin and app.care.band.visible and man.point!=aid.origin,"gauze follows moving sleeve")

func cancel(mode):
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	var a=sim.aid
	var patient=sim.team[2]
	var doc=sim.team[3]
	patient.hp=76.
	patient.wound={"part":"shoulder","side":"L","serial":2}
	a.request(sim,2)
	var after=mode!="before"
	for j in 520:
		sim.tick(STEP)
		if a.elapsed>=(1.65 if after else .97):break
	check(a.patient==2 and a.held and a.opened==after,"held "+mode)
	match mode:
		"patient":sim.assign(2,1)
		"floor":Night.place(doc,doc.point-Vector3.UP*Night.H)
		"dead":doc.hp=0.
		"hit":patient.last_hit=33
		_:sim.assign(3,3)
	for j in 330:sim.tick(STEP)
	check(a.patient==-1 and a.used==int(after) and a.stocked()==(2 if after else 3) and patient.hp==76. and a.completed==0,"abort "+mode)

func run():
	AudioServer.set_bus_mute(0,true)
	for mode in ["before","after","patient","floor","dead","hit"]:cancel(mode)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	scene()
	print("FIELD AID: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
