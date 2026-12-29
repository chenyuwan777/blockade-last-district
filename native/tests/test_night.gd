extends SceneTree
## Pure and scene tests run without a window, audio or player data.
const Night=preload("res://hold/night/watch.gd")
const Pane=Night.Pane
const Tracks=Night.Tracks
const STEP=1./60.
var failures=0
var checks=0

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("NIGHT FAIL ",msg)

func _initialize():call_deferred("run")
func advance(g,n):
	for i in n:g.tick(STEP)

func empty():
	var g=Night.new()
	g.schedule.clear()
	g.toggle()
	return g

func glass():
	var w=Pane.new()
	var start=Vector3(4.055,4.68,5.54)
	var end=Vector3(4.055,1.12,11.78)
	check(w.ray(start,end)=="glass","physical pane intersects line")
	check(w.hit(Vector2(3.67,1.19),"frame")=="frame" and w.phase==0 and w.marks.size()==1,"frame only")
	check(w.hit(Pane.AIM,"one")=="glass" and w.phase==1,"initial crack")
	check(w.hit(Pane.AIM,"one")=="repeat" and w.chips.is_empty(),"idempotent")
	check(w.ray(start,end)=="glass","crack still stops shots")
	w.hit(Pane.AIM,"two")
	check(w.phase==2 and w.chips.size()==24 and w.ray(start,end)=="open","partial opening")
	check(w.hit(Pane.AIM,"again")=="open" and w.phase==2 and w.chips.size()==24,"no ghost pane")
	check(w.material_at(Vector2(5.08,2.14))=="glass","outer glazing remains")
	w.hit(Vector2(5.08,2.14),"three")
	check(w.phase==3 and w.chips.size()==48,"full dropout")
	for i in 600:w.tick(STEP)
	var supports={}
	var frozen=[]
	for c in w.chips:
		supports[c.floor]=supports.get(c.floor,0)+1
		var gap=INF
		for offset in Pane.footprint(c):
			var bottom=c.p+offset-Vector3.UP*c.thick*.5
			var hit=Pane.crossing(bottom+Vector3.UP*.025,bottom-Vector3.UP*.025)
			if not hit.is_empty():gap=minf(gap,bottom.y-hit.p.y)
		check(c.settled and gap>=-.00001 and gap<.00055 and c.p.y>3.24,"mesh support "+str(c.id)+" "+str(gap))
		frozen.append(c.p)
	print("NIGHT surfaces ",supports)
	for label in ["table","sill","wood"]:check(supports.get(label,0)>0,label)
	for i in 600:w.tick(STEP)
	for c in w.chips:check(c.p==frozen[c.id],"resting glass")
	var target=w.chips.filter(func(c):return c.floor=="wood" and not c.large)[0]
	var toe=target.p
	var moved=w.kick(toe,Vector3.BACK)
	check(moved>0 and moved<20 and not target.settled,"localized foot contact")
	check(w.kick(Vector3(0,3.24,0),Vector3.BACK)==0,"distant foot")
	w.board()
	check(w.ray(start,end)=="board" and w.chips.size()==48,"board preserves fragments")
	var sim=empty()
	var m=sim.spawn(1,1)
	Night.place(m,Vector3(4.055,0,11.78))
	var man=sim.team[1]
	check(not sim.can_hit(man,m),"closed pane blocks fire")
	sim.impact(Pane.AIM,"a")
	sim.impact(Pane.AIM,"b")
	check(not sim.can_hit(man,m),"startle inhibits shot")
	man.flinch=0.
	check(sim.can_hit(man,m),"new opening allows fire")
	sim.pane.board()
	check(not sim.can_hit(man,m),"board occludes gun")

func boots():
	var w=Pane.new()
	var marks=Tracks.new()
	marks.contact(0,0,Vector3(-.16,0,7.05),PI,"walk",w)
	marks.contact(0,1,Vector3(.65,0,6.986),PI,"walk",w)
	check(marks.state(0).water==[1.,0.],"one wet foot")
	for i in 8:marks.contact(0,0,Vector3(-.156,0,6.263-.41*i),PI,"walk",w)
	check(marks.state(0).water[0]==0.,"wet sole dries")
	for j in 18:
		var p=Vector3(.42,(j+.5)*.18,2.4-(j+.5)*.28)
		marks.contact(0,j%2,p,PI,"rush",w)
		check(absf(marks.prints.back().p.y-(j+1)*.18)<.001,"tread "+str(j))
	for style in Tracks.STRIDE.keys():
		var before=marks.steps
		marks.travel(0,Vector3(.1,0,3),Vector3(.1,0,3.83),0.,style,w)
		check(marks.steps>before,"gait "+style)

