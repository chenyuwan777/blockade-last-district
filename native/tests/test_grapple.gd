extends "res://tests/test_eyes.gd"
const Grip=Night.Grapple
var g

func shift_six():
	var ev=InputEventKey.new()
	ev.keycode=KEY_6
	ev.shift_pressed=true
	ev.pressed=true
	app._unhandled_input(ev)

func install(runner,id=18):
	app.reset()
	g=app.sim
	g.schedule.clear()
	man=g.team[2]
	hero=app.guards[2]
	for soldier in g.team:soldier.cooldown=90.
	var m=g.spawn(0 if runner else 1,id)
	var upper=Vector3(1.02,Night.H,Night.UPPER)
	var foot=Vector3(1.02,0.,Night.LOWER)
	Night.place(m,upper.lerp(foot,.05))
	m.route=[foot,foot,foot,upper,Vector3(1.02,Night.H,-4.28)]
	m.node=3
	m.stage="stairs"
	m.heading=PI
	app.toggle()
	key(KEY_F3)
	shift_six()
	return m

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<24:printerr("GRAPPLE FAIL ",msg)

func snapshot(a,node):
	var values=[g.time,g.melee_serial,g.melee_log.duplicate(true),man.hp,man.ammo,man.get("reaction",{}).duplicate(),man.point,
		a.elapsed,a.extension,a.crouch,a.surface,a.tip,a.reason,a.resolved,a.hit,node._death_time,node._particles.duplicate(true),
		g.tracks.steps,g.tracks.serial,g.tracks.revision,hero.bracing,hero.shielding,hero.outfit.seconds,hero.weapon.transform,hero.field.flinch,hero.eye_position()]
	for actor in [node,hero]:
		values.append_array([actor.transform,actor.model.transform,actor.clock])
		for j in actor.skeleton.get_bone_count():values.append(actor.skeleton.get_bone_pose(j))
	return values

func freeze(a,node):
	key(KEY_SPACE)
	var still=snapshot(a,node)
	var angle=app.camera.global_transform
	for code in [KEY_5,KEY_V,KEY_8,KEY_6]:
		if code==KEY_6:shift_six()
		else:key(code)
		for i in 3:
			app._process(.21)
			node._process(.21)
			app._sync(STEP)
			g.tick(STEP)
		check(snapshot(a,node)==still,"pause preserves health, attack, both skeletons and fall")
	check(angle.is_equal_approx(app.camera.global_transform),"fixed stair angle restored")
	key(KEY_SPACE)

func check_surface(node,a):
	var reach=node.reach
	var gear=g.rain.gear[a.target]
	var rig=hero.skeleton
	var row=reach.ring
	var point=Vector3.ZERO
	for j in row.ids.size():
		var bone=row.ids[j]
		var skin=rig.global_transform*rig.get_bone_global_pose(bone)*hero.outfit.take.skin.get_bind_pose(bone)
		point+=(skin*row.rest[reach.column])*row.weights[j]
	check(a.tip.distance_to(node.contact_surface.vertex(reach.finger))<.0001 and point.distance_to(a.surface)<.0001,"both ends on current meshes")
	var site=row.rest[reach.column]
	# The chest and the shoulder yoke share rows in the uniform mesh.
	var chest=absf(site.x)<.08 and site.z>.08 and site.y>1.28 and site.y<1.46
	var shoulder=absf(site.x)>.17 and site.y>1.41
	check(gear.id==2 and (chest and a.part=="torso" if a.runner else shoulder and a.part=="shoulder"),"selected anatomical panel")
	check(app.camera.is_position_in_frustum(point) and app.camera.is_position_in_frustum(a.tip),"both sides visible in Shift+6")
	check(absf(node.reach.clearance)<.006,"supporting toes over actual tread")
	check(a.tip.distance_to(a.surface)<.006,"reaches clothing at the damage step")

