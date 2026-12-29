extends "res://tests/test_eyes.gd"
## No injected glass in the three play-throughs. Separate geometric fixtures
## check narrow misses that are awkward to force with movement orders.
const Lens=preload("res://hold/night/stair_glass.gd")
const Pane=Night.Pane
var snapshot=[]
func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<14:printerr("STAIR GLASS FAIL ",msg)

func shift6():
	var e=InputEventKey.new()
	e.keycode=KEY_6
	e.shift_pressed=true
	e.pressed=true
	app._unhandled_input(e)

func controls(g):
	var s=g.pane.stair
	var w=app.weather
	var now=[g.time,s.tick_id,s.chips.duplicate(true),s.kicks.duplicate(true),s.logbook.duplicate(true),g.pane.chips.size(),g.kits,g.melee_serial]
	key(KEY_SPACE)
	shift6()
	var cam=app.camera.transform
	var point=Vector3(Lens.FACE.get_center().x,Lens.FACE.get_center().y,Lens.Z)
	check(app.camera.is_position_in_frustum(point),"6 reverse sees service glass")
	var light=w.illumination_at(point)
	check(w.stair_light.visible and w.work_strip.visible and not w.stair_battery.visible,"mains")
	key(KEY_L)
	check(w.stair_battery.visible and w.exit_strip.visible and not w.stair_light.visible and not w.work_strip.visible,"battery")
	check(light>w.illumination_at(point),"weaker emergency light")
	for keycode in [KEY_6,KEY_U,KEY_U,KEY_8,KEY_L]:
		key(keycode)
		g.tick(STEP)
		app._sync(.13)
	shift6()
	check(app.camera.transform.is_equal_approx(cam),"same landing angle")
	check([g.time,s.tick_id,s.chips,s.kicks,s.logbook,g.pane.chips.size(),g.kits,g.melee_serial]==now,"paused contacts and time")
	key(KEY_SPACE)

func fixtures():
	for i in 18:
		var at=Vector3(.76,(i+1)*.18,Night.LOWER-(i+.5)*.28)
		var h=Pane.crossing(at+Vector3.UP*.065,at-Vector3.UP*.065)
		check(h.get("part")=="step" and absf(h.p.y-at.y)<.00001,"collision at tread "+str(i+1))
		var glass=Lens.new()
		glass.fracture(Vector3(1.22,3.55,Lens.Z),Vector3.FORWARD)
		var c=glass.chips[0]
		c.p=at+Vector3.UP*(Lens.THICK*.5+Lens.HEIGHT)
		c.basis=Basis(Vector3.RIGHT,-PI*.5)
		c.level=i+1
		c.rest=true
		for y in [.018,.18,-.18]:
			var start=Transform3D(Basis.IDENTITY,at+Vector3.UP*y)
			var end=start.translated(Vector3.BACK*.04)
			glass.sweep(start,end,STEP,1,0)
		check(c.rest and glass.kicks.is_empty(),"no suspended / different step sweep")
		glass.sweep(Transform3D(Basis.IDENTITY,at),Transform3D(Basis.IDENTITY,at+Vector3.BACK*.04),STEP,2,1)
		check(not c.rest and glass.kicks.size()==1,"boot sweeps "+str(i+1))

