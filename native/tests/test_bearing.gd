extends "res://tests/test_turn.gd"
## Independent skinned mesh samples in the playable stair and last-round scenes.
func hand_rows(actor):
	var kit=actor.enemy_face.tailor
	var mesh=kit.core.mesh
	var a=mesh.surface_get_arrays(0)
	var blend=mesh.surface_get_blend_shape_arrays(0)[1]
	var rows={}
	for region in ["padR","knuckleR","cuffR"]:
		var range_id=kit.ranges[region]
		var items=[]
		for i in range(range_id.x,range_id.y):
			var rest=a[Mesh.ARRAY_VERTEX][i]
			items.append([rest,blend[Mesh.ARRAY_VERTEX][i],a[Mesh.ARRAY_BONES][i*4]])
		rows[region]=items
	return rows

func probe_rail(m,actor,rows):
	var kit=actor.enemy_face.tailor
	var surface=actor.contact_surface
	surface.pose()
	var load_amount=kit.core.get_blend_shape_value(1)
	var count=0
	var near=INF
	var deflect=0.
	var middle=INF
	var loose=INF
	for key in rows:
		for v in rows[key]:
			var p=surface.matrices[v[2]]*v[0].lerp(v[1],load_amount)
			var d=Rail.closest(p,1.63).distance_to(p)-.0365
			near=minf(near,d)
			if key=="padR":
				if d<.003:count+=1
				deflect=maxf(deflect,load_amount*v[0].distance_to(v[1]))
	for i in actor.rail.indices:
		var label=surface.label(i)[0]
		var p=surface.vertex(i)
		var d=Rail.closest(p,1.63).distance_to(p)-.0365
		near=minf(near,d)
		if label=="mixamorig_RightHandMiddle3":middle=minf(middle,d)
		if label=="mixamorig_RightHandPinky3":loose=minf(loose,d)
	check(near>=0.,"pad / wrist / digits clear finite rail")
	check(kit.core.get_blend_shape_value(0)==0.,"no pressure on attacking hand")
	if actor.rail.weight>.999:
		check(m.swing.arm=="L" and actor.rail.side=="R","free hand")
		check(count>=6 and deflect>.001 and near<.0025,"distributed pressure on foam of palm")
		check(middle<.004 and loose>.02,"middle pad takes weight, little finger relaxed")
		print("BEARING palm ",[count,near*1000.,middle*1000.,loose*1000.,deflect*1000.])
		return 1
	return 0

func miss(installed):
	var m=install(false)
	var rows
	var hits=0
	var first=0
	var prior=[]
	var worst=0.
	var roll=0.
	if not installed:app.building.installed_rails.erase(1.63)
	for j in 58:
		if j==10:key(KEY_2)
		g.tick(STEP)
		app._sync(STEP)
		var actor=app.infected[m.id]
		var kit=actor.enemy_face.tailor
		if j==0:
			rows=hand_rows(actor)
			for side in ["Left","Right"]:
				for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
					var id="mixamorig_"+side+"Hand"+digit+"3"
					var bed=kit.ranges["bed"+id]
					var plate=kit.ranges[id]
					var a=kit.core.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					var b=kit.close.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					var low=INF
					var high=0.
					for z in 6:
						for x in 7:
							var d=a[bed.x+(z+1)*9+x+1].distance_to(b[plate.x+z*7+x])
							low=minf(low,d)
							high=maxf(high,d)
					check(low>.0002 and high<.001,"nail bed retained across LOD "+id)
		if j<27:continue
		if not installed:
			check(actor.rail.weight==0. and kit.core.get_blend_shape_value(1)==0.,"no invisible handrail")
			continue
		hits+=probe_rail(m,actor,rows)
		var sk=actor.skeleton
		var now=[]
		for tag in ["Index1.R","LowerArm.R"]:
			var basis=sk.global_basis*sk.get_bone_global_pose(sk.find_bone(tag)).basis
			now.append(basis.orthonormalized().get_rotation_quaternion())
		if not prior.is_empty():
			worst=maxf(worst,rad_to_deg(prior[0].angle_to(now[0])))
			roll=maxf(roll,rad_to_deg(prior[1].angle_to(now[1])))
		prior=now
		if j==41:
			var snapshot=[actor.rail.anchor,kit.core.get_blend_shape_value(1),kit.pull,sk.get_bone_global_pose(sk.find_bone("Index1.R"))]
			freeze(m.swing,actor)
			for distance in [1.2,8.,24.,1.2]:
				app._frame(actor.global_position+Vector3.UP,.2,.17,distance,42.)
				actor.enemy_face.detail(actor,app.camera)
				check(kit.core.visible and snapshot==[actor.rail.anchor,kit.core.get_blend_shape_value(1),kit.pull,sk.get_bone_global_pose(sk.find_bone("Index1.R"))],"same support silhouette on three tiers")
			first=kit.core.mesh.get_surface_count()
	if installed:
		print("BEARING wrist and forearm peak deg ",[worst,roll])
		check(hits>=5 and first==1 and worst<28. and roll<27.,"bounded wrist and forearm, five loaded steps")
		check(app.infected[m.id].enemy_face.tailor.core.get_blend_shape_value(1)==0.,"released")
	else:app.building.installed_rails.append(1.63)
	check(man.hp==100. and g.melee_log.size()==1,"no phantom damage")

