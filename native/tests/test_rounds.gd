extends "res://tests/test_eyes.gd"
var g

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<20:printerr("ROUNDS FAIL ",label)

func angle():
	return rad_to_deg(asin(hero.weapon.global_basis.x.normalized().y))

func sample(group,enabled=true):
	setup()
	await process_frame
	g=app.sim
	hero.recoil_enabled=enabled
	key(KEY_5)
	for other in g.team:
		if other!=man:other.cooldown=100.
	var result=[]
	var fx=app.shot_fx
	var flash_frames=0
	var start=0.
	var apex=-INF
	var last_end=0.
	for i in 247:
		var old=man.shots
		g.tick(STEP)
		if old!=man.shots:
			var shot=g.events.back()
			check(shot.has("muzzle") and shot.has("port") and shot.port.distance_to(shot.muzzle)>.25,"port and muzzle")
			result.append([i,shot.serial,shot.target_id,man.ammo,g.hostiles[0].hp])
			fx.fire(shot,hero.global_basis)
			check(fx.fired==man.shots and fx.bursts==man.shots,"single delivery")
		if (i+1)%group!=0:continue
		app._sync(STEP*group)
		if hero.flash.visible:
			check(hero._muzzle_light.visible,"light for visible impulse")
			if i<38:flash_frames+=1
		if group==1 and i==30:
			check(hero.flash.visible and man.reload>0.,"last round flash during reload")
			key(KEY_SPACE)
			var state=[hero.weapon.transform,hero.flashes,hero.shot_age,fx.pieces.duplicate(true),hero.last_shot]
			for cut in [KEY_8,KEY_9,KEY_V,KEY_5]:
				key(cut)
				g.tick(STEP)
				app._sync(.08)
				check(state==[hero.weapon.transform,hero.flashes,hero.shot_age,fx.pieces,hero.last_shot],"no replay while paused")
			key(KEY_SPACE)
		if i==130:start=angle()
		if i>130 and i<=136:apex=maxf(apex,angle())
		if i==145:last_end=angle()
	check(flash_frames>=1 and hero.flashes==3,"skipped flash delivered once")
	check(result.map(func(row):return row[0])==[30,130,212],"unchanged cadence")
	if group==1:
		print("KICK ",enabled," start / peak / delta / return ",[start,apex,apex-start,last_end]," last round display frames ",flash_frames)
		if enabled:check(apex-start>=1.2 and apex-start<=2. and absf(last_end-start)<.35,"fast rise slow settle")
		else:check(apex-start<.1,"control barrel")
	check(fx.settled>0 and fx.pieces.any(func(p):return p.kind=="spot"),"first contact leaves world marks")
	print("ROUND group ",group," rounds ",result," pulses ",hero.flashes," marks ",fx.settled)
	app.queue_free()
	await process_frame
	return result

func room():
	setup()
	await process_frame
	g=app.sim
	var fx=app.shot_fx
	for other in g.team:
		if other!=man:other.cooldown=100.
	g.hostiles[0].hp=36.
	for i in 150:
		g.tick(STEP)
		if i%6==5:app._sync(STEP*6)
	check(app.fallen.is_empty() and g.hostiles.is_empty(),"actor removed")
	check(fx.settled>0 and fx.pieces.any(func(p):return p.kind=="spot" and p.surface=="street"),"marks survive cleanup")
	var count=fx.pieces.size()
	key(KEY_V)
	key(KEY_5)
	check(count==fx.pieces.size(),"scene cut does not respawn")
	for sample in [[Vector3(4.,4.8,2.4),Vector3(4.,2.,2.4),"food"],[Vector3(4.,4.8,2.8),Vector3(4.,2.,2.8),"cloth"],[Vector3(4.,5.,5.7),Vector3(4.,5.,6.3),"glass"],[Vector3(1.,3.4,.14),Vector3(1.,0.,.14),"step"],[Vector3(-2.,4.2,1.),Vector3(-1.,4.2,1.),"wall"],[Vector3(-3.,4.5,2.),Vector3(-3.,2.1,2.),"wood"]]:
		var hit=fx.trace(sample[0],sample[1])
		check(not hit.is_empty() and hit.surface==sample[2],"first surface "+sample[2])
	for i in 220:fx.stain({"p":Vector3(0,0,10),"surface":"street","normal":Vector3.UP})
	check(fx.pieces.size()==fx.LIMIT,"bounded world pool")
	app.hud.cycle_blood()
	app.hud.cycle_blood()
	fx.tick(STEP)
	check(fx.mode==0 and fx.pieces.all(func(p):return not p.red),"no blood")
	app.queue_free()
	await process_frame

func crossfire(group):
	setup()
	await process_frame
	g=app.sim
	var peer=g.team[1]
	var target=g.hostiles[0]
	var fx=app.shot_fx
	target.hp=72.
	# Keep the gunner behind intact glass at first.
	man.cooldown=3.
	peer.cooldown=0.
	for i in 12:
		g.tick(STEP)
		if i%group==group-1:app._sync(STEP*group)
	check(fx.fired==0 and fx.bursts==0 and peer.shots==0,"no contact through glass")
	peer.cooldown=3.
	for item in ["first","second"]:g.impact(Night.Pane.AIM,item)
	for i in 24:
		g.tick(STEP)
		if i%group==group-1:app._sync(STEP*group)
	peer.cooldown=.017
	man.cooldown=.017
	peer.ammo=1
	var old=fx.fired
	var old_hits=fx.bursts
	var events=[]
	g.shot_landed.connect(func(event,_shooter,_victim):events.append(event.duplicate()))
	var lit=0
	for i in 6:
		g.tick(STEP)
		if i%group!=group-1:continue
		app._sync(STEP*group)
		if hero.flash.visible and app.guards[1].flash.visible:lit+=1
	var result=[fx.fired-old,fx.bursts-old_hits,man.ammo,peer.ammo,target.hp,g.stopped,app.fallen.size()]
	print("CROSSFIRE ",group," ",result," flashes ",lit)
	check(result==[2,2,0,0,0.,1,1],"single death after two hits")
	check(events.size()==2 and events[0].time==events[1].time and events[0].target_id==events[1].target_id and not events[0].fatal and events[1].fatal,"paired contacts in order")
	check(lit==(3 if group==1 else 1) and man.reload>0. and peer.reload>0.,"both last rounds visible")
	if app.fallen.size()==1:
		var body=app.fallen[0].node
		check(body.received==old_hits+2,"same actor owns both hits")
		body.take_contact(body.last_contact)
		check(fx.bursts==old_hits+2,"no replay on death")
	key(KEY_SPACE)
	key(KEY_F2)
	key(KEY_8)
	app._sync(.15)
	check(fx.fired-old==2 and fx.bursts-old_hits==2,"pause preserves pair")
	var now=g.time
	app.hud.cycle_blood()
	app.hud.cycle_blood()
	check(g.time==now and fx.pieces.all(func(p):return not p.red) and app.fallen.all(func(f):return f.node._particles.all(func(p):return p.kind!="blood")),"suppress spray immediately when paused")
	app.queue_free()
	await process_frame
	return result

func run():
	AudioServer.set_bus_mute(0,true)
	var old=await sample(1,false)
	var one=await sample(1)
	var six=await sample(6)
	check(old==one and one==six,"group invariant gameplay")
	await room()
	var paired=await crossfire(1)
	var grouped=await crossfire(6)
	check(paired==grouped,"same result for simultaneous shots")
	print("ROUNDS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