func trial(runner,mode,group):
	var m=install(runner)
	var contact=23 if runner else 30
	var node
	var a
	var camera=app.camera.global_transform
	var result=[]
	var changes=[]
	var arm_peak=0.
	var twist_peak=0.
	var air=0.
	var closest=INF
	var hand_at_start=Vector3.ZERO
	var timing=[]
	var hand_gap=INF
	var target_gap=INF
	var neighbor=g.team[0]
	var npos=neighbor.point
	var last_tip=Vector3.ZERO
	var peak_step=0.
	var flight=[]
	if mode=="interrupt":m.hp=36.
	for i in 67:
		if mode=="leave" and i==10:
			key(KEY_2)
			check(man.moving and man.goal==1,"real order to withdraw")
		if mode=="interrupt" and i==contact-1:man.cooldown=0.
		var hp=man.hp
		g.tick(STEP)
		if i==0:
			node=app.infected[m.id]
			a=m.swing
			hand_at_start=a.aim
			check(g.melee_serial==1 and m.cooldown==Grip.PERIOD and a.target==2,"one commitment to Lin Ye")
		if not node._dying and not m.motion.loaded[0] and not m.motion.loaded[1]:flight.append(i)
		if hp!=man.hp:changes.append([i,hp-man.hp])
		if i<contact and (mode!="interrupt" or i<contact-1):
			check(man.hp==100. and g.melee_log.is_empty() and not man.has("reaction"),"no early damage "+str(i))
		if i<=contact and not node._dying:
			if i>0:peak_step=maxf(peak_step,last_tip.distance_to(a.tip))
			last_tip=a.tip
			if i<contact:closest=minf(closest,a.tip.distance_to(a.surface))
			air=maxf(air,node.reach.clearance)
			result.append([a.surface,a.tip,a.elapsed,node.model.transform,man.point])
		if i==contact:
			var prints=g.tracks.prints.filter(func(mark):return mark.kind=="pounce")
			if runner and mode!="interrupt":
				check(prints.size()==1 and not a.landing.is_empty(),"one mark on the actual landing foot")
				if prints.size()==1:
					var mark=prints[0]
					var toe=mark.p+Vector3(sin(mark.heading),0.,cos(mark.heading))*Night.Tracks.Ground.row_z(10)
					check(mark.person==1000+m.id and mark.foot==a.landing.side and toe.distance_to(a.landing.toe)<.001,"forefoot on the right step")
					check(not mark.rows.is_empty() and mark.rows.all(func(row):return absf(Night.Tracks.surface(row[5])[1]-row[1])<.001),"rows clipped to tread")
			else:check(prints.is_empty(),"no landing stamp before a jump or if interrupted")
			hand_gap=a.tip.distance_to(a.surface)
			target_gap=m.point.distance_to(man.point)
			check(a.resolved and g.melee_log.size()==1 and a.aim==hand_at_start,"resolve once at the committed site")
			if mode=="hold":
				check(a.hit and a.reason=="contact" and man.hp==76. and man.reaction.serial==a.serial,"contact deducts once")
				check_surface(node,a)
			elif mode=="leave":
				check(not a.hit and a.reason in ["range","evaded","miss"] and hand_gap>.25,"hand misses the moving target")
				check(a.tip.distance_to(a.aim)<.038,"miss does not home in")
			else:
				check(not a.hit and a.reason=="interrupted" and node._dying and g.stopped==1 and app.fallen.size()==1,"lethal step cancels the pending swipe")
		if (i+1)%group==0 or i==66:app._sync(mini(i%group+1,group)*STEP)
		if group==1 and i in [8,contact,contact+5]:freeze(a,node)
		if i>=contact:
			if mode=="hold" and i<=contact+23:
				result.append([hero.bracing,hero.shielding,hero.model.transform,hero.eye_position(),hero.weapon.transform])
			if mode=="interrupt":result.append([node._death_time,node.model.transform])
			arm_peak=maxf(arm_peak,hero.bracing)
			twist_peak=maxf(twist_peak,hero.shielding)
		timing.append([man.hp,g.melee_log.size(),m.cooldown])
	check(changes==([[contact,24.]] if mode=="hold" else []),"one health change or none")
	check(g.melee_log.size()==1 and neighbor.hp==100. and neighbor.point==npos and not neighbor.has("reaction"),"no spill onto a neighbor")
	check(camera.is_equal_approx(app.camera.global_transform),"same stair mount")
	check(is_equal_approx(arm_peak,1. if mode=="hold" and not runner else 0.) and is_equal_approx(twist_peak,1. if mode=="hold" and runner else 0.),"only the impacted region reacts")
	if mode!="interrupt":
		check(flight.is_empty() if not runner else not flight.is_empty() and flight.back()<contact,"support holds through recovery and stop")
		check(m.swing==null and a.extension==0. and a.weight==0. and a.crouch==0.,"follow-through completes")
		check(man.get("reaction")==null and hero.bracing==0. and hero.shielding==0.,"returns to guard")
	if mode=="hold":
		check(closest>hand_gap+.001,"final approach")
		check(air>.05 if runner else air<.001,"only runner launches")
	if group==1:print("GRAPPLE ",m.kind," ",mode," aimed ",a.part," ",a.side," step ",contact," ",a.reason," hp ",man.hp," mm hand/actor/peak/air ",[hand_gap*1000.,target_gap*1000.,peak_step*1000.,air*1000.])
	return [changes,timing,result,g.melee_log.duplicate(true)]