# Exercise the actual command path too. A direct spawn at the top of the
# stairs alone does not prove which body the first J guest receives.
func shortcut():
	app.reset()
	if not app.drill:key(KEY_M)
	key(KEY_SPACE)
	key(KEY_F3)
	shift_six()
	key(KEY_J)
	g=app.sim
	man=g.team[2]
	var m=g.hostiles.back()
	var start=0
	var rows
	var loaded=0
	for t in range(1,129):
		if start>0 and t==start+10:key(KEY_2)
		g.tick(STEP)
		app._sync(STEP)
		if start==0 and m.swing!=null:
			start=t
			var actor=app.infected[m.id]
			check(actor.identity==m.id and m.id==301 and actor.enemy_face.id==0,"drill retains ID and loads the fitted hand")
			rows=hand_rows(actor)
		if start==0:continue
		var node=app.infected[m.id]
		if node.rail.weight>.999:loaded+=probe_rail(m,node,rows)
		if t==start+56:break
	print("BEARING J ",[start,loaded,man.hp,g.melee_log.size(),m.hp])
	check(start==59 and loaded==5 and man.hp==100. and g.melee_log.size()==1,"live miss during normal shooting")
	check(app.infected[m.id].rail.weight==0.,"live hand lets go")
	app.drill=false

func guard_arm():
	app.reset()
	key(KEY_M)
	key(KEY_SPACE)
	g=app.sim
	for soldier in g.team:soldier.cooldown=90.
	key(KEY_F3)
	key(KEY_2)
	key(KEY_F1)
	key(KEY_3)
	man=g.team[0]
	for i in 550:
		g.tick(STEP)
		if i%6==5:app._sync(6.*STEP)
		if man.station==2 and not man.moving:break
	app._sync(STEP)
	check(man.station==2,"Lu at the stairs")
	shift_six()
	key(KEY_J)
	var m=g.hostiles.back()
	var step=0
	var angle=0.
	var prior
	var after=0.
	for i in 120:
		g.tick(STEP)
		app._sync(STEP)
		if m.swing==null:continue
		step+=1
		var actor=app.infected[m.id]
		var swing=m.swing
		var sk=actor.skeleton
		var pose=sk.get_bone_global_pose(sk.find_bone("Index1."+swing.arm)).basis.orthonormalized().get_rotation_quaternion()
		if prior!=null:angle=maxf(angle,rad_to_deg(pose.angle_to(prior)))
		prior=pose
		if step==31:
			check(swing.target==0 and swing.hit and man.hp==76. and actor.reach.sleeve=="right","raised sleeve catches the hand once")
			check(actor.reach.guarded_flank.length()>.9 and swing.tip.distance_to(swing.surface)<.003,"reaches outside of bent sleeve")
		if step==37:
			after=swing.tip.distance_to(swing.surface)
			check(app.guards[0].bracing>.95 and after>.04,"recoil with lateral release")
			break
	print("BEARING upper arm ",[step,angle,after*1000.,man.hp])
	check(step==37 and g.melee_log.size()==1 and man.hp==76.,"single reaction on stair duty")
	hero=app.guards[0]
	var intent=hero.rifle_pose.cheek
	check(intent.protect>.9 and hero.field.attention>.8 and hero.field.exertion>.4,"attend to the attack while guarding")
	var retreat=InputEventKey.new()
	retreat.keycode=KEY_Z
	retreat.shift_pressed=true
	retreat.pressed=true
	app._unhandled_input(retreat)
	key(KEY_1)
	var sleeve=preload("res://tests/stock_envelope.gd").new(hero.outfit.get_node("Uniform"))
	var start=man.point
	var prior_strap=hero.strap.path.duplicate()
	var ribbon=prior_strap
	var jump=0.
	var tilt=asin(hero.weapon.global_basis.x.normalized().y)
	var peak=0.
	var side=0
	var change=0.
	var direction=man.heading
	for i in 54:
		g.tick(STEP)
		app._sync(STEP)
		var cuts=sleeve.counts(hero,intent.cushion.compression)
		check(cuts==Vector2i.ZERO and sleeve.checked==187472,"retreat without clipping sleeve or folds at "+str(i+1))
		var pitch=asin(hero.weapon.global_basis.x.normalized().y)
		peak=maxf(peak,absf(pitch-tilt))
		tilt=pitch
		for k in ribbon.size():jump=maxf(jump,ribbon[k].distance_to(hero.strap.path[k]))
		ribbon=hero.strap.path.duplicate()
		var forward=Vector3(sin(man.heading),0,cos(man.heading))
		change=maxf(change,absf(angle_difference(direction,man.heading)))
		direction=man.heading
		if man.moving and man.travel_dir.dot(forward)<-.25 and absf(man.travel_dir.cross(forward).y)>.26:side+=1
		if i in [0,12,28,53]:print("BEARING retreat ",[i+1,start.distance_to(man.point),intent.protect,intent.sightline,hero.field.attention,hero.field.exertion,hero.field.hurt,man.gait,man.hp])
		if i==12:
			key(KEY_SPACE)
			var still=[man.point,hero.weapon.global_transform,hero.strap.path.duplicate(),hero.field.gaze,intent.sightline,intent.protect]
			for code in [KEY_8,KEY_V,KEY_6]:
				key(code)
				g.tick(STEP)
				app._sync(.18)
				check(still==[man.point,hero.weapon.global_transform,hero.strap.path,hero.field.gaze,intent.sightline,intent.protect],"hold guard in paused close-up")
			key(KEY_SPACE)
	print("BEARING diagonal ",[side,rad_to_deg(change),g.melee_log.size(),rad_to_deg(peak),jump*1000.])
	check(peak<deg_to_rad(2.) and jump<.035,"keep muzzle and sling with the threat on withdrawal")
	check(man.gait=="back" and start.distance_to(man.point)>.35 and side>=10,"withdraw at an angle from the stair")
	check(prior_strap!=hero.strap.path and man.hp==76. and g.melee_log.size()==1,"sling follows without repeating the hit")
	app.drill=false

