extends "res://tests/test_eyes.gd"
const Enemy=preload("res://hold/infected.gd")
const Fall=Enemy.Fall
var g
var found={}
var worst_endpoint=0.
var worst_mark=0.
var max_jump=0.

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<22:printerr("IMPACT FAIL ",msg)

func snapshot(node):
	var state=[g.time,g.shot_serial,node.received,node.clock,node._death_time,node.transform,node.model.transform,node.pulses.duplicate(true),node._particles.duplicate(true),node.last_contact.duplicate(true)]
	for i in node.skeleton.get_bone_count():state.append(node.skeleton.get_bone_pose(i))
	for item in node.marks:state.append(item.node.global_transform)
	for item in app.tracers+app.fallen:state.append([item.time,item.node.global_transform])
	for i in 8:state.append(node.enemy_face.faces[0].get_blend_shape_value(i))
	return state

func reverse_view(code):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.shift_pressed=true
	ev.pressed=true
	app._unhandled_input(ev)

func freeze(node,code):
	key(KEY_SPACE)
	var still=snapshot(node)
	for shot_key in [KEY_5,KEY_6,KEY_V,code]:
		key(shot_key)
		var camera=app.camera.global_transform
		for j in 3:
			app._process(.12)
			app._sync(STEP)
			node._process(.12)
		check(still==snapshot(node) and camera.is_equal_approx(app.camera.global_transform),"paused contact and camera "+str(shot_key))
	reverse_view(code)
	var reverse=app.camera.global_transform
	var pos=app.camera.global_position
	if code==KEY_5:check(pos.z>12. and pos.z<15.5,"exterior camera on street side")
	else:check(pos.x>-.1 and pos.x<1.62 and pos.z<Night.LOWER and pos.z>1.8,"inside stair opening")
	check(app.camera.is_position_in_frustum(node.last_contact.to),"reverse angle frames impact")
	key(code)
	reverse_view(code)
	check(still==snapshot(node) and app.camera.global_transform.is_equal_approx(reverse),"frozen reverse angle")
	key(code)
	key(KEY_SPACE)

func install(stairs,runner,id,hp):
	app.reset()
	g=app.sim
	g.schedule.clear()
	for m in g.team:m.cooldown=100.
	g.pane.hit(Night.Pane.AIM,"first")
	g.pane.hit(Night.Pane.AIM,"second")
	g.pane.hit(Vector2(5.08,2.14),"third")
	man=g.team[2 if stairs else 1]
	man.cooldown=0.
	var p=Vector3(1.02,1.62,-.12) if stairs else Vector3(3.48,0.,11.25)
	var target=g.spawn(0 if runner else 1,id)
	var other=g.spawn(1,id+9)
	for m in [target,other]:
		m.thrown=true
		var pos=p if m==target else p+Vector3(-.65,-.19,.3) if stairs else p+Vector3(.68,0.,.14)
		Night.place(m,pos)
		m.stage="stairs" if stairs else "street"
		m.heading=PI
		m.route=[pos,Vector3(pos.x,Night.H,Night.UPPER) if stairs else pos+Vector3.FORWARD*3.]
		m.speed=.21
	target.hp=hp
	app.toggle()
	key(KEY_6 if stairs else KEY_5)
	check(g.can_hit(man,target),"exposed "+str(stairs))
	return [target,other]

func marks_on_body(node):
	for mark in node.marks:
		worst_mark=maxf(worst_mark,mark.node.global_position.distance_to(node.contact_surface.vertex(mark.index)))

func verify_event(node,shot,m):
	var witness=m.duplicate()
	witness.hp=100.
	check(node.identity==m.id and shot.target_id==m.id and node.last_contact==shot,"target and receipt")
	check(shot.direction.is_equal_approx(shot.origin.direction_to(shot.to)) and g.can_hit(man,witness,shot.to),"line through real opening")
	check(shot.vertex>=0 and shot.has("bone"),"real skin vertex")
	if shot.vertex>=0:
		var live=node.contact_surface.vertex(shot.vertex)
		worst_endpoint=maxf(worst_endpoint,live.distance_to(shot.to))
		check(shot.bone==node.contact_surface.label(shot.vertex)[0] and shot.normal.dot(shot.direction)<.03,"visible side and region")
		check(node._particles.back().position==shot.to and node._particles.back().kind=="blood","one contact location")
	check(app.camera.is_position_in_frustum(shot.to),"point framed by fixed camera "+str(shot.to))
	found[shot.part]=found.get(shot.part,0)+1

