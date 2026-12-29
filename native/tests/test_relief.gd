extends "res://tests/test_eyes.gd"
const Ground=Night.Tracks.Ground
var g
var menu

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<16:printerr("RELIEF FAIL ",msg)

func button(at,down=true,which=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.button_index=which
	e.position=at
	e.pressed=down
	app._input(e)

func keyboard():
	key(KEY_F2)
	for reason in ["esc","right","drag","focus","outside"]:
		key(KEY_1)
		await process_frame
		check(menu.box.visible and menu.choices.size()==2 and app.pointer.button==0,"two names "+reason)
		if menu.choices.size()!=2:return
		check(menu.box.get_rect().end.y<=app.hud.bottom.position.y and menu.box.position.x>=0,"anchor")
		var at=menu.rows[0].get_global_rect().get_center()
		match reason:
			"esc":key(KEY_ESCAPE)
			"right":button(at,true,MOUSE_BUTTON_RIGHT)
			"focus":
				button(at)
				app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
				button(at,false)
			"drag":
				button(at)
				var e=InputEventMouseMotion.new()
				e.position=at+Vector2(0.,85.)
				app._input(e)
				button(at,false)
			"outside":button(Vector2(4,4))
		check(not menu.box.visible and g.history.is_empty() and g.relief.active.is_empty() and g.edits.past.is_empty(),"cancel "+reason)
	check(not g.assign(1,0) and not g.assign(1,0,"",0),"automatic dispatch keeps old rules")
	key(KEY_F1)
	key(KEY_1)
	check(menu.choices.size()==1 and menu.choices[0].other==3,"same west post")
	key(KEY_ESCAPE)
	key(KEY_F2)
	app.order(0,1)
	await process_frame
	check(menu.choices.size()==1 and menu.choices[0].other==3,"occupied seat")
	var chosen=menu.rows[0].get_global_rect().get_center()
	button(chosen)
	check(g.history.is_empty(),"press")
	button(chosen,false)
	check(g.relief.contains(3) and g.team[1].slot==1 and g.edits.past.size()==1,"release on name")
	app.revise()
	key(KEY_1)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(g.relief.contains(3) and g.edits.past.size()==1,"keyboard")
	app.revise()
	key(KEY_1)
	g.team[0].hp-=24
	key(KEY_ENTER)
	check(g.relief.active.is_empty() and g.history.is_empty(),"stale hp")
	key(KEY_SPACE)
	key(KEY_SPACE)
	var before=g.edits.capture(g)
	key(KEY_1)
	key(KEY_ENTER)
	check(g.relief.contains(0) and g.relief.contains(1) and g.edits.past.size()==1,"paused group")
	g.team[0].hp-=1
	g.kits-=1
	g.aid.used+=1
	app.revise()
	check(before==g.edits.capture(g) and g.team[0].hp==75. and g.kits==1 and g.aid.used==1,"only reversible state")
	app.revise(true)
	check(not g.relief.contains(0) and g.time==0. and g.team[0].hp==75.,"reject stale redo")
	key(KEY_1)
	key(KEY_ENTER)
	app.revise()
	app.revise(true)
	check(g.relief.contains(0) and g.kits==1 and g.aid.used==1,"redo group without rollback")
	g.team[0].hp-=1.
	key(KEY_SPACE)
	g.tick(STEP)
	check(g.relief.active.is_empty() and g.team[0].station==0,"injury cancels stale redo")
	print("RELIEF input cancellations 5, automatic refusals 2, group undo/redo")

func unique(sim):
	var taken=[]
	for m in sim.team:
		if m.hp<=0 or m.slot<0:continue
		var code=m.goal*2+m.slot
		if code in taken:return false
		taken.append(code)
	return true

func sample(_label,_tick,_plan):pass

func play(label,a,b,pre=-1,mixed=false):
	app.reset()
	g=app.sim
	g.schedule.clear()
	app.toggle()
	if pre>=0:
		check(g.assign(pre,1 if label=="south" else 3),"prepare "+label)
		for i in 1500:
			if not g.team[pre].moving:break
			g.tick(STEP)
		app._sync(STEP)
	if mixed:
		g.team[a].gait="walk"
		g.team[b].gait="crouch"
	g.team[a].sector=2
	g.team[b].sector=1
	g.team[a].reload=.45
	g.team[b].cooldown=.65
	var p=g.relief.offer(g,a,b)
	check(not p.is_empty() and g.relief.confirm(g,p),"start "+label)
	if p.is_empty():return
	check(not g.assign(2 if 2 not in p.ids else 0,p.seats[0][0],"",p.seats[0][1]),"third reservation")
	check(g.relief.offer(g,b,a).is_empty(),"no opposed pair")
	var arrive=[-1,-1]
	var absent=[0,0]
	var steps=[[],[]]
	var min_root=INF
	var min_gun=INF
	var sole=0.
	var foot_count=0
	var max_jump=0.
	var max_angle=0.
	var prior_axis=[null,null]
	var pitch=0.
	var fire_error=0
	var duplicates=0
	var previous=[g.team[p.ids[0]].point,g.team[p.ids[1]].point]
	var handovers=0
	var last_owner=-1
	var line=[]
	for tick in range(1,p.eta[0]+25):
		g.tick(STEP)
		if g.relief.active.is_empty():app._sync(STEP)
		if not unique(g):duplicates+=1
		if g.stair_owner!=last_owner:
			if g.stair_owner>=0:handovers+=1
			last_owner=g.stair_owner
		if tick==1:check(absf(g.team[a].reload-.45+STEP)<.001 and absf(g.team[b].cooldown-.65+STEP)<.001,"clocks")
		line.clear()
		for j in 2:
			var m=g.team[p.ids[j]]
			var w=app.guards[m.id].weapon
			var axis=w.global_basis.x.normalized()
			if prior_axis[j]!=null:max_angle=maxf(max_angle,rad_to_deg(axis.angle_to(prior_axis[j])))
			prior_axis[j]=axis
			var box=w.mesh.get_aabb()
			var center=box.get_center()
			line.append(w.to_global(Vector3(box.position.x,center.y,center.z)))
			line.append(w.to_global(Vector3(box.end.x,center.y,center.z)))
			pitch=minf(pitch,w.global_basis.x.normalized().y)
			if m.station>=0 and (m.moving or not g.DEST[m.station].any(func(q):return q.distance_to(m.point)<.002)):fire_error+=1
			if m.station>=0 and m.point.distance_to(g.DEST[m.goal][m.slot])<.002 and arrive[j]<0:arrive[j]=tick
			var loc=g.DEST[p.seats[j][0]][p.seats[j][1]]
			if not g.team.any(func(guard):return guard.hp>0 and guard.station>=0 and guard.point.distance_to(loc)<.002):absent[j]+=1
			max_jump=maxf(max_jump,previous[j].distance_to(m.point))
			previous[j]=m.point
			for boot in m.feet.boots:
				if not boot.planted:continue
				var at=boot.frame.origin
				foot_count+=1
				var height=Ground.clearance(at,atan2(boot.frame.basis.z.x,boot.frame.basis.z.z))
				sole=maxf(sole,absf(at.y-height))
				if Ground.on_flight(at):
					var n=Ground.stair(at)
					if steps[j].is_empty() or steps[j].back()!=n:
						if not steps[j].has(n):steps[j].append(n)
		min_root=minf(min_root,previous[0].distance_to(previous[1]))
		var pts=Geometry3D.get_closest_points_between_segments(line[0],line[1],line[2],line[3])
		min_gun=minf(min_gun,pts[0].distance_to(pts[1]))
		sample(label,tick,p)
		if tick==47:
			app.toggle()
			app.select(a)
			var state=g.edits.capture(g)
			var pose=app.guards[a].weapon.global_transform
			for code in [KEY_U,KEY_8,KEY_6,KEY_9]:
				key(code)
				g.tick(STEP)
				app._sync(STEP)
			check(g.edits.capture(g)==state and app.guards[a].weapon.global_transform==pose,"pause cameras "+label)
			app.halt()
			check(g.relief.active.is_empty(),"paused cancel")
			app.revise()
			check(g.edits.capture(g)==state,"restore in progress")
			app.toggle()
		if g.relief.active.is_empty():break
	print("RELIEF ",label," ids ",p.ids," eta ",p.eta," arrived ",arrive," gaps ",absent," predicted ",p.gap," root ",min_root," gunAxis ",min_gun," low ",pitch," jump ",max_jump," angle ",max_angle," soles ",foot_count," err ",sole," treads ",steps.map(func(s):return s.size()))
	check(g.relief.active.is_empty() and arrive==p.eta and absent==p.gap,"arrival/gap "+label)
	check(duplicates==0 and fire_error==0,"actual station and reservations "+label)
	check(g.team[a].sector==2 and g.team[b].sector==1 and g.team[a].gait==("walk" if mixed else "rush"),"personal settings")
	check(min_root>.62 and min_gun>.29 and max_jump<.13 and pitch<-.55,"separation and carry "+label)
	check(max_angle<15.,"reload-to-carry angular continuity "+label)
	check(sole<.001 and foot_count>100,"planted soles "+label)
	if p.seats[1][0]==3:
		check(handovers==2 and steps[0]==range(18,0,-1) and steps[1]==range(1,19),"flight sequence")

func interruptions():
	for reason in ["hurt","dead","stop","redirect","medic","flight","rise","wait"]:
		var sim=Night.new()
		sim.schedule.clear()
		sim.toggle()
		var stair=reason in ["flight","rise","wait"]
		if stair:
			sim.assign(3,3)
			while sim.team[3].moving:sim.tick(STEP)
		var other=3 if stair or reason=="medic" else 0
		var p=sim.relief.offer(sim,1,other)
		if reason=="wait":
			sim.assign(2,3)
			while sim.stair_owner<0:sim.tick(STEP)
			check(not sim.relief.confirm(sim,p) and sim.stair_owner==2,"stale route")
			continue
		if not sim.relief.confirm(sim,p):
			check(false,"start "+reason)
			continue
		for i in 1800:
			sim.tick(STEP)
			if stair:
				if sim.stair_owner==(1 if reason=="flight" else 3) and absf(sim.team[sim.stair_owner].point.y-1.6)<.09:break
			elif i==(147 if reason=="medic" else 47):break
		var m=sim.team[1]
		var n=sim.team[other]
		var start=[m.point,n.point]
		match reason:
			"hurt":m.hp-=24.
			"dead":n.hp=0.
			"stop","rise":sim.halt(1)
			"redirect":check(sim.assign(1,2),"redirect")
			"flight":m.hp-=24.
			"medic":
				var patient=sim.team[2]
				patient.hp=76.
				patient.wound={"serial":3,"side":"R","part":"shoulder"}
				check(sim.aid.request(sim,2),"aid overrides relief")
		sim.tick(STEP)
		check(unique(sim) and sim.relief.active.is_empty() and m.point.distance_to(start[0])<.14 and n.point.distance_to(start[1])<.14,"cancel "+reason)
		for i in 1700:
			if not m.moving and not n.moving and sim.aid.patient<0:break
			sim.tick(STEP)
		if reason in ["flight","rise"]:
			var stopped=m if reason=="flight" else n
			check(stopped.point.distance_to(Night.Pace.BASE)>.65 and stopped.point.distance_to(Night.Pace.TOP)>.65 and stopped.slot==-1,"walk clear of flight")
		check(sim.stair_owner<0 and not m.moving and not n.moving and unique(sim),"settle "+reason)
		if reason=="medic":check(sim.aid.used==1 and sim.aid.completed==1 and sim.team[2].hp==100. and n.station==0,"one roll, home")
		elif reason=="redirect":check(m.station==2,"redirected")
		else:
			if reason=="flight":
				check(n.station==1 and n.slot==0 and not sim.assign(1,1,"",0),"replacement already holds original seat")
			check(sim.assign(1,1,"",1 if reason=="flight" else 0),"reissue "+reason)
			for i in 1600:
				if not m.moving:break
				sim.tick(STEP)
			check(m.station==1 and unique(sim),"redeploy "+reason)
		print("RELIEF interrupt ",reason," ",m.station," ",n.station," rolls ",sim.aid.used)

func routes():
	for location in 4:
		for slot in 2:
			var sim=Night.new()
			sim.schedule.clear()
			sim.toggle()
			var ids=[]
			for m in sim.team:
				if m.station==location:ids.append(m.id)
			for id in [0,1,2,3]:
				if ids.size()==2:break
				if id in ids:continue
				sim.assign(id,location)
				for i in 1500:
					if not sim.team[id].moving:break
					sim.tick(STEP)
				ids.append(id)
			var p=sim.relief.offer(sim,ids[slot],ids[1-slot])
			check(not p.is_empty() and sim.relief.confirm(sim,p),"same post "+str([location,slot]))
			if p.is_empty():continue
			var d=INF
			for i in p.eta[0]:
				sim.tick(STEP)
				d=minf(d,sim.team[ids[0]].point.distance_to(sim.team[ids[1]].point))
			check(d>.58 and unique(sim) and sim.relief.active.is_empty(),"same post clear "+str([location,slot,d]))
	print("RELIEF same post both directions × 4")

func recesses():
	# The left landing position lies on the normal upper passing route.
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	for command in [[3,3],[0,2]]:
		check(sim.assign(command[0],command[1]),"place for lower crossing")
		for t in 1300:
			if not sim.team[command[0]].moving:break
			sim.tick(STEP)
	var plan=sim.relief.offer(sim,3,0)
	check(not plan.is_empty() and sim.relief.confirm(sim,plan),"second landing seat")
	if not plan.is_empty():
		var distance=INF
		for i in plan.eta[0]:
			sim.tick(STEP)
			for j in [0,2]:
				distance=minf(distance,sim.team[j].point.distance_to(sim.team[3].point))
		check(distance>.65 and sim.stair_owner<0 and sim.team[0].station==3 and sim.team[3].station==2,"yield on lower landing")
	sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	sim.team[2].gait="crouch"
	plan=sim.relief.offer(sim,3,2)
	check(not plan.is_empty() and sim.relief.confirm(sim,plan),"two guards in corridor")
	if plan.is_empty():return
	var closest=INF
	for t in range(1,plan.eta[0]+1):
		if t==floori(plan.eta[1]*.75):sim.team[2].hp-=24.
		sim.tick(STEP)
		closest=minf(closest,sim.team[2].point.distance_to(sim.team[3].point))
		if sim.relief.active.is_empty() and not sim.team[2].moving:break
	check(closest>.65 and sim.team[2].slot<0 and sim.team[3].slot<0,"separate recesses on injury")
	print("RELIEF recess ",closest)

func engagement():
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	var target=sim.spawn(0,800)
	Night.place(target,Vector3(-11,0,3.4))
	target.stage="street"
	target.hp=9999.
	var p=sim.relief.offer(sim,1,0)
	check(sim.relief.confirm(sim,p),"cover")
	var shots=[[],[]]
	for tick in range(1,p.eta[0]+2):
		sim._support(STEP)
		for j in 2:
			var m=sim.team[j]
			var previous=m.shots
			sim._guard(m,STEP)
			if m.shots!=previous:shots[j].append(tick)
	check(shots[0]==[1,83] and shots[1]==[p.eta[0]],"no firing along path, cover until departure")
	print("RELIEF west fire ",shots)
	sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	for m in sim.team:m.cooldown=90.
	var enemy=sim.spawn(1,18)
	var high=Vector3(1.02,Night.H,Night.UPPER)
	var low=Vector3(1.02,0.,Night.LOWER)
	Night.place(enemy,high.lerp(low,.05))
	enemy.route=[low,low,low,high,Vector3(1.02,Night.H,-4.28)]
	enemy.node=3
	enemy.stage="stairs"
	enemy.heading=PI
	check(sim.relief.confirm(sim,sim.relief.offer(sim,1,2)),"landing cover")
	for tick in 70:
		sim.tick(STEP)
		if sim.team[2].hp<100.:break
	check(sim.team[2].hp==76. and sim.team[2].station==2 and sim.relief.active.is_empty() and sim.team[1].slot<0,"real contact interrupts")
	print("RELIEF injury ",sim.time," ",sim.team[2].hp," ",sim.last_notice)

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	g=app.sim
	menu=app.hud.relief
	await keyboard()
	interruptions()
	routes()
	recesses()
	engagement()
	await play("west",1,0)
	await play("zhou",1,3,-1,true)
	await play("south",1,0,0)
	await play("stairs",3,2,3)
	await play("door",1,3,3)
	print("RELIEF: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
