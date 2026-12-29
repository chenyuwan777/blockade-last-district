extends "res://tests/test_eyes.gd"
## Reuse the one-round south window fixture and compare with a simulation
## which never evaluates a skeleton, camera or material.
const Surface=preload("res://tests/hand_surface.gd")
var probe=Surface.new()
var wrist:int
var elbow:int
var previous:Transform3D
var previous_rel:Transform3D
var max_turn=0.
var max_shift=0.
var max_relative=0.
var max_bend=0.
var overlaps=0
var closest=INF
var farthest=0.
var tracked=0
var stages={}
var grips=[]
var slides=[]
var framed=true
var views=0
var pressure_frames=0

func snapshot_hand():
	var state=[hero.weapon.global_transform,hero.magazine.global_transform,hero.rifle_pose.support_hand.travel]
	var material=probe.hand.material_override
	state.append(material.get_shader_parameter("squeeze"))
	state.append(material.get_shader_parameter("world_to_magazine"))
	for j in hero.rifle_pose.support_hand.joints:state.append(hero.skeleton.get_bone_global_pose(j.id))
	for id in [elbow,wrist]:state.append(hero.skeleton.get_bone_global_pose(id))
	return state

func cross_check(distances):
	# Independent transform path: move mesh triangles to world millimetres,
	# keeping the measured points fixed there. Skip all local bounds.
	var mag=hero.magazine.global_transform
	var space=mag.orthonormalized()
	var parts=hero.magazine.get_meta("audit_parts")
	var best=[INF,INF,INF,INF,INF]
	var query=probe.pieces[0]
	for key in parts:
		var src=hero.magazine.get_node(key).multimesh.mesh.get_faces()
		for item in parts[key].instances:
			var tris=(mag*item[0])*src
			for j in range(0,tris.size(),3):
				for digit in 5:
					var point=space.basis*probe.nearest[digit]+space.origin*1000.
					var d=query.distance_squared(point,tris[j]*1000.,tris[j+1]*1000.,tris[j+2]*1000.)
					best[digit]=minf(best[digit],d)
	for digit in 5:check(absf(sqrt(best[digit])-distances[digit])<.01,"world surface gap "+str(digit))

func motion(i):
	var rig=hero.skeleton
	var local=rig.get_bone_global_pose(wrist)
	var world=rig.global_transform*local
	var rel=hero.weapon.global_transform.orthonormalized().affine_inverse()*world
	var forward=(local.basis*rig.get_bone_global_rest(wrist).basis.inverse()).x
	var axis=local.origin-rig.get_bone_global_pose(elbow).origin
	var bend=rad_to_deg(axis.angle_to(forward))
	max_bend=maxf(max_bend,bend)
	var turn=0.
	var shift=0.
	if i>30:
		turn=rad_to_deg(world.basis.get_rotation_quaternion().angle_to(previous.basis.get_rotation_quaternion()))
		shift=world.origin.distance_to(previous.origin)*1000.
		max_turn=maxf(max_turn,turn)
		max_shift=maxf(max_shift,shift)
		max_relative=maxf(max_relative,rel.origin.distance_to(previous_rel.origin)*1000.)
	previous=world
	previous_rel=rel
	return Vector3(turn,shift,bend)

func phase(i):
	if i<31:return "guard"
	if i<52:return "reach"
	if i<55:return "grasp"
	if i<76:return "pull"
	if i<87:return "hold"
	if i<107:return "return"
	if i<110:return "seated"
	if i<130:return "release"
	return "guard again"