func inspect_shoulder():
	app.reset()
	g=app.sim
	g.schedule.clear()
	g.toggle()
	hero=app.guards[0]
	man=g.team[0]
	key(KEY_F1)
	g.assign(0,1)
	prepare(g)
	man.cooldown=0.
	app.follow()
	load_lids()
	var pad=hero.rifle_pose.cheek.cushion
	var fingers=preload("res://tests/hand_surface.gd").new()
	fingers.setup(hero)
	var cloth=preload("res://tests/stock_envelope.gd").new(hero.outfit.get_node("Uniform"))
	check(cloth.points.size()==95148 and cloth.faces.size()==187472*3,"all indexed uniform vertices and triangles")
	# The stock can cut through the centre of a face with all three
	# vertices outside, as in v0.14.16 step 155.
	check(cloth.intersects(Vector3(-.04,-.11,0),Vector3(.04,-.11,0),Vector3(0,.15,0)),"face-only crossing")
	check(not cloth.intersects(Vector3(.0115,.063,0),Vector3(.024,.054,0),Vector3(.008,.085,0)),"separated on an edge axis")
	var first=0.
	var strikes=[]
	var shots=0
	for i in range(1,282):
		g.tick(STEP)
		app._sync(STEP)
		if shots!=man.shots:
			strikes.append(i)
			shots=man.shots
		if i<110:continue
		fingers.skin()
		check(fingers.intersections()==0,"left hand clears the magazine at "+str(i))
		if hero.rifle_pose.support_hand.travel==1.:
			var gaps=fingers.distances()
			check(gaps.min()>.02 and gaps.max()<1.25,"five fingertips on the magazine at "+str(i))
			if i in [194,208]:print("BEARING fingers ",i," ",gaps)
		var result=cloth.counts(hero,pad.compression)
		check(result==Vector2i.ZERO and cloth.checked==187472,"whole uniform, raw and folded at "+str(i)+" "+str(result))
		if i in [150,155,194,208,227]:print("BEARING full cloth ",[i,cloth.checked,result])
		var to_gun=hero.weapon.global_transform.affine_inverse()*pad.node.global_transform
		var gap=INF
		var count=0
		for p in pad.surface:
			var v=to_gun*p-Vector3(-.385,-.018,0.)
			var d=v.abs()-Vector3(.011,.0625,.024)
			var r=d.max(Vector3.ZERO).length()+minf(0.,maxf(d.x,maxf(d.y,d.z)))
			gap=minf(gap,r)
			if r<.002:count+=1
		check(gap>0.,"soft pad clear at "+str(i))
		if i in [144,146,157,190,244,246]:
			var cheek=cheek_clearance()
			print("BEARING shoulder ",i," pad gap / compressed / cheek mm, near samples ",[gap*1000.,pad.depth*1000.,cheek*1000.,count])
			if i in [157,190]:check(gap>.025 and count==0 and cheek>.05 and pad.depth==0.,"release before swap")
			else:check(gap<.002 and count>90 and cheek>.0005 and cheek<.004 and pad.depth>.008,"seated with garment clearance")
			if i in [144,244]:first=pad.depth
			if i in [146,246]:check(pad.depth>first+.0005,"rearward impulse compresses the insert")
		if i==146:
			key(KEY_SPACE)
			var still=[pad.surface.duplicate(),pad.compression,hero.strap.path.duplicate(),man.shots,man.reload]
			for code in [KEY_8,KEY_V,KEY_6]:
				key(code)
				app._sync(.2)
				g.tick(STEP)
				check(still==[pad.surface,pad.compression,hero.strap.path,man.shots,man.reload],"no drift after shot")
			key(KEY_SPACE)
	check(strikes==[144,244],"one shot then one return to fire")

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	miss(true)
	await process_frame
	miss(false)
	await process_frame
	shortcut()
	await process_frame
	guard_arm()
	await process_frame
	inspect_shoulder()
	app.queue_free()
	await process_frame
	print("BEARING: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
