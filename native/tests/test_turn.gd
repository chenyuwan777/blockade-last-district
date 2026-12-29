extends "res://tests/test_grapple.gd"
## Measure the world-space poses, not just navigation yaw. No renderer needed.
const Rail=preload("res://hold/night/stair_rail.gd")

func station(body,p,h):
	var d=(body-p).abs()-h
	return maxf(d.x,maxf(d.y,d.z))

func plate(p):
	# Front carrier, yoke and three adjacent magazine pockets in kit.gd.
	return minf(station(p,Vector3(0.,1.287,.127),Vector3(.173,.158,.0365)),
		minf(station(p,Vector3(0.,1.426,.121),Vector3(.1385,.0445,.0345)),
		station(p,Vector3(0.,1.201,.198),Vector3(.1225,.077,.034))))

func orientations():
	var sk=hero.skeleton
	var result=[hero.weapon.global_basis.orthonormalized().get_rotation_quaternion()]
	for j in [1,4,sk.find_bone("clavicle_r"),57,62]:
		var b=sk.global_basis*sk.get_bone_global_pose(j).basis
		result.append(b.orthonormalized().get_rotation_quaternion())
	return result

func cheek_clearance():
	var local=hero.weapon.global_transform.affine_inverse()*hero._head_transform()
	var nearest=INF
	var fit=hero.rifle_pose.cheek
	var weights=[]
	for j in shapes.size():weights.append(hero.outfit.face.get_blend_shape_value(j))
	for i in base.size():
		var p=base[i]
		if p.x>-.022 or p.y<1.585 or p.y>1.692 or p.z<.012:continue
		for j in shapes.size():p+=(shapes[j][i]-base[i])*weights[j]
		var q=local*p
		nearest=minf(nearest,q.distance_to(q.clamp(fit.LOW,fit.HIGH)))
	return nearest

