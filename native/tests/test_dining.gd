extends "res://tests/test_rain.gd"
## Replay the glass and rain together. No screen capture or shared player data.
const MeshSurface=preload("res://hold/night/dining_surface.gd")
func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("DINING FAIL ",msg)

func plane(probe):
	return MeshSurface.trace(Vector3(probe.x,4.6,probe.y),Vector3(probe.x,3.249,probe.y))

func geometry_checks():
	for row in [[4.,2.8,"linen"],[4.,2.4,"food"],[4.15,3.5,"back"],[4.18,3.25,"seat"],[3.86,2.25,"pole"],[4.,5.829,"rail"],[3.5,2.46,"saucer"]]:
		var hit=plane(Vector2(row[0],row[1]))
		check(hit.get("part")==row[2],"mesh "+str(row)+" "+str(hit))
	var r=Rain.new()
	var at=Vector2(3.25,2.905)
	r.films.wood.land(at+Vector2(.065,0.))
	for j in 5:r.films.wood.advance(.1)
	check(r.films.wood.value(at)==0. and r.films.wood.value(at+Vector2(.065,0.))>.1,"no water under foot of table")
	var panes=[Pane.new(),Pane.new(),Pane.new()]
	for i in 3:
		var p=panes[i]
		p.hit(Pane.AIM,"crack")
		p.hit(Pane.AIM+Vector2(.14 if i==1 else 0.,0.),"opening",i!=2)
		check(p.chips.size()==24,"shed core")
	for i in 24:
		var a=panes[0].chips[i]
		check(a.impulse.z<0. and panes[2].chips[i].impulse.z>0.,"incoming vs outgoing")
	check(panes[0].chips[2].impulse!=panes[1].chips[2].impulse,"local impact fan")
	var k=panes[0]
	for j in 150:k.tick(STEP)
	var c=k.chips.filter(func(item):return not item.large and item.floor=="wood")[0]
	var sole=Vector3(c.p.x,Ground.WOOD_TOP,c.p.z)
	check(k.kick(sole+Vector3.UP*.021,Vector3.BACK)==0,"swing above glass")
	check(k.kick(sole,Vector3.RIGHT,sole-Vector3.RIGHT*.09,1,0)>0 and c.v.x>0.,"contact moves only nearby splinters")
	check(k.last_kick.side==0 and k.last_kick.actor==1,"boot identity")
	for i in 400:k.hit(Pane.AIM,str(i))
	check(k.chips.size()==24,"repeated impacts through hole create no shards")

func lamps():
	setup()
	await process_frame
	g=app.sim
	var w=app.weather
	var pt=Vector3(3.95,4.39,2.46)
	var lit=w.illumination_at(pt)
	check(w.transmission(Vector3(3.95,3.68,2.46),w.table_lamp.global_position)==0.,"no pendant through table")
	check(w.table_lamp.shadow_enabled and w.window_fill.shadow_enabled and hero._muzzle_light.shadow_enabled,"shared shadow sources")
	key(KEY_L)
	var dark=w.illumination_at(pt)
	check(dark<lit and not w.table_lamp.visible and w.window_fill.visible,"dining circuit")
	key(KEY_L)
	var actor=app._opponent(g.hostiles[0])
	# The live shooting target is a runner. A second, stationary walker
	# samples the same room during the impulse.
	var walker=g.spawn(0,983)
	walker.speed=0.
	walker.thrown=true
	Night.place(walker,Vector3(4.91,Night.H,4.13))
	var node=app._opponent(walker)
	var dark_pupil=node.pupil
	var fired=[]
	for i in range(1,36):
		var shots=man.shots
		g.tick(STEP)
		app._sync(STEP)
		if man.shots==shots:continue
		fired.append(i)
		var eyes=hero.eye_position()
		check(w.illumination_at(eyes,true)>w.illumination_at(eyes) and hero._muzzle_light.visible,"visible pulse at firing guard")
		print("DINING light ",[lit,dark,w.illumination_at(eyes),w.illumination_at(eyes,true),node.eye_lux,node.pupil])
	check(fired==[31] and w.pulses.is_empty(),"single pulse, no extra shot")
	check(node.room_light==w and node.pupil<dark_pupil and node.eye_lux>0. and actor.room_light==w,"walker's independent iris")
	var frozen=[actor.pupil,node.pupil,w.pulses.duplicate(true)]
	key(KEY_SPACE)
	key(KEY_L)
	key(KEY_5)
	app._sync(.15)
	check([actor.pupil,node.pupil,w.pulses]==frozen,"pause freezes pupil and burst")
	app.queue_free()
	await process_frame