func commands():
	for i in 4:
		var sim=empty()
		if i!=0 and i!=3:sim.assign(3,2)
		check(sim.assign(i,0),"west "+str(i))
		advance(sim,300)
		check(sim.team[i].station==0,"west arrival "+str(i))
		check(sim.assign(i,1),"south "+str(i))
		var shots=sim.team[i].shots
		advance(sim,24)
		check(sim.team[i].station==-1 and sim.team[i].shots==shots,"old post silent")
		advance(sim,244)
		check(sim.team[i].station==1,"south arrival")
		sim.door=40.
		sim.assign(i,3,"gate")
		advance(sim,224)
		var pos=sim.team[i].point
		var n=sim.tracks.steps
		sim.toggle()
		advance(sim,600)
		check(pos==sim.team[i].point and sim.tracks.steps==n,"pause has no phantom steps")
		sim.assign(i,2)
		check(sim.team[i].point==pos and sim.kits==2,"redirect in pause")
		sim.assign(i,3,"gate")
		sim.toggle()
		advance(sim,590)
		check(sim.kits==1 and sim.door==85. and not sim.repair,"complete one gate job "+str(i))
		check(sim.tracks.steps>27,"real foot strikes")
	var g=empty()
	g.assign(1,1,"panel")
	advance(g,12)
	check(g.team[1].interacting and g.team[1].station<0,"board occupies hands")
	g.assign(1,2)
	check(g.kits==2 and not g.team[1].interacting,"cancel before commit")
	g.assign(1,1,"panel")
	advance(g,164)
	check(g.pane.boarded and g.kits==1,"installed once")
	g.assign(0,3)
	g.assign(3,3)
	var queued=false
	# Two serial descents alone now require 2*18*18 ticks.
	for i in 966:
		g.tick(STEP)
		if i==964:check(g.team[0].station!=3 or g.team[3].station!=3,"no premature arrival")
		queued=queued or g.team[0].waiting or g.team[3].waiting
	check(g.team[0].station==3 and g.team[3].station==3,"two arrivals on schedule")
	check(queued and g.team[3].point.y==0 and g.team[0].point.y==0,"stair queue")
	for d in [false,true]:
		var night=Night.new()
		night.setup_drill(d)
		night.toggle()
		if d:
			advance(night,38*60)
			check(night.door<100. and night.gate_impacts>0,"impact from entry street")
			night.assign(3,3,"gate")
			advance(night,52*60+1)
			check(night.kits==1,"drill uses one kit")
		else:advance(night,5401)
		print("NIGHT drill=",d,"  t=",night.time,"  ",night.mode,"  door=",night.door,"  glass=",night.pane.phase,"  marks=",night.tracks.steps)
		check(night.finished(),"90 second end")
		if d:check(night.pane.phase==3 and night.time>=75.,"drill reproducible")

	var active=Night.new()
	active.toggle()
	for i in 5400:
		if i%120==0:
			var n=active.counts()
			active.assign(3,2 if n[2]>0 else 0 if n[0]>n[1] else 1)
		if i==0:active.assign(1,0)
		active.tick(STEP)
	check(active.mode=="won" and active.cursor==72,"normal defense winnable without the drill")
	var a=empty()
	a.assign(0,3)
	advance(a,276)
	var position=a.team[0].point
	a.assign(0,1)
	a.tick(STEP)
	check(a.team[0].point.distance_to(position)<.08,"transit interruption preserves location")

func snapshot(g):
	return [g.time,g.door,g.kits,g.pane.revision,g.pane.chips.size(),g.tracks.serial,g.power,g.hostiles.map(func(m):return m.point),g.team.map(func(m):return [m.point,m.ammo,m.hp])]

func run():
	AudioServer.set_bus_mute(0,true)
	glass()
	boots()
	commands()
	root.size=Vector2i(1000,680)
	var app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	var actor=app.guards[0]
	check(app.sim.mode=="ready" and app.studio==null and app.guards.size()==4,"direct start")
	check(actor.outfit.face.mesh.surface_get_array_len(0)==131432 and actor.rest_error<.001,"real scan on combat rig")
	check(actor.outfit.get_node("Uniform").get_node(actor.outfit.get_node("Uniform").skeleton)==actor.skeleton,"same bones")
	check(app.guards[0].skeleton.find_children("*","Skeleton3D",true,false).is_empty(),"no duplicate skeleton")
	check(app.weather.finishes.size()==5 and app.weather.practicals.size()>=3,"relit materials")
	var lights=app.weather.practicals
	var loc=lights.map(func(l):return l.global_position)
	for material in app.weather.finishes.values():
		check(material.get_shader_parameter("pigment").get_width()>=2048,"2K surface")
	app.switch_drill()
	check(app.drill,"drill selected")
	app.toggle()
	advance(app.sim,1501)
	app._sync(STEP)
	app.toggle()
	var old=snapshot(app.sim)
	for j in 10:
		app.home()
		app.next_room()
		app.select(0)
		app.face_view()
		app.change_floor()
		app.window_view()
		app.cycle_clarity()
		check(lights.all(func(l):return l.is_visible_in_tree()) and loc==lights.map(func(l):return l.global_position),"stable practicals")
		check(old==snapshot(app.sim),"view independent")
	check(app.effects.shard_nodes.size()==24,"geometry matches sim")
	app.lights()
	check(lights.all(func(l):return not l.is_visible_in_tree()) and app.weather.permanent[0].is_visible_in_tree(),"emergency circuit")
	app.lights()
	for size in [Vector2i(1000,680),Vector2i(1280,800),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=size
		await process_frame
		app.hud.refresh()
		var hud=app.hud
		check(hud.top.get_rect().end.x<=hud.briefing.position.x,"top panels "+str(size))
		check(hud.bottom.size.x<=size.x and hud.extra.get_rect().end.x<=size.x,"control bounds "+str(size))
	app.select(0)
	app.preview_post(1)
	check(app.preview_line!=null,"preview")
	app.order(1)
	check(app.sim.team[0].goal==1 and app.preview_line==null,"new command")
	app.study()
	check(app.inspection!=null and app.inspection.lens.current,"studio loads")
	app.study()
	await process_frame
	check(app.camera.current and app.sim.mode=="paused","resume paused")
	app.reset()
	await process_frame
	check(app.sim.tracks.prints.is_empty() and app.sim.pane.phase==0 and app.effects.shard_nodes.is_empty(),"new round clean")
	print("FIRST NIGHT: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