func rules():
	var sim=Night.new()
	var subject=sim.team[2]
	var m=sim.spawn(0,44)
	m.stage="stairs"
	Night.place(m,Vector3(1.1,Night.H,-2.44))
	m.heading=PI
	var a=Grip.new(1,m,sim.team,2)
	a.advance(a.contact_at)
	check(a.adjudicate(sim,m)=="contact","standalone anchor")
	var saved=subject.point
	Night.place(subject,saved+Vector3.UP*.61)
	check(a.adjudicate(sim,m)=="range","check height again")
	Night.place(subject,saved)
	subject.hp=0.
	check(a.adjudicate(sim,m)=="target","incapacitated target invalid")
	subject.hp=100.
	sim.team[2]=subject.duplicate()
	check(a.adjudicate(sim,m)=="target","replacement in same slot cannot inherit strike")
	sim.team[2]=subject
	a.pose_sampled=true
	a.shoulder=Vector3(.82,.09,2.5)
	a.surface=Vector3(.82,.11,2.24)
	a.tip=a.surface
	check(a.adjudicate(sim,m)=="blocked","intervening riser despite hand overlap")
	check(Grip.covered(sim,Vector3(1.,3.,-2.5),Vector3(1.,3.6,-2.95)),"upper landing slab")
	check(not Grip.covered(sim,Vector3(.82,.74,2.5),Vector3(.82,.69,2.24)),"above the step")
	a.surface=Vector3(.82,.78,2.25)
	a.shoulder=Vector3(.82,.81,2.4)
	a.tip=a.surface+Vector3.UP*.08
	check(a.adjudicate(sim,m)=="miss","no automatic damage for proximity alone")
	a.resolve(sim,m)
	a.tip=a.surface
	a.resolve(sim,m)
	check(subject.hp==100. and sim.melee_log.size()==1 and not a.hit,"no replay of a missed contact")

func cadence(runner):
	var m=install(runner)
	var starts=[]
	var contacts=[]
	for i in 117:
		var previous=g.melee_serial
		var count=g.melee_log.size()
		g.tick(STEP)
		if i%6==5:app._sync(STEP*6)
		if g.melee_serial>previous:starts.append(i)
		if g.melee_log.size()>count:contacts.append([i,g.melee_log.back().reason])
	check(starts==[0,78],"1.3 seconds between commitments")
	check(contacts.size()==2 and contacts[1][0]-contacts[0][0]==78,"cooldown includes recovery")
	check(man.hp==52. and contacts.all(func(c):return c[1]=="contact"),"two separate hits, 24 each")
	print("GRAPPLE repeat ",m.kind," starts ",starts," contacts ",contacts," hp ",man.hp)

func practice(runner):
	app.drill=false
	app.reset()
	key(KEY_J)
	check(app.sim.hostiles.is_empty(),"practice disabled outside M")
	key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F3)
	shift_six()
	g=app.sim
	var angle=app.camera.global_transform
	key(KEY_K if runner else KEY_J)
	key(KEY_J)
	check(g.rehearsal and g.hostiles.size()==1 and g.stair_guests==1,"one live stair opponent from shortcut")
	if g.hostiles.is_empty():return
	var m=g.hostiles[0]
	check(m.hp==100. and m.kind==("runner" if runner else "walker") and m.stage=="stairs","normal combat stats")
	for i in 130:
		g.tick(STEP)
		if i%3==2:app._sync(3.*STEP)
		if not g.melee_log.is_empty():break
	check(g.melee_log.size()==1 and angle.is_equal_approx(app.camera.global_transform),"one practice action in locked shot")
	if g.melee_log.is_empty():return
	var event=g.melee_log[0]
	print("PRACTICE ",m.kind," time ",g.time," reason ",event.reason," site ",event.part," mm ",event.tip.distance_to(event.point)*1000.," hp ",g.team[2].hp," shots ",g.team[2].shots)
	check(event.reason=="contact" and g.team[2].hp==76. and g.team[2].shots==1,"ordinary guard fires before contact")

func run():
	AudioServer.set_bus_mute(0,true)
	rules()
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for runner in [false,true]:
		for mode in ["hold","leave","interrupt"]:
			var one=trial(runner,mode,1)
			await process_frame
			var six=trial(runner,mode,6)
			check(one[0]==six[0] and one[1]==six[1] and one[3]==six[3],"identical health and contact log "+mode)
			check(one[2]==six[2],"one and six steps produce identical poses "+mode)
			await process_frame
		cadence(runner)
		await process_frame
	for runner in [false,true]:
		practice(runner)
		await process_frame
	print("STAIR GRAPPLE: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