func course(stairs,runner,id,group):
	var actors=install(stairs,runner,id,36. if stairs else 100.)
	var m=actors[0]
	var neighbor=actors[1]
	var camera=app.camera.global_transform
	var keycode=KEY_6 if stairs else KEY_5
	var node
	var last
	var fired=[]
	var lethal=-1
	var peak=0.
	var trace=[]
	var parts=[]
	var contacts=[]
	for i in 268:
		var before=g.shot_serial
		var hp=m.hp
		g.tick(STEP)
		if i==0:
			node=app.fallen[0].node if m.hp<=0. else app.infected[m.id]
		if g.shot_serial!=before:
			fired.append(i)
			var shot=g.events.back()
			verify_event(node,shot,m)
			parts.append(shot.part+"."+shot.side)
			contacts.append(shot.to)
			check(shot.damage==hp-m.hp and shot.fatal==(m.hp==0.),"applied damage")
			if shot.fatal:
				lethal=i
				check(app.fallen.size()==1 and not app.infected.has(m.id) and node._death_time==0. and node._dying,"fatal hit at exact step")
				man.cooldown=100.
		if (i+1)%group==0:
			app._sync(group*STEP)
			for beam in app.tracers:
				var end=beam.node.global_transform*(Vector3.UP*beam.node.mesh.height*.5)
				worst_endpoint=maxf(worst_endpoint,end.distance_to(beam.shot.to))
				check(beam.node.global_basis.y.is_equal_approx(beam.shot.direction),"rendered direction")
		if group==1 and (i==3 or i==lethal+16 and lethal>=0):freeze(node,keycode)
		if i%4==0:marks_on_body(node)
		if lethal>=0:
			var t=i-lethal
			var head=node.fall.center(node,"Head_2")
			if t>0:
				peak=maxf(peak,head.distance_to(last))
			last=head
			trace.append(head)
			if t==68:
				var min_gap=INF
				var head_gap=0.
				var hips_gap=0.
				var ankle_gap=INF
				for bone in Fall.CONTACTS:
					var point=node.fall.center(node,bone)
					var gap=point.y-node.fall.support(point,Fall.CONTACTS[bone])
					min_gap=minf(min_gap,gap)
					if bone=="Head_2":head_gap=gap
					if bone=="Hips":hips_gap=gap
					if "Foot" in bone:ankle_gap=minf(ankle_gap,gap)
				print("TOUCH ",m.kind," ",m.stage," ",node.fall.contact," head/hip/min mm ",Vector3(head_gap,hips_gap,min_gap)*1000.," peak mm ",peak*1000.)
				check(absf(min_gap)<.001 and head_gap<.09 and hips_gap<.06,"land against scene")
				if stairs:check(ankle_gap<.04,"support from lower body on a separate step")
				check(node.enemy_face.faces[0].get_blend_shape_value(0)>.95,"terminal expression")
				if stairs:check(head.x>-.1 and head.x<1.62,"inside stair flight")
				reverse_view(keycode)
				check(app.camera.is_position_in_frustum(head) and app.camera.is_position_in_frustum(node.contact_surface.joint("Hips")),"settled body stays framed")
				key(keycode)
			if t==74:
				check(node.received==fired.size() and g.stopped==1 and app.fallen.size()==1,"one lethal handoff")
				var terminal=trace.back()
				for j in 23:g.tick(STEP)
				app._sync(23*STEP)
				check(app.fallen.is_empty() and terminal.is_equal_approx(node.fall.center(node,"Head_2")),"one removal no replay")
				break
		if i==10:
			var adjacent=app.infected[neighbor.id]
			check(adjacent.received==0 and adjacent.marks.is_empty() and adjacent.pulses.is_empty() and neighbor.hp==100.,"neighbor untouched")
	max_jump=maxf(max_jump,peak)
	check(camera.is_equal_approx(app.camera.global_transform),"return to locked camera")
	check(fired==([0] if stairs else [0,82,164]) and man.ammo==18-fired.size(),"shot steps and ammo "+str(fired))
	check(lethal>=0 and peak<.135,"continuous fall")
	print("CONTACT ",m.kind," ",m.stage," group ",group," parts ",parts," steps ",fired)
	return [parts,contacts,trace]