func route(code,group):
	app.reset()
	if app.drill!=bool(code):key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F3)
	key(KEY_6)
	var g=app.sim
	var s=g.pane.stair
	check(app.effects.lens.visible and s.chips.is_empty(),"intact after restart")
	if code:key(code)
	else:
		key(KEY_2)
		key(KEY_F2)
		key(KEY_1)
	var guard=code==KEY_J and group==1
	var route_end=3800 if guard else 340 if code else 3000
	var frozen=false
	var worst=0.
	var mesh_gap=0.
	var first=-1
	var cut=false
	var pulse=false
	var spring=false
	var drops=0
	for j in route_end:
		if guard and j==2280:
			key(KEY_F4)
			key(KEY_R)
			key(KEY_U)
		g.tick(STEP)
		if guard and g.door_jolt>0. and not spring:
			app._sync(STEP)
			var house=app.building
			if g.door_jolt>=.205:
				pulse=true
				check(Array(house.shutter_flex).min()<-.02 and absf(house.gate.position.z-Night.GATE)<.00001,"slats respond before rails")
			elif g.door_jolt<.154:
				spring=true
				check(absf(house.gate.position.z-Night.GATE)>.002,"delayed gate response")
		if s.event.is_empty():continue
		if first<0:first=j+1
		if s.tick_id<215 or j%group==0 and j>=2280 and j<=2900:
			if j%group==0:app._sync(STEP)
			if group==1:
				check(app.effects.stair_nodes.size()==Lens.LIMIT and not app.effects.lens.visible,"lens swapped")
				for c in s.chips:
					var leaf=app.effects.stair_nodes[c.id]
					if leaf.position!=c.p or not leaf.basis.is_equal_approx(c.basis):
						check(false,"visible fragment "+str(c.id))
					var box=Lens.envelope(c)
					var floor_y=Lens.top(Lens.tread(c.p.z+box.position.z))
					worst=maxf(worst,floor_y-c.p.y-box.position.y)
					if c.rest:mesh_gap=maxf(mesh_gap,c.p.y+box.position.y-floor_y)
			if guard:
				var rain=app.weather.street
				drops=maxi(drops,rain.spray_points.size())
				check(rain.spray_points.size()==rain.spatter.visible_instance_count and rain.spray_points.size()<=rain.hits*4 and rain.spray_points.all(func(p):return p.y>.008 and p.y<.025),"spatter matches ground")
			if guard and app.foot_view and not app.camera.get_cull_mask_value(14):cut=true
		if s.tick_id==12 and code and group==1:
			controls(g)
			frozen=true
		if not guard and s.tick_id>=270:break
	if s.event.is_empty():
		check(false,"live event "+str(code))
		return
	app._sync(STEP)
	var event=s.event
	check(event.from.z>=Lens.Z and event.to.z<=Lens.Z and Lens.FACE.has_point(Vector2(event.hit.x,event.hit.y)),"swept skin vertex")
	check(s.chips.size()==30 and s.active==0 and s.first_rest>0 and s.first_rest<240,"all settle")
	check(worst<.00001 and mesh_gap<.0006,"step shell penetration and gap "+str([worst,mesh_gap]))
	check(s.chips.any(func(c):return c.large and c.drops>0) and s.chips.any(func(c):return c.wall>0),"roll and deflect")
	check(s.logbook.size()<Lens.MAX_LOG and s.kicks.size()<Lens.MAX_LOG,"bounded")
	check(s.chips.all(func(c):return c.rest and absf(c.p.y-.5*Lens.THICK-Lens.top(c.level)-Lens.HEIGHT)<.00001),"flush")
	for item in s.kicks:
		check(not s.chips[item[1]].large and item[3] in [0,1] and absf(item[6].y-Lens.top(item[4]))<.0056,"foot owns kick")
	if code==KEY_J:
		check(s.kicks.any(func(k):return k[2]==1301),"walker kicks own fragments")
		if guard:
			check(pulse and spring and drops>0,"slat response and street impacts")
			print("LENS shutter local / vibration / peak beads ",[pulse,spring,drops])
			check(cut and s.kicks.any(func(k):return k[2]==3),"guard sees and sweeps")
			check(g.pane.chips.size()==48 and g.pane.phase==3 and app.effects.shard_nodes.size()==48,"independent panes")
			key(KEY_6)
			check(app.camera.get_cull_mask_value(14),"rail restored")
		var replay=[first,event,s.logbook.filter(func(row):return row[0]<=260),s.kicks.filter(func(row):return row[0]<=260)]
		if group==1:snapshot=replay.duplicate(true)
		else:check(snapshot==replay,"repeat / 6 steps")
	if code and group==1:check(frozen,"pause test ran")
	print("LENS drill / grouping / strike / source / rest / kicks / pen / gap / hidden rail ",[code,group,first,event.bone,s.first_rest,s.kicks.size(),worst,mesh_gap,cut])

func run():
	AudioServer.set_bus_mute(0,true)
	fixtures()
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for pair in [[KEY_J,1],[KEY_J,6],[KEY_K,1],[0,1]]:
		route(pair[0],pair[1])
		await process_frame
	app.queue_free()
	await process_frame
	print("STAIR GLASS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
