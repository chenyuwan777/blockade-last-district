extends "res://tests/test_gate.gd"
## One continuous F4 deployment with real hand, sleeve and bag geometry.
var pack
var sleeve
var v:PackedVector3Array
var w:PackedFloat32Array
var b:PackedInt32Array
var ids=PackedInt32Array()
var faces=PackedInt32Array()
var posed=PackedVector3Array()
var stairs_gap=INF
var work_gap=INF
var travel_gap=INF
var max_swing=0.
var peak_after_stop=0.
var climb=0
var measured=0
var anchored=true
var gate_cuts=0
var tracked_frames=0
var camera_step=0.
var slam_frames=0
var eyelids_sampled=false
var independent=[false,false,false,false]

func prepare_actor():
	man=app.sim.team[3]
	hero=app.guards[3]
	bar=app.sim.brace
	pack=hero.outfit.aid_bag
	check(hero.identity==3 and hero.role=="medic" and hero.outfit.medic and hero.rest_error<.001,"medic live rig")
	check(hero.outfit.face.mesh==preload("res://sentinel/zhou_face.res") and hero.outfit.skin.get_shader_parameter("age")==.19 and hero.outfit.skin.get_shader_parameter("beard")==.11,"young Zhou face")
	check(pack.get_parent().get_parent().bone_name=="Hips" and pack.straps.size()==2,"pelvis and straps")
	check(pack.body.find_children("RolledGauze","MeshInstance3D",true,false).size()==3,"three physical rolls")
	for i in 4:
		var a=app.guards[i]
		check(a.lighting==app.weather and a.outfit.take.rig==a.skeleton,"lighting and rig "+str(i))
		for j in range(i):
			var other=app.guards[j]
			check(a.field!=other.field and a.outfit.skin!=other.outfit.skin and a.outfit.face.mesh!=other.outfit.face.mesh and a.outfit.irises!=other.outfit.irises and a.rifle_pose.support_hand!=other.rifle_pose.support_hand,"no shared face, expression or hand state")
	load_lids(8)
	check_fit()
	# Check the real tube winding on both slopes and the exposed upper rim.
	for roll in pack.body.find_children("RolledGauze","MeshInstance3D",true,false):
		var bottom=roll.get_parent().position.y+roll.mesh.get_aabb().position.y
		check(absf(bottom+.0545)<.00001,"gauze rests on padded floor")
		var elastic=roll.get_parent().get_node("Elastic")
		var bore=INF
		for q in elastic.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			bore=minf(bore,Vector2(q.x,q.z).length())
		check(bore>=.0319,"wrap does not cap the roll")
		var surface=roll.mesh.surface_get_arrays(0)
		var points=surface[Mesh.ARRAY_VERTEX]
		var normals=surface[Mesh.ARRAY_NORMAL]
		var directions=true
		for i in points.size():
			var radial=Vector3(points[i].x,0.,points[i].z)
			if absf(normals[i].y)<.01:
				var side=-1. if radial.length()<.01 else 1.
				directions=directions and normals[i].dot(radial.normalized())*side>.99
			else:directions=directions and normals[i].y>0.
		check(directions,"open gauze, outer wall and lip")
	var stitches=0
	for mesh in pack.body.get_children():
		if not mesh is MultiMeshInstance3D or mesh.name!="pole6":continue
		for box in mesh.get_meta("audit_bounds"):
			if absf(absf(box.get_center().x)-.108)<.0001 and box.end.z>.0605:stitches+=1
	check(stitches==32,"sewn edges proud of both outer tapes")
	# Confirm the conservative test enclosure contains every actual bag part.
	var seen=0
	var bounds=AABB(-pack.HALF,pack.HALF*2.).grow(.0001)
	for item in pack.body.find_children("*","GeometryInstance3D",true,false):
		var relative=pack.body.global_transform.affine_inverse()*item.global_transform
		var boxes=item.get_meta("audit_bounds") if item is MultiMeshInstance3D else [item.mesh.get_aabb()]
		for box in boxes:
			var volume=relative*box
			if not bounds.encloses(volume):check(false,"bag bounds "+str(volume))
			seen+=1
	check(seen>300,"full pouch, hardware and dressings inside test volume")
	sleeve=hero.outfit.get_node("Uniform")
	var a=sleeve.mesh.surface_get_arrays(0)
	v=a[Mesh.ARRAY_VERTEX]
	b=a[Mesh.ARRAY_BONES]
	w=a[Mesh.ARRAY_WEIGHTS]
	posed.resize(v.size())
	var arms={}
	for side in ["L","R"]:
		for label in ["LowerArm.","Index1."]:arms[hero.skeleton.find_bone(label+side)]=true
	var used={}
	for i in v.size():
		for k in range(i*4,i*4+4):
			if w[k]>0. and arms.has(b[k]):
				used[i]=true
				break
	var triangles=a[Mesh.ARRAY_INDEX]
	var vertices={}
	for i in range(0,triangles.size(),3):
		if used.has(triangles[i]) or used.has(triangles[i+1]) or used.has(triangles[i+2]):
			for j in 3:
				faces.append(triangles[i+j])
				vertices[triangles[i+j]]=true
	ids=PackedInt32Array(vertices.keys())
	check(ids.size()>10000 and faces.size()>30000,"forearms and cuffs")
	print("MEDIC enclosure covers ",seen," parts, sleeve vertices / triangles ",[ids.size(),faces.size()/3])