func concurrent():
	var target=install(false,false,22,72.)[0]
	var ally=g.team[0]
	ally.station=1
	ally.slot=1
	ally.goal=1
	Night.place(ally,Night.DEST[1][1])
	ally.cooldown=0.
	g.tick(STEP)
	check(g.events.size()==2 and app.fallen.size()==1 and target.hp==0.,"two simultaneous shooters")
	if app.fallen.is_empty():return
	var node=app.fallen[0].node
	var a=g.events[0]
	var b=g.events[1]
	check(a.target_id==target.id and b.target_id==target.id and not a.fatal and b.fatal and b.serial==a.serial+1,"ordered double contact")
	check(node.received==2 and node.pulses.size()==2 and node.marks.size()==2 and g.stopped==1,"retain both first-step impacts")
	var before=snapshot(node)
	node.take_contact(b)
	check(before==snapshot(node),"reject a replay of the lethal shot")
	for i in 5:g.tick(STEP)
	app._sync(STEP*6.)
	check(node.received==2 and is_equal_approx(node._death_time,5.*STEP) and app.tracers.size()==2,"fatality before first display")
	freeze(node,KEY_5)

func joint_error(a,b,bone):
	var j=a.skeleton.find_bone(bone)
	return a.skeleton.get_bone_pose_rotation(j).angle_to(b.skeleton.get_bone_pose_rotation(j))

func regional(runner):
	app.reset()
	g=app.sim
	man=g.team[3]
	man.station=3
	var id=19 if runner else 18
	var data=g.spawn(0 if runner else 1,id)
	data.stage="shop"
	Night.place(data,Vector3(.4,0.,3.5))
	data.heading=0.
	var actor=Enemy.new()
	var clean=Enemy.new()
	for n in [actor,clean]:
		app.add_child(n)
		n.setup(true,Color("827667"),data.kind,id)
		n.step_live(data,STEP)
	var serial=0
	var signs=[]
	for tag in ["arm","leg","torso","torso"]:
		var dir=Vector3.BACK
		if tag=="torso":dir=Vector3(.61 if signs.is_empty() else -.61,0.,.81)
		var origin=data.point+dir*2.+Vector3.UP*1.44
		var shot={"serial":serial,"target_id":id,"part":tag,"side":"L","fatal":false,"origin":origin,"to":data.point+Vector3.UP*1.1,"direction":-dir,"vertex":-1}
		# At a shallower approach the raised arm of this walker crosses
		# the projected chest. The visible limb wins over the intended site.
		if tag=="torso" and not runner and not signs.is_empty():
			var oblique=shot.duplicate()
			oblique.origin=data.point+Vector3(-.86,0.,.51)*2.+Vector3.UP*1.44
			actor.contact_surface.resolve(oblique,g,man,data)
			check(oblique.part=="arm" and oblique.side=="R","raised arm occludes torso")
		actor.contact_surface.resolve(shot,g,man,data)
		print("REGION ",data.kind," intended ",tag," selected ",shot.bone," part ",shot.part," side ",shot.side)
		check(shot.part==tag and shot.vertex>=0,"intended live region "+tag)
		found[shot.part]=found.get(shot.part,0)+1
		var old=actor.received
		actor.take_contact(shot)
		actor.take_contact(shot)
		check(actor.received==old+1,"ignore duplicate while alive")
		for i in 5:
			actor.step_live(data,STEP)
			clean.step_live(data,STEP)
		var primary="UpperArm.L" if tag=="arm" else "mixamorig_LeftLeg" if tag=="leg" else "mixamorig_Spine1"
		var angle=joint_error(actor,clean,primary)
		check(angle>.14 and actor.flinch>.55,"local rotation "+primary+" "+str(angle))
		check(joint_error(actor,clean,"UpperArm.R")<.002 and joint_error(actor,clean,"mixamorig_RightLeg")<.002,"opposite joints unaffected")
		check(actor.enemy_face.faces[0].get_blend_shape_value(0)>clean.enemy_face.faces[0].get_blend_shape_value(0),"face responds")
		if tag=="arm":
			var second=shot.duplicate()
			serial+=1
			second.serial=serial
			actor.contact_surface.resolve(second,g,man,data)
			actor.take_contact(second)
			check(second.side==shot.side and second.part==tag and actor.pulses.size()==2,"same arm twice")
			for j in 3:
				actor.step_live(data,STEP)
				clean.step_live(data,STEP)
			check(joint_error(actor,clean,primary)>angle and joint_error(actor,clean,"UpperArm.R")<.002,"repeat reinforces same side")
		if tag=="torso":
			signs.append(actor.model.position.x-clean.model.position.x)
			check(shot.direction.x*signs.back()>0.,"impulse follows incoming direction")
		if tag=="leg":check(actor.model.position.y<clean.model.position.y-.04,"weight drops on leg hit")
		marks_on_body(actor)
		for i in 40:
			actor.step_live(data,STEP)
			clean.step_live(data,STEP)
		check(actor.pulses.is_empty() and joint_error(actor,clean,primary)<.002 and actor.model.transform.is_equal_approx(clean.model.transform),"returns to live clip without accumulation")
		serial+=1
	check(signs[0]*signs[1]<0.,"reverse approach reverses reaction")
	check(clean.received==0 and clean.marks.is_empty(),"same mesh separate state")
	actor.queue_free()
	clean.queue_free()

