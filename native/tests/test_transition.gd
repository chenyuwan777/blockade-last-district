extends SceneTree
## Same starting state and real input as the uncommanded packaged replay.
var app
var errors=0
var checks=0
var shots=0
var peak=0.
var last={}
var seen={}
var limit={}
func _initialize():call_deferred("run")
func check(ok,why):
	checks+=1
	if not ok:
		errors+=1
		print("TRANSITION FAIL ",why)

func rooms():
	var w=app.weather
	var house=app.building
	var kitchen=Vector3(5.5,4.74,-3.)
	var mirror=Vector3(5.1,4.74,-1.84)
	var found=0
	for l in w.eye_lights:
		if l.global_position.distance_to(Vector3(5.162,5.408,-2.21))>.01:continue
		found+=1
		check(l.shadow_enabled,"vanity casts physical shadows")
		var previous=house.crosswall.visible
		var baseline=w.illumination_at(kitchen)
		for state in [true,false]:
			house.crosswall.visible=state
			var direct=w.illumination_at(mirror)
			l.visible=false
			check(is_equal_approx(w.illumination_at(kitchen),baseline),"no kitchen spill in either view")
			check(w.illumination_at(mirror)<direct-.1,"mirror lit on its own side")
			l.visible=true
			check(is_equal_approx(w.illumination_at(kitchen),baseline),"cross-section does not change the light")
			check(w.transmission(kitchen,l.global_position)==0.,"wall blocks pulses too")
		house.crosswall.visible=previous
	check(found==1,"vanity found")
	check(w.transmission(Vector3(1.1,4.75,4.28),Vector3(2.44,4.75,4.28))==1.,"doorway still open")
	check(w.transmission(Vector3(1.1,5.93,4.28),Vector3(2.44,5.93,4.28))==0.,"lintel")
	var counts={"LivingRoom":23,"Bedroom":28,"DiningRoom":43,"Kitchen":27}
	for zone in counts:
		var n=0
		for piece in house.upstairs.get_node(zone).find_children("*","MultiMeshInstance3D",true,false):
			var m=piece.material_override
			if not m is ShaderMaterial:continue
			if m.shader.resource_path.ends_with("joinery.gdshader"):
				n+=piece.multimesh.instance_count
				check(m.get_shader_parameter("coating")==w.WOOD[zone],"finish "+zone)
				if piece.name==&"box1":
					check(m.get_shader_parameter("moulding") and piece.multimesh.mesh is ArrayMesh,"rounded edge "+zone)
			elif m.shader.resource_path.ends_with("rain.gdshader"):
				check(m.get_shader_parameter("kind")!=1,"floor grain on "+zone)
		check(n==counts[zone],zone+" number "+str(n))
	check(house.upstairs.get_node("Slabs/box1").material_override.get_shader_parameter("kind")==1,"floor retained")
	check(w.ingress.surfaces.joinery.get_shader_parameter("rain_layout")==1,"rain still mapped to joinery")

func fire(shot,man,_victim):
	shots+=1
	var guard=app.guards[man.id]
	var axis=guard.weapon.global_basis.x.normalized()
	peak=maxf(peak,rad_to_deg(axis.angle_to(shot.muzzle.direction_to(shot.to))))
	check(shot.muzzle.distance_to(guard.flash.global_position)<.00005 and peak<.05,"real barrel and impact "+str(peak))

func record(id,actor,t,first,side):
	var rig=actor.skeleton
	var frame=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Index1."+side))
	if last.has(id):
		var gap=last[id].origin.distance_to(frame.origin)
		var turn=rad_to_deg(last[id].basis.get_rotation_quaternion().angle_to(frame.basis.get_rotation_quaternion()))
		if t==first:seen[id]=gap
		limit[id]=maxf(limit.get(id,0.),gap)
		check(gap<(.056 if id<0 else .144) and turn<28.,"hand "+str([id,t,gap,turn]))
	last[id]=frame

func run():
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,800)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	await process_frame
	rooms()
	app.sim.shot_landed.connect(fire)
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=KEY_SPACE
		e.pressed=down
		root.push_input(e,true)
	var lu=app.guards[0]
	var envelope=preload("res://tests/stock_envelope.gd").new(lu.outfit.get_node("Uniform"))
	for t in range(1,1877):
		app._process(1./60.)
		if t>=289 and t<=332:
			var pad=lu.rifle_pose.cheek.cushion
			check(envelope.counts(lu,pad.compression)==Vector2i.ZERO and envelope.checked==187472,"no sleeve on release "+str(t))
			check(pad.active and pad.gap>0. and pad.gap<.009,"support on loss "+str(t))
		if t>=299 and t<322:record(-1,app.guards[0],t,300,"L")
		if t>=1447 and t<=1471:
			check(app.sim.door==0.,"door stays down")
			for id in [5,6,8]:
				var z=app.infected[id]
				record(id,z,t,1448,"R" if id==6 else "L")
				if t==1448:
					check(z.ram==null and z.recovery!=null and z.recovery.approach==(id==8),"no phantom strike "+str(id))
				if t==1471:check(z.recovery==null,"completed release")
		if t>=1858:record(10,app.infected[10],t,1859,"L")
		if t%60==0:await process_frame
	check(shots>20 and seen.size()==5,"real combat sampled")
	check(seen[10]<.05 and maxf(seen[5],maxf(seen[6],seen[8]))<.065,"first step")
	print("TRANSITION observed ",seen," peaks ",limit," bore deg ",peak," shots ",shots)
	app.queue_free()
	await process_frame
	await process_frame
	print("TRANSITION: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