func path_trial(route):
	app.reset()
	g=app.sim
	g.schedule.clear()
	app.toggle()
	hero=app.guards[0]
	man=g.team[0]
	key(KEY_F1)
	if route=="sight":
		load_lids()
		g.assign(0,1)
		prepare(g)
		man.cooldown=0.
	else:g.assign(0,3)
	app.follow()
	var last=[]
	var peak=[0.,0.,0.,0.,0.,0.]
	var at=0.
	var seated=0.
	var clear=INF
	var shot=-1
	var backed=false
	var predicted=0.
	var start=0
	var curve=[]
	var max_jump=0.
	var sole=[]
	var previous=[false,false]
	var slip=0.
	var delay=0
	for i in 1450:
		if (route=="recall" and i==133) or (route=="door" and man.station==3):
			var post=0 if route=="recall" else 1
			var plan=g.plan(man,Night.route_for(post,g.free_slot(0,post)))
			predicted=plan.seconds
			check(g.assign(0,post),"reverse command")
			check(plan.pivot==18 and man.pivot_left==18,"planned recovery on reversal")
			start=i
			backed=true
		var before=man.point
		var fired=man.shots
		g.tick(STEP)
		app._sync(STEP)
		var web=hero.strap
		var sk=hero.skeleton
		var carrier=hero.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(4)*hero.outfit.take.skin.get_bind_pose(4)
		var inv=carrier.affine_inverse()
		var axes=web.material.get_shader_parameter("across")
		var b=orientations()
		if not last.is_empty():
			for j in b.size():peak[j]=maxf(peak[j],rad_to_deg(b[j].angle_to(last[j])))
		last=b
		seated=maxf(seated,(inv*web.path[6]).distance_to(Vector3(-.153,1.539,-.029)))
		if route=="door":
			for k in web.path.size():
				for edge in [-.015,0.,.015]:
					clear=minf(clear,plate(inv*(web.path[k]+axes[k]*edge)))
		var here=[]
		for j in 2:
			var joint=57 if j==0 else 62
			var pose=sk.global_transform*sk.get_bone_global_pose(joint)*hero.outfit.take.skin.get_bind_pose(joint)
			var center=pose*Vector3(.091 if j==0 else -.091,.002,0.)
			here.append(center)
			if sole:
				var move=center.distance_to(sole[j])
				max_jump=maxf(max_jump,move)
				if man.feet.boots[j].planted and previous[j]:slip=maxf(slip,move)
			previous[j]=man.feet.boots[j].planted
		sole=here
		if route=="door" and i+1 in [77,182]:
			curve.append(man.point.distance_to(before)*60.)
			check(curve.back()<3. and (previous[0] or previous[1]),"slow and planted at apex")
		if i==140 and route=="recall":
			key(KEY_SPACE)
			var frozen=[orientations(),web.path.duplicate(),man.pivot_left,man.progress,man.point,g.tracks.serial]
			for code in [KEY_V,KEY_U,KEY_8,KEY_6]:
				key(code)
				g.tick(STEP)
				app._sync(.1)
				check(frozen==[orientations(),web.path,man.pivot_left,man.progress,man.point,g.tracks.serial],"frozen pivot")
			key(KEY_SPACE)
		if fired!=man.shots:
			shot=i+1
			at=absf(asin(hero.weapon.global_basis.x.normalized().y)-man.pitch)
			check(previous[0] or previous[1],"fire over a real support")
		if route=="sight" and i+1>=142 and i+1<=146:
			var gap=cheek_clearance()
			var mount=hero.rifle_pose.support_hand.target(hero,preload("res://scripts/rifle_pose.gd").hand_frames.L).contact
			var wrist=(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Index1.L"))).origin
			var miss=wrist.distance_to(hero.weapon.global_transform*mount)
			print("TURN seat ",i+1," cheek and support wrist mm ",[gap*1000.,miss*1000.])
			check(gap>.0005 and gap<.004 and miss<.001,"scan and left grip through the first shot")
		if route=="sight" and i>=170:break
		if backed and not man.moving:
			delay=i+1-start
			break
	if route=="sight":check(shot==144 and man.shots==1 and at<.065,"station shot and pitch")
	else:check(backed and delay>0 and absf(delay*STEP-predicted)<=.2,"reversal ETA")
	if route=="door":check(curve.size()==2 and clear>0.,"sling outside front panel")
	check(seated<.0001 and slip<.0002,"keeper and planted soles")
	check(peak[0]<8. and peak[1]<9. and peak[2]<10. and peak[3]<11.,"gun, hip, torso and clavicle")
	check(max_jump<.23 and maxf(peak[4],peak[5])<25.,"returning foot swing")
	print("TURN ",route," deg gun hip chest shoulder soles ",peak," mm swing slip keeper plate ",[max_jump*1000.,slip*1000.,seated*1000.,clear*1000. if route=="door" else null]," corners ",curve," arrival ",[delay*STEP,predicted,shot,rad_to_deg(at)])

func rail_trial(offset,withdraw):
	var m=install(false)
	if offset!=0.:Night.place(m,m.point+Vector3.RIGHT*offset)
	var close=0
	var min_gap=INF
	var max_gap=0.
	var pressure=0.
	var actor
	var active=0
	for i in 60:
		if withdraw and i==10:key(KEY_2)
		g.tick(STEP)
		app._sync(STEP)
		actor=app.infected[m.id]
		var brace=actor.rail
		if brace.weight<=0.:continue
		active+=1
		check(withdraw and m.swing.resolved and not m.swing.hit and m.swing.arm!=brace.side,"free hand after miss")
		var surface=actor.contact_surface
		surface.pose()
		var nearest=INF
		for k in brace.indices:
			var p=surface.vertex(k)
			var rod=Geometry3D.get_closest_point_to_segment(p,Vector3(1.63,.92,2.4),Vector3(1.63,4.16,-2.64))
			nearest=minf(nearest,p.distance_to(rod)-.0365)
		min_gap=minf(min_gap,nearest)
		check(nearest>=0.,"no penetration")
		if brace.weight>.999:
			close+=1
			max_gap=maxf(max_gap,brace.palm_gap)
			pressure=maxf(pressure,actor.enemy_face.tailor.pull.length())
			if close==2:
				var initial=[brace.anchor,brace.gap,actor.enemy_face.tailor.pull]
				freeze(m.swing,actor)
				check(initial==[brace.anchor,brace.gap,actor.enemy_face.tailor.pull],"paused brace")
	check(g.melee_log.size()==1 and man.hp==(100. if withdraw else 76.),"once only")
	if offset==0. and withdraw:
		check(close>=4 and max_gap<.003 and pressure>.0001,"palm settles and collar follows")
	else:check(active==0,"no air support or extra hit")
	check(actor.rail.weight==0.,"release")
	print("TURN rail ",[offset,withdraw,active,close,min_gap*1000. if close else null,max_gap*1000.,man.hp])

func walker():
	var sim=Night.new()
	sim.schedule.clear()
	sim.toggle()
	var m=sim.spawn(1,18)
	m.thrown=true
	var maximum=0.
	var speed=INF
	var count=0
	for j in 440:
		var p=m.point
		var heading=m.heading
		sim._enemy(m,STEP)
		if p.distance_to(m.route[1])<.85:
			count+=1
			speed=minf(speed,p.distance_to(m.point)/STEP)
			maximum=maxf(maximum,absf(rad_to_deg(angle_difference(heading,m.heading))))
		if m.stage=="gate":break
	print("TURN walker ",[count,maximum,speed,m.stage])
	check(m.stage=="gate" and count>20 and maximum<12. and speed<2.4,"walker rounds corner before approach")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for route in ["door","recall","sight"]:
		path_trial(route)
		await process_frame
	for trial in [[0.,true],[-.3,true],[0.,false]]:
		rail_trial(trial[0],trial[1])
		await process_frame
	walker()
	app.queue_free()
	await process_frame
	print("TURN: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