func aperture():
	app.reset()
	g=app.sim
	g.schedule.clear()
	app.toggle()
	key(KEY_5)
	man=g.team[1]
	for i in [0,2,3]:g.team[i].cooldown=100.
	var m=g.spawn(1,38)
	Night.place(m,Vector3(4.055,0.,11.24))
	m.heading=PI
	m.speed=0.
	m.thrown=true
	var camera=app.camera.global_transform
	g.tick(STEP)
	g.pane.hit(Night.Pane.AIM,"first")
	g.tick(STEP)
	check(m.hp==100. and g.events.is_empty(),"intact and cracked pane still block")
	g.pane.hit(Night.Pane.AIM,"second")
	g.tick(STEP)
	check(g.events.size()==1 and m.hp==64. and man.ammo==17,"low opening same damage")
	if g.events.is_empty():return
	verify_event(app.infected[m.id],g.events.back(),m)
	check(g.pane.ray(g.events.back().origin,g.events.back().to)=="open","actual contact through missing glass")
	app._sync(STEP*3.)
	g.pane.board()
	for i in 95:g.tick(STEP)
	app._sync(95*STEP)
	check(camera.is_equal_approx(app.camera.global_transform) and m.hp==64. and man.ammo==17 and g.shot_serial==1,"timber blocks further damage and reactions")
	check(app.infected[m.id].received==1 and app.infected[m.id].pulses.is_empty(),"no phantom contact behind timber")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for stairs in [false,true]:
		for runner in [false,true]:
			var id=31 if runner else 18
			var single=course(stairs,runner,id,1)
			await process_frame
			var grouped=course(stairs,runner,id,6)
			check(single==grouped,"grouped trajectory and identical fall")
			await process_frame
	aperture()
	await process_frame
	concurrent()
	await process_frame
	for runner in [false,true]:
		regional(runner)
		await process_frame
	check(found.has("arm") and found.has("leg") and found.has("torso"),"all regions")
	print("IMPACT found ",found," max endpoint / mark / jump mm ",Vector3(worst_endpoint,worst_mark,max_jump)*1000.)
	check(worst_endpoint<.0001 and worst_mark<.0008,"line endpoints and attached scuffs")
	print("IMPACT: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