func clearance():
	# Evaluate the current skeleton directly to avoid deferred attachments.
	var rig=hero.skeleton
	var bag=rig.get_bone_global_pose(1)*pack.get_parent().transform*pack.transform*pack.body.transform
	var matrices:Array[Transform3D]=[]
	for j in sleeve.skin.get_bind_count():
		matrices.append(rig.get_bone_global_pose(sleeve.skin.get_bind_bone(j))*sleeve.skin.get_bind_pose(j))
	var inv=bag.affine_inverse()
	for i in ids:
		var point=Vector3.ZERO
		for j in range(4*i,4*i+4):
			if w[j]>0.:point+=w[j]*(matrices[b[j]]*v[i])
		posed[i]=inv*point
	var gap=INF
	var half=pack.HALF
	for i in range(0,faces.size(),3):
		var a=posed[faces[i]]
		var x=posed[faces[i+1]]
		var y=posed[faces[i+2]]
		var low=a.min(x).min(y)
		var high=a.max(x).max(y)
		# Each triangle is inside this box, giving a conservative lower bound.
		var sep=(low.max(-high)-half).max(Vector3.ZERO)
		gap=minf(gap,sep.length_squared())
	measured+=1
	return sqrt(gap)*1000.

func bag_state():
	return [pack.shift,pack.velocity,pack.body.transform,pack.straps[0].transform,pack.straps[1].transform,pack.previous,pack.previous_velocity]+freeze_state()

func observe():
	for j in 2:
		var belt=pack.straps[j].transform
		anchored=anchored and belt.origin.distance_to(pack.anchors[j])<.00001 and (belt*Vector3.UP).distance_to(pack.body.transform*pack.loops[j])<.00001
	max_swing=maxf(max_swing,pack.shift.length()*1000.)
	if absf(pack.shift.x)>=.011 or pack.shift.z<=-.009 or pack.shift.z>=.004 or pack.shift.y<=-.009 or pack.shift.y>=.008:slam_frames+=1
	if not eyelids_sampled and hero.outfit.blink>.995:
		closed_lids()
		eyelids_sampled=true
	for i in 4:
		if app.guards[i].outfit.blink<.8:continue
		var others=0.
		for j in 4:
			if j!=i:others=maxf(others,app.guards[j].outfit.blink)
		if others<.3:independent[i]=true

func framed_bag():
	var frame=hero.skeleton.global_transform*hero.skeleton.get_bone_global_pose(1)*pack.get_parent().transform*pack.transform*pack.body.transform
	if not app.gear_view or not frame.is_equal_approx(hero.equipment_pose()):return false
	if frame.basis.z.dot(frame.origin.direction_to(app.camera.position))<.45:return false
	var bounds=AABB(-pack.HALF,2.*pack.HALF)
	for corner in 8:
		if not app.camera.is_position_in_frustum(frame*bounds.get_endpoint(corner)):return false
	return true

