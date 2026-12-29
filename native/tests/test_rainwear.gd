extends "res://tests/test_eyes.gd"
## Same incoming field, fixed rig steps, different post occupancy.
const Rain=Night.Rain
var g
var rain
var coat

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("RAINWEAR FAIL ",msg)

func advance(n,group=12):
	for i in n:
		g.tick(STEP)
		if (i+1)%group==0 or i==n-1:app._sync(STEP*mini(group,i%group+1))

func bind():
	g=app.sim
	rain=g.rain
	coat=rain.gear[1]
	hero=app.guards[1]
	man=g.team[1]

func surface_probe(node):
	var a=node.mesh.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var custom=a[Mesh.ARRAY_CUSTOM0]
	check(custom!=null and custom.size()==points.size()*3,"tailored coordinates preserved")
	if custom==null:return
	for i in [0,771,points.size()-1]:
		check(points[i].distance_to(Vector3(custom[3*i],custom[3*i+1],custom[3*i+2]))<.0001,"custom rest point")

func local_rays():
	surface_probe(hero.outfit.get_node("Uniform"))
	surface_probe(hero.outfit.hat.get_node("Shell"))
	var materials=[]
	for suit in rain.gear:
		suit.sample(false)
		suit.active=true
		for layer in [suit.shell,suit.cloth]:
			check(not materials.has(layer.material) and layer.marks.is_empty(),"separate dry material "+str(suit.id))
			materials.append(layer.material)
		for patch in suit.patches:
			# Aim through a particular section of the actual posed strip.
			var i=4 if patch.label=="helmet" else 10 if patch.label in ["left","right"] else 1
			var ring=patch.rings[i]
			var up=patch.rings[i+1]
			var center=ring.points[2].lerp(up.points[2],.29).lerp(ring.points[3],.26)
			var normal=(ring.points[3]-ring.points[2]).cross(up.points[2]-ring.points[2]).normalized()
			var contact={"fraction":1.0001}
			suit.intersect(center+normal*.003,center-normal*.003,contact)
			check(contact.has("receiver") and contact.surface==patch.label,"posed "+patch.label+" on guard "+str(suit.id))
			if not contact.has("receiver"):continue
			contact.position=center
			suit.deposit(contact,{"surface":"wood"})
			var expected=ring.rest[2].lerp(up.rest[2],.29).lerp(ring.rest[3],.26)
			check(expected.distance_to(contact.rest)<.0001,"local hit on "+patch.label)
			if patch.label=="helmet":
				var anchor=suit.shell.mounts.back()
				check(suit.beads.vertices.has(anchor.origin) and anchor.origin.distance_to(expected)<.006,"bead sits on high-resolution helmet")
				check(anchor.basis.y.dot((anchor.origin-Vector3(0.,1.725,-.022)).normalized())>.66,"outward shell normal")
			else:
				var anchor=suit.cloth.mounts.back()
				check(anchor.world(suit.actor.skeleton,suit.actor.outfit.take.skin).distance_to(center)<.0001,"track the deformed triangle")
		suit.sync()
		check(suit.beads.batch.visible_instance_count==1,"raised bead over wet shell")
		check(suit.shell.marks.size()==1 and suit.cloth.marks.size()==3,"helmet and both sleeves independent")
		check(suit.shell.material.get_shader_parameter("rain_count")==1 and suit.cloth.material.get_shader_parameter("rain_count")==3,"shader receives local marks")
		suit.active=false

func frozen():
	var snap=[g.time,g.kits,g.pane.revision,rain.clock,rain.cursor,rain.caught,rain.flights.duplicate(true),rain.impacts.duplicate(true),hero.outfit.seconds,hero.eye_position(),man.ammo,man.shots]
	for suit in rain.gear:
		snap.append(suit.beads.batch.visible_instance_count)
		for layer in [suit.shell,suit.cloth]:
			snap.append([layer.total,layer.marks.duplicate(),layer.material.get_shader_parameter("rain_count"),layer.material.get_shader_parameter("rain_spots")])
	for label in rain.films:
		var f=rain.films[label]
		snap.append([f.hits,f.revision,f.cells.duplicate()])
	return snap

func cuts():
	key(KEY_SPACE)
	var start=frozen()
	for code in [KEY_5,KEY_V,KEY_9,KEY_5,KEY_V,KEY_9]:
		key(code)
		var shot=app.camera.global_transform
		for i in 4:
			app._process(.19)
			app._sync(STEP)
		check(g.selected==1 and frozen()==start,"frozen weather, eyes and all water on cut "+str(code))
		check(shot.is_equal_approx(app.camera.global_transform),"camera stable")
		if code==KEY_9:
			check(app.gear_view and hero.sleeve_camera!=null and app.camera.is_position_in_frustum(hero.equipment_pose().origin),"sleeve inspection")
			check(hero.sleeve_camera==coat.cloth.focus() and app.center.distance_to(hero.equipment_pose().origin)<.0001,"follow the current wettest cluster")
		if code==KEY_V:
			var crown=hero._head_transform()*Vector3(0.,1.842,-.022)
			check(app.portrait and app.camera.is_position_in_frustum(crown) and app.camera.is_position_in_frustum(hero.eye_position()),"eyes and crown framed")
	key(KEY_SPACE)

func totals():
	var result={}
	for name in rain.films:result[name]=rain.films[name].hits
	return result

