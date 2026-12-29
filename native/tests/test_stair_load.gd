extends "res://tests/test_eyes.gd"
const G=Night.Tracks.Ground

func routes():
	var total=0
	var error=0.
	for id in 4:
		for style in ["rush","walk","crouch","back","limp"]:
			var g=Night.new()
			g.schedule.clear()
			g.toggle()
			var m=g.team[id]
			if style=="limp":m.hp=42.
			else:m.gait=style
			for post in [3,1,2]:
				var plan=g.plan(m,Night.route_for(post,g.free_slot(id,post)))
				check(g.assign(id,post),"dispatch")
				var t=0
				var sequence=[]
				var ticks=0
				var count=0
				var double_load=0
				var firm=true
				var feet=m.feet.boots
				var previous=[feet[0].planted,feet[1].planted]
				var claims=[feet[0].contacts,feet[1].contacts]
				while m.moving and t<2400:
					g._support(STEP)
					t+=1
					var flight=m.point.y>.01 and m.point.y<3.23
					if flight:
						ticks+=1
						if feet[0].planted and feet[1].planted:double_load+=1
						if not feet[0].planted and not feet[1].planted:firm=false
					for i in 2:
						var b=feet[i]
						if flight and b.planted and not previous[i]:count+=1
						previous[i]=b.planted
						if b.contacts>claims[i] and G.on_flight(b.frame.origin):sequence.append(G.stair(b.frame.origin))
						claims[i]=b.contacts
				error=maxf(error,absf(t*STEP-plan.seconds))
				check(m.station==post and absf(t*STEP-plan.seconds)<=.2,"travel time")
				if post==2:
					check(ticks==0 and sequence.is_empty(),"level route")
					continue
				var expected=range(1,19) if post==1 else range(18,0,-1)
				var interval={"rush":[19,18],"walk":[31,29],"crouch":[34,33],"back":[36,35],"limp":[39,38]}[style][0 if post==1 else 1]
				var cadence=count*3600./maxi(1,ticks)
				check(sequence==expected,"tread order "+str([id,style,post,sequence]))
				check(count==18 and absf(cadence-3600./interval)<3.,"support cadence "+str([id,style,post,count,cadence]))
				check(firm and double_load>=18*2,"load before release")
				total+=sequence.size()
	print("LOAD 60 routes, treads ",total," maximum time error ",error)

func late_gate():
	# Reproduce the *old* 33 s gate pressure independently of the tutorial.
	var sim=Night.new()
	sim.setup_drill(true)
	sim.toggle()
	var kits=sim.kits
	var broken=false
	for i in 3040:
		if not sim.gate_drill and sim.time>=33.:
			sim.gate_drill=true
			var runner=sim.spawn(0,982)
			Night.place(runner,Vector3(.52,0,9.55))
			runner.route=[runner.point,Vector3(runner.slot,0,Night.GATE+.57)]
			runner.node=1
		if i==2280:check(sim.assign(3,3,"gate"),"late support")
		sim.tick(STEP)
		if sim.door<=0.:broken=true
	print("LOAD late gate ",[broken,sim.team[3].hp,sim.finished_work,sim.kits])
	check(broken and sim.team[3].hp==76.,"breach and real contact at old time")
	check(sim.finished_work==1 and sim.kits==kits-1,"one brace and one debit after breach")

func stock_gap():
	var to_rifle=hero.weapon.global_transform.affine_inverse()*hero._head_transform()
	var nearest=INF
	var weights=[]
	for j in shapes.size():weights.append(hero.outfit.face.get_blend_shape_value(j))
	for i in base.size():
		var p=base[i]
		if p.x>-.022 or p.y<1.585 or p.y>1.692 or p.z<.012:continue
		for j in shapes.size():p+=(shapes[j][i]-base[i])*weights[j]
		var v=to_rifle*p
		nearest=minf(nearest,v.distance_to(v.clamp(Vector3(-.385,.0275,-.02),Vector3(-.235,.0525,.02))))
	return nearest

func south():
	load_lids()
	for t in 146:
		step()
		if t not in [12,24,30,41,85,105,131,145]:continue
		var gap=stock_gap()
		print("LOAD cheek ",t," mm ",gap*1000.)
		check(gap>.05 if t in [41,85,105] else gap>.0005 and gap<.004,"cheek contact / lift")

func meeting():
	app.drill=false
	app.reset()
	key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F1)
	key(KEY_4)
	key(KEY_U)
	var g=app.sim
	var m=g.team[0]
	var web=app.guards[0].strap
	var anchored=true
	var turned=false
	var launch=false
	var peak=0.
	var fold=0.
	var gaze=0.
	var contact=false
	for t in 850:
		g.tick(STEP)
		app._sync(STEP)
		if web.web.visible:
			anchored=anchored and web.path[0].is_equal_approx(web.anchors[0]) and web.path[6].is_equal_approx(web.anchors[1]) and web.path[-1].is_equal_approx(web.anchors[2])
			peak=maxf(peak,web.offset.length())
		if not turned and m.point.y<Night.H-.4:
			key(KEY_BACKSPACE)
			turned=true
		if turned and not launch and not m.moving:
			check(m.point.is_equal_approx(Night.Pace.TOP) and g.stair_owner==-1,"release stair before halt")
			for j in 24:
				g.tick(STEP)
				app._sync(STEP)
			check(m.feet.boots[0].planted and m.feet.boots[1].planted,"platform stop")
			key(KEY_J)
			launch=true
		if not launch:continue
		var guest=g.hostiles.filter(func(e):return e.id==301)
		if guest.is_empty():break
		var e=guest[0]
		if e.swing==null or not app.infected.has(e.id):continue
		var f=app.infected[e.id].enemy_face
		if e.swing.weight>.9:
			fold=maxf(fold,f.tailor.pull.length())
			gaze=maxf(gaze,f.iris.get_shader_parameter("gaze").length())
		if e.swing.resolved:
			contact=e.swing.hit and e.swing.target==0
			break
	print("LOAD landing ",[turned,launch,peak,anchored,fold,gaze,contact,m.hp,g.melee_log.size()])
	check(turned and launch and peak>.005 and anchored,"live turn, sling sway and anchors")
	check(fold>.003 and gaze>.01,"close gaze and collar")
	check(contact and m.hp==76.,"walker meets Lu at stair head")

func run():
	setup()
	await process_frame
	south()
	meeting()
	app.queue_free()
	await process_frame
	routes()
	late_gate()
	print("STAIR LOAD: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