func cuts():
	var before=bag_state()
	app.toggle()
	if app.foot_view:key(KEY_U)
	for code in [KEY_U,KEY_9,KEY_7,KEY_8,KEY_V,KEY_7,KEY_V,KEY_9,KEY_8]:
		key(code)
		if man.interacting and code==KEY_9:
			for idx in [1,2,0,3]:
				key(KEY_F1+idx)
				check(app.gear_view and app.sim.selected==idx and app.center.distance_to(app.guards[idx].equipment_pose().origin)<.0001,"pause swaps equipment mount")
		var shot=app.camera.global_transform
		for i in 4:app._sync(.17)
		check(shot.is_equal_approx(app.camera.global_transform) and bag_state()==before,"camera / load frozen "+str(code))
		check(app.sim.selected==3 and app.guards[3]==hero,"F4 preserved")
		var visible=app.camera.get_cull_mask_value(app.effects.GATE_LAYER)
		if code==KEY_9:check(framed_bag() and visible,"belt camera tracks the whole bag")
		if man.interacting and code==KEY_V and app.camera.position.z>Night.GATE:
			gate_cuts+=1
			check(not visible and app.building.gate.visible,"shutter cut only for outside portrait")
		if code==KEY_7 or code==KEY_8 and man.interacting:
			check(visible,"gate and live latch visible from inside")
		if code==KEY_U:
			check(app.foot_view and app.following and app.lower==(man.point.y<Night.H-.1),"step follow camera")
			key(KEY_U)
			check(not app.lower and not app.following and bag_state()==before,"stair overview")
		if code==KEY_7:check(app.lower and not app.following,"gate camera")
		if code==KEY_V:check(app.portrait and app.center.distance_to(hero.eye_position()+Vector3.DOWN*.014)<.0001,"own eye framing")
		if code==KEY_8:check(app.hands_view and app.center.distance_to(app._hand_point(hero))<.0001,"own hand framing")
	app.toggle()

func drill():
	prepare_actor()
	key(KEY_V)
	check(pupil_rays()==2,"both pupils visible at west window")
	key(KEY_9)
	for idx in 4:
		key(KEY_F1+idx)
		var model=app.guards[idx]
		check(app.gear_view and app.sim.selected==idx and app.center.distance_to(model.equipment_pose().origin)<.0001,"F-key follows equipment "+str(idx))
	key(KEY_9)
	check(not app.following and not app.gear_view,"release equipment camera")
	for part in [app.building.gate,app.effects.braces]+app.building.boards:
		var geo=part.find_children("*","GeometryInstance3D",true,false)
		check(geo.size()>0 and geo.all(func(item):return item.layers==1<<(app.effects.GATE_LAYER-1)),"gate culling mask "+part.name)
	app.toggle()
	for i in 38*60:app.sim.tick(STEP)
	app._sync(STEP)
	key(KEY_F4)
	key(KEY_R)
	key(KEY_U)
	check(app.sim.door_worker==3 and man.job=="gate" and app.sim.kits==2,"F4/R after first hit")
	var last_center=Vector3.ZERO
	var depart=app.sim.time
	for i in 641:
		advance_one()
		observe()
		if man.interacting:break
		if man.point.y>0. and man.point.y<Night.H:
			climb+=1
			if climb==24:cuts()
			if climb==30:key(KEY_9)
			if app.gear_view:
				if framed_bag():tracked_frames+=1
				else:print("MEDIC missed bag step ",climb," local center ",app.camera.to_local(hero.equipment_pose().origin))
				if climb>30:camera_step=maxf(camera_step,app.center.distance_to(last_center))
				last_center=app.center
			if climb==90:key(KEY_7)
			if climb%4==1:stairs_gap=minf(stairs_gap,clearance())
		elif i%8==0:travel_gap=minf(travel_gap,clearance())
	check(absf(app.sim.time-depart-641.*STEP)<.0001 and climb==324,"west to door and exact stair ticks")
	check(man.interacting and climb>80 and man.point==Night.DEST[3][0],"downstairs arrival")
	probe=[Hand.new(hero,1.),Hand.new(hero,-1.)]
	hold_shots=man.shots
	hold_ammo=man.ammo
	var stop=pack.shift
	for i in range(1,97):
		if i in [5,43,88]:cuts()
		observe()
		measure(i)
		work_gap=minf(work_gap,clearance())
		if i<=16:peak_after_stop=maxf(peak_after_stop,pack.shift.distance_to(stop)*1000.)
		if i==40:check(pack.shift.length()<.0001 and pack.velocity.length()<.002,"settled by 2/3 second")
		advance_one()
	print("MEDIC peak center travel mm, limiter samples ",[camera_step*1000.,slam_frames])
	print("MEDIC tracked stair frames / cutaway portraits ",[tracked_frames,gate_cuts])
	check(tracked_frames==61 and gate_cuts>0 and camera_step<.09,"continuous bag framing on stairs and clear face at gate")
	check(anchored and slam_frames<=2 and max_swing<16. and peak_after_stop>1. and peak_after_stop<15.,"bounded inertial response, both anchors attached")
	check(minf(work_gap,minf(travel_gap,stairs_gap))>6.,"clear sleeves on route and at the beam")
	check(collisions==0 and misses==0 and peak_contact<1.5 and peak_pin_center<1.6 and projection,"Zhou holds beam and presses latch")
	check(app.sim.finished_work==1 and app.sim.kits==1 and bar.secured and man.goal==0,"single debit, back to west support")
	check(eyelids_sampled and independent.all(func(x):return x),"independent blinks")
	check(is_equal_approx(hero.field.illumination,app.weather.illumination_at(hero.eye_position())),"medic eye light")
	print("MEDIC sleeve clearance mm travel / stairs / work ",[travel_gap,stairs_gap,work_gap]," samples ",measured," swing / stop mm ",[max_swing,peak_after_stop]," blinks ",independent)
	print("MEDIC contacts mm ",[peak_contact,peak_pin_center]," inserts ",collisions," max gaze deg ",max_aim)