func compare():
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	key(KEY_M)
	key(KEY_SPACE)
	key(KEY_5)
	g=app.sim
	rain=g.rain
	var p=g.pane
	var high=0
	var beads=0
	for j in range(1,3781):
		g.tick(STEP)
		high=maxi(high,rain.flights.size())
		beads=maxi(beads,rain.impacts.size())
		if j in [960,1023,1443,1560,3659,3663,3780]:
			app._sync(STEP)
			var phase=0 if j<1023 else 1 if j<1443 else 2 if j<3663 else 3
			check(p.phase==phase and p.chips.size()==maxi(0,phase-1)*24,"drill timeline "+str(j))
			if phase<2:check(rain.admitted==0,"intact / cracked pane")
	var table=[]
	for c in p.chips:
		check(c.settled and c.p.x<5.91 and c.p.z>.39,"inside room "+str(c.id))
		if c.floor=="table":table.append(c.p.x)
	check(table.size()>1 and table.max()-table.min()>.4,"spread on table")
	check(p.contacts.has("linen") and p.contacts.has("seat") and p.slide_count>0,"non-planar contact")
	check(high<=app.weather.ingress.streaks.instance_count and beads*3<=app.weather.ingress.beads.instance_count,"bounded water draws")
	var age=p.age
	var state=p.chips.duplicate(true)
	key(KEY_SPACE)
	var alt=InputEventKey.new()
	alt.keycode=KEY_5
	alt.alt_pressed=true
	alt.pressed=true
	app._unhandled_input(alt)
	var camera=app.camera.global_transform
	for point in [Vector3(3.95,4.16,2.46),Vector3(4.055,4.44,5.97)]:
		check(app.camera.is_position_in_frustum(point),"table and pane in reverse view")
	for code in [KEY_L,KEY_5,KEY_8,KEY_L]:
		key(code)
		app._sync(.17)
		g.tick(STEP)
	app._unhandled_input(alt)
	check(camera.is_equal_approx(app.camera.global_transform) and p.chips==state and p.age==age,"restored light, glass and camera")
	print("DINING timeline ",[p.contacts,p.slide_count,high,beads,rain.admitted,rain.blocked,rain.caught])
	app.reset()
	if not app.drill:key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F2)
	for j in 3:key(KEY_X)
	g=app.sim
	for i in 150:g.tick(STEP)
	check(g.pane.contacts.has("saucer") and g.pane.contacts.has("back") and g.pane.chips.all(func(c):return c.settled),"manual strike catches plate and canted chair")
	key(KEY_3)
	var hits=[]
	for j in 140:
		var old=g.pane.swept
		g.tick(STEP)
		if old==g.pane.swept:continue
		var hit=g.pane.last_kick
		hits.append(hit.id)
		var piece=g.pane.chips[hit.id]
		check(hit.actor==1 and hit.side in [0,1] and not piece.large and hit.sole.distance_to(hit.center)<=.049+piece.radius,"bar swept through shard")
		check(piece.v.dot(Vector3(hit.velocity.x,0.,hit.velocity.z))>0.,"travel drives contact")
	check(not hits.is_empty() and g.tracks.serial>0,"moving boots sweep actual X debris and leave wet prints")
	check(g.tracks.prints.any(func(mark):return mark.person==1 and mark.wet>.1),"water follows Chen's footsteps")
	print("DINING swept ",hits)
	print("DINING departure ",[g.pane.swept,g.pane.last_kick,g.tracks.serial])
	app.queue_free()
	await process_frame

func run():
	AudioServer.set_bus_mute(0,true)
	geometry_checks()
	await lamps()
	await compare()
	print("DINING: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