func captured():
	return {"admitted":rain.admitted,"caught":rain.caught,"hits":coat.hits.duplicate(),"blocked":coat.intercepted.duplicate(),"land":totals()}

func difference(end,start):
	var out=end.duplicate(true)
	for name in out:
		if out[name] is Dictionary:
			for k in out[name]:out[name][k]-=start[name][k]
		else:out[name]-=start[name]
	return out

func compare(label,group):
	app.reset()
	bind()
	check(g.kits==2 and rain.gear.size()==4 and rain.caught==0 and rain.gear.all(func(s):return s.shell.marks.is_empty() and s.cloth.marks.is_empty()),"clean start")
	app.toggle()
	key(KEY_F2)
	key(KEY_5)
	# M's two scheduled strikes. For the comparison start each run with
	# the same wind and no lingering droplets from earlier commands.
	for j in 23*60:g.tick(STEP)
	app._sync(STEP)
	check(g.pane.phase==1 and rain.caught==0,"glass still in place")
	advance(75)
	check(g.pane.phase==2 and not g.pane.boarded,"second strike")
	if label=="empty":key(KEY_3)
	if label=="board":key(KEY_T)
	advance(97)
	check(g.pane.boarded==(label=="board") and g.kits==(1 if label=="board" else 2),"same step 97")
	var wind=rain.wind
	rain.wind=Vector2.ZERO
	advance(85)
	check(rain.flights.is_empty(),"drain old trajectories")
	key(KEY_5)
	key(KEY_X)
	check(g.pane.phase==3,"higher pane drops")
	rain.wind=wind
	var before=captured()
	var cursor=rain.cursor
	var old_clock=hero.outfit.seconds
	advance(300,group)
	if label=="guard":cuts()
	if label!="empty":check(absf(hero.outfit.seconds-old_clock-5.)<.0001,"exactly five seconds of pose time")
	rain.wind=Vector2.ZERO
	advance(60,group)
	var delta=difference(captured(),before)
	delta.samples=rain.cursor-cursor
	print("RAINWEAR ",label," step group ",group," ",delta," marks ",[coat.shell.marks.size(),coat.cloth.marks.size()])
	var sum=delta.caught
	for v in delta.land.values():sum+=v
	check(rain.flights.is_empty() and sum==delta.admitted,"one receiver per drop")
	check(g.kits==(1 if label=="board" else 2) and g.finished_work==(1 if label=="board" else 0),"kit count stable")
	for i in [0,2,3]:
		var suit=rain.gear[i]
		check(suit.cloth.marks.is_empty() and suit.shell.marks.is_empty(),"dry teammate "+str(i))
	return delta

func retreat():
	var sleeve=coat.cloth.marks.duplicate()
	var shell=coat.shell.marks.duplicate()
	if sleeve.is_empty() or shell.is_empty():
		check(false,"live drops on both helmet and uniform")
		return
	var p=hero.eye_position()
	key(KEY_5)
	key(KEY_3)
	key(KEY_9)
	var anchor=hero.sleeve_camera
	check(anchor!=null and app.gear_view,"wet fabric before turn")
	check(coat.beads.batch.visible_instance_count>0,"helmet beads before turn")
	advance(47,2)
	check(anchor==hero.sleeve_camera and app.camera.is_position_in_frustum(hero.equipment_pose().origin),"follow same triangle through turn")
	var yaw=absf(wrapf(hero.rotation.y,-PI,PI))
	check(hero.eye_position().distance_to(p)>1. and yaw>1.,"turn and leave")
	for pair in [[sleeve,coat.cloth],[shell,coat.shell]]:
		var shader_data=pair[1].material.get_shader_parameter("rain_spots")
		var old=pair[0][0]
		var now=pair[1].marks[0]
		check(Vector3(old.x,old.y,old.z)==Vector3(now.x,now.y,now.z) and now.w<old.w and now.w>0.,"dry in place through turn")
		check(shader_data[0]==now,"shader follows bind coordinate")
	advance(14*60,60)
	check(coat.shell.marks.is_empty() and coat.beads.batch.visible_instance_count==0 and not coat.cloth.marks.is_empty(),"shell drains before fabric")
	advance(26*60,60)
	check(coat.cloth.focus()==null and anchor==hero.sleeve_camera,"dry without camera jumping")
	check(coat.shell.marks.is_empty() and coat.cloth.marks.is_empty() and coat.cloth.material.get_shader_parameter("rain_count")==0,"no permanent marks")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	key(KEY_M)
	bind()
	local_rays()
	var empty=compare("empty",6)
	await process_frame
	var board=compare("board",6)
	await process_frame
	var coarse=compare("guard",6)
	await process_frame
	var live=compare("guard",1)
	check(empty.samples==live.samples and board.samples==live.samples and empty.caught==0 and live.caught>0,"same arrivals, empty vs occupied")
	check(coarse==live,"one or six simulation steps per display frame")
	check(board.admitted<live.admitted and board.caught<live.caught,"shielding by timber")
	check(live.admitted==empty.admitted,"occupant does not alter inlet")
	for name in live.land:check(live.land[name]+live.blocked[name]==empty.land[name],"no duplicate landings on "+name)
	check(live.hits.values().all(func(count):return count>0),"live helmet, both sleeves and shoulders")
	retreat()
	app.reset()
	check(app.sim.rain.gear[1].cloth.marks.is_empty(),"reset clears wet kit")
	print("SOUTH RAINWEAR: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