func entry_light():
	# On a separate route, keep Zhou on the same tile to isolate the effect
	# of the steel shutter. A view cut must never act like a real breach.
	app.reset()
	app.sim.schedule.clear()
	man=app.sim.team[3]
	hero=app.guards[3]
	app.toggle()
	key(KEY_F4)
	key(KEY_4)
	for i in 641:
		advance_one()
		if man.station==3:break
	check(man.station==3 and absf(app.sim.time-641.*STEP)<.0001,"arrived on the predicted tick")
	for i in 50:advance_one()
	check(man.station==3 and app.building.gate.visible and app.building.gate_light.shadow_enabled,"arrival behind intact shutter")
	var pupil=hero.outfit.pupil
	var eye=hero.eye_position()
	var closed=app.weather.illumination_at(eye)
	app.toggle()
	key(KEY_V)
	app._sync(.2)
	check(app.weather.illumination_at(eye)==closed and hero.outfit.pupil==pupil and app.building.gate.visible,"cutaway preserves shutter lighting")
	key(KEY_7)
	app.toggle()
	app.sim.door=0.
	advance_one()
	var opened=app.weather.illumination_at(eye)
	var first=hero.outfit.pupil
	for i in 36:advance_one()
	var lit=hero.outfit.pupil
	check(opened>closed+.05 and first<pupil and lit<first and not app.building.gate.visible,"door loss admits light, gradual adaptation")
	key(KEY_L)
	for i in 36:advance_one()
	check(hero.outfit.pupil>lit and not app.building.gate_light.visible,"power loss at breach")
	print("MEDIC eye light closed / open ",[closed,opened]," pupil through breach / blackout ",[pupil,first,lit,hero.outfit.pupil])
	key(KEY_L)
	for i in 36:advance_one()
	check(absf(hero.outfit.pupil-lit)<.003 and app.building.gate_light.visible,"power restored")

func redirect():
	app.reset()
	man=app.sim.team[3]
	hero=app.guards[3]
	app.sim.schedule.clear()
	app.sim.door=50.
	app.toggle()
	key(KEY_F4)
	key(KEY_R)
	for j in 679:
		advance_one()
		if man.elapsed>.6:break
	check(man.interacting and not app.sim.brace.secured and man.elapsed>.60 and man.elapsed<.618,"mid-work")
	key(KEY_3)
	check(app.sim.door_worker==-1 and man.goal==2 and app.sim.kits==2 and not man.interacting,"3 recalls support")
	var withdrawal=app.sim.time
	for j in 503:
		advance_one()
		if man.station==2:break
	check(absf(app.sim.time-withdrawal-503.*STEP)<.0001,"fixed recall time")
	check(man.station==2 and not app.sim.brace.secured and app.sim.kits==2 and hero.weapon.visible,"back at landing, no charge")
	for post in [1,0]:
		key(KEY_1+post)
		check(man.goal==post and app.sim.selected==3,"quick support "+str(post))
		for j in 600:
			app.sim.tick(STEP)
			if man.station==post:break
		check(man.station==post,"arrived "+str(post))

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	app.switch_drill()
	await process_frame
	drill()
	await process_frame
	redirect()
	await process_frame
	entry_light()
	print("MEDIC: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