func sample(i):
	var change=motion(i)
	probe.skin()
	var skin=probe.hand.material_override
	var pressure=skin.get_shader_parameter("squeeze")
	if pressure>0.:
		pressure_frames+=1
		var inverse=skin.get_shader_parameter("world_to_magazine")
		check(i>=52 and i<=109 and (inverse*hero.magazine.global_transform).is_equal_approx(Transform3D.IDENTITY),"pressure stays on moving casing "+str(i))
	if i>=55 and i<=106:check(pressure>.99,"loaded grip pressure "+str(i))
	if app.hands_view:
		views+=1
		var space=hero.magazine.global_transform.orthonormalized()
		for pad in probe.pads:
			for id in pad:
				if not app.camera.is_position_in_frustum(space*(probe.positions[id]*.001)):framed=false
	var n=probe.intersections()
	overlaps+=n
	var distances=probe.distances()
	var label=phase(i)
	if not stages.has(label):stages[label]=[0,INF,0.,0,Vector3.ZERO]
	var row=stages[label]
	row[0]+=1
	row[1]=minf(row[1],distances.min())
	row[2]=maxf(row[2],distances.max())
	row[3]+=n
	row[4]=row[4].max(change)
	tracked+=1
	if distances.max()<1.25:grips.append(i)
	if hero.magazine.position.length()>.00001:slides.append(i)
	if i>=52 and i<=109:
		closest=minf(closest,distances.min())
		farthest=maxf(farthest,distances.max())
		var contact=probe.nearest
		check(contact[4].x< -30. and contact[0].x>12. and contact[0].y>contact[1].y and contact[1].y>contact[2].y and contact[2].y>contact[3].y,"thumb opposition and finger ordering at "+str(i))
	if i==80:
		cross_check(distances)
		print("GRIP pads mm index/middle/ring/little/thumb ",distances)
		check(probe.intersections(Vector3(0,0,-6))>0,"deliberate clip detected")
		check(probe.distances(Vector3(0,0,75)).min()>20.,"deliberate missed grip detected")
	if i==30 or i==131:check(distances.min()>30.,"hand clears magazine at guard")

func run():
	setup()
	await process_frame
	wrist=hero.skeleton.find_bone("Index1.L")
	elbow=hero.skeleton.find_bone("LowerArm.L")
	probe.setup(hero)
	var mat=probe.hand.material_override
	check(mat!=hero.outfit.get_node("RightHand").material_override and mat.get_shader_parameter("sections").size()==4 and not mat.shader.get_shader_uniform_list().is_empty(),"live left hand material")
	check(probe.pieces.size()==28 and probe.indices.size()>30000 and probe.pads.all(func(ids):return ids.size()>15),"complete live mesh and all five pads")
	var shots=[]
	var matched=true
	for i in range(1,220):
		var old=man.shots
		step()
		if i==31 or i==61:key(KEY_8)
		if i==60:key(KEY_8)
		if man.shots!=old:shots.append(i)
		matched=matched and combat(app.sim)==combat(reference)
		if i>=30 and i<=131:sample(i)
		if i==30 or i==92:
			var before=snapshot_hand()
			key(KEY_V)
			key(KEY_V)
			if i==92:key(KEY_8)
			check(before==snapshot_hand(),"no jump on live V cut "+str(i))
		if i==60:
			var before=snapshot_hand()
			cut_and_pause()
			check(before==snapshot_hand(),"all fingers and wrist remain frozen across L, V and pause")
		if i==82:
			var before=snapshot_hand()
			var shot=app.camera.global_transform
			app.toggle()
			for j in 8:
				app._process(.2)
				app._sync(.2)
				check(shot.is_equal_approx(app.camera.global_transform) and snapshot_hand()==before,"hand camera and articulation frozen "+str(j))
			app.toggle()
		if i==83:check(max_turn<13. and max_relative<20. and man.reload==reference.team[0].reload,"first resumed tick has continuous wrist and timing")
		if i==132:key(KEY_L)
	for label in stages:print("GRIP ",label," ticks / pad min mm / max mm / overlaps / peak (turn deg, shift mm, bend deg) ",stages[label])
	print("GRIP wrist turn deg / travel mm / relative mm / bend deg ",[max_turn,max_shift,max_relative,max_bend])
	if not grips.is_empty() and not slides.is_empty():
		print("GRIP contact ",grips.front(),"-",grips.back()," displacement ",slides.front(),"-",slides.back()," shots ",shots)
	check(pressure_frames>=52 and mat.get_shader_parameter("squeeze")==0.,"pressure fades back to zero")
	check(tracked==102 and stages.size()==9 and overlaps==0,"all triangles clear the 28 magazine parts throughout reload")
	check(framed and views==100,"hand view keeps all five pads framed through reload")
	check(closest>.02 and farthest<1.25,"five pads stay near the real surface")
	check(grips.size()>=58 and grips.back()-grips.front()+1==grips.size(),"continuous contact")
	check(slides.size()==52 and not grips.is_empty() and slides.front()-grips.front()>=2 and grips.back()-slides.back()>=2,"grip before extraction and hold until seated")
	check(max_turn<13. and max_shift<29. and max_relative<20. and max_bend<40.,"bounded wrist pose and motion")
	check(matched and shots==[31,131,213] and man.ammo==16,"unchanged timing and ammunition")
	print("SOUTH HAND: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
