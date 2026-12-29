extends SceneTree
## Same control sequence as the packaged trajectory comparison, including
## a moving target, not an isolated wrist or a simulated hit endpoint.
const Solids=preload("res://hold/solids.gd")
var app
var checks=0
var errors=0
var hands={}
var feet={}
var largest=0.
var twist=0.
var drift=0.
var gaze=0.
var rounds=0
var closest=INF
var recoil=0.
var prior_support=null
var sash_turn=0.
var count=0
var samples=0
var slipped=0.

func _initialize():call_deferred("run")
func check(ok,what):
	checks+=1
	if not ok:
		errors+=1
		printerr("CORNER FAIL ",what)

func key(code):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)

func textiles():
	for keyname in ["quilt","seatLeft","seatRight","tuft"]:
		var mesh=Solids.shape(keyname)
		var surface=mesh.surface_get_arrays(0)
		var xyz=surface[Mesh.ARRAY_VERTEX]
		var normals=surface[Mesh.ARRAY_NORMAL]
		var ids=surface[Mesh.ARRAY_INDEX]
		var edges={}
		var valid=true
		for v in normals:
			if not v.is_finite() or v.length()<.99:valid=false
		for i in range(0,ids.size(),3):
			for j in 3:
				var a=ids[i+j]
				var b=ids[i+(j+1)%3]
				var e=Vector2i(mini(a,b),maxi(a,b))
				edges[e]=edges.get(e,0)+(1 if a<b else -1)
		check(edges.size()*2==ids.size() and edges.values().all(func(x):return x==0),"sewn "+keyname)
		check(valid and mesh==Solids.shape(keyname),"normals and cache "+keyname)
		if keyname=="quilt":
			var middle=40*93+46
			check(absf(xyz[middle+xyz.size()/2].y-.660)<.001 and xyz[middle].y>.70,"mattress support")
		elif keyname.begins_with("seat"):
			check(xyz[24*61+30].y+.012<xyz[24*61+10].y,"seat sink")
		print("PANEL ",keyname," vertices ",xyz.size()," faces ",ids.size()/3," box ",mesh.get_aabb())

func shot(s,man,_victim):
	var a=app.guards[man.id]
	var axis=a.weapon.global_basis.x.normalized()
	var ray=s.to-s.muzzle
	rounds+=1
	closest=minf(closest,ray.dot(axis))
	check(angular_error(axis,ray)<.05 and ray.dot(axis)>0. and a.flash.global_position.distance_to(s.muzzle)<.0001,"forward barrel "+str(s.serial))

func angular_error(a,b):return rad_to_deg(a.angle_to(b))

func observe(t):
	for m in app.sim.hostiles:
		if m.hp<=0. or not app.infected.has(m.id):continue
		var z=app.infected[m.id]
		var ram=m.id==8 and t>=1130 and t<=1150
		if m.stage!="street" and not ram:continue
		var rig=z.skeleton
		var w=m.motion
		if m.kind=="runner" and absf(w.scan)>.34:
			gaze=maxf(gaze,absf(w.scan))
			count+=1
		for i in 2:
			var keyname=2*m.id+i
			var palm=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Index1.L" if i==0 else "Index1.R"))
			if hands.has(keyname):
				var prior=hands[keyname]
				if ram and i==1:
					samples+=1
					var delta=prior.basis.orthonormalized().get_rotation_quaternion().angle_to(palm.basis.orthonormalized().get_rotation_quaternion())
					twist=maxf(twist,rad_to_deg(delta))
				if m.kind=="runner":largest=maxf(largest,palm.origin.distance_to(prior.origin))
			hands[keyname]=palm
			if w.loaded[i]:
				var ankle=rig.global_transform*rig.get_bone_global_pose(z.stride_pose.bones[i]+2)
				var rot=ankle.basis*z.stride_pose.legs[i][2].basis.inverse()
				var boot=ankle.origin-rot*z.stride_pose.pads[i]
				if feet.has(keyname):drift=maxf(drift,boot.distance_to(feet[keyname]))
				feet[keyname]=boot
				slipped=maxf(slipped,boot.distance_to(w.soles[i].origin))
			else:feet.erase(keyname)
	if t>=930 and t<=965:
		var z=app.guards[1]
		var pose=z.skeleton.global_transform*z.skeleton.get_bone_global_pose(z.skeleton.find_bone("Index1.L"))
		if prior_support!=null:sash_turn=maxf(sash_turn,prior_support.distance_to(pose.origin))
		prior_support=pose.origin
		if t==946:
			var kit=z.rifle_pose.cheek
			var head=z.weapon.global_transform.affine_inverse()*z._head_transform()
			var closest_skin=INF
			for vertex in kit.skin:
				var p=head*vertex
				closest_skin=minf(closest_skin,p.distance_to(p.clamp(kit.LOW,kit.HIGH)))
			check(closest_skin>.0005 and closest_skin<.005 and kit.cushion.gap>0. and kit.cushion.gap<.01,"first round cheek and pad")
	if t in [986,987,988]:
		var z=app.guards[3]
		check(z.tuck>.55 and z.moving,"low pivot")
		for side in ["L","R"]:
			var kit=z.rifle_pose
			var frame=kit.hand_frames[side]
			var grasp=kit.support_hand.target(z,frame) if side=="L" else kit.support_hand.firing_target(z,frame)
			var q=z.skeleton.global_transform*z.skeleton.get_bone_global_pose(frame.bone)
			check((q*grasp.offset).distance_to(z.weapon.global_transform*grasp.contact)<.002,"both grips moving")
	recoil=maxf(recoil,app.guards[1].rifle_pose.lift)

func run():
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,800)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	await process_frame
	textiles()
	app.sim.shot_landed.connect(shot)
	key(KEY_SPACE)
	for t in range(1,1941):
		if t==967:key(KEY_3)
		app._process(1./60.)
		observe(t)
		if t%60==0:await process_frame
	check(sash_turn>0. and sash_turn<.09,"follow the same sash through first shot")
	check(samples==21 and twist<27.,"door pronation")
	check(count>30 and gaze>.6 and largest<.20,"anticipation and hand travel")
	check(drift<.003 and slipped<.003,"planted sole")
	check(rounds>40 and closest>.02 and recoil>.018,"close shots and recoil")
	print("CORNER sash mm ",sash_turn*1000.," steps ",count," hand mm ",largest*1000.," roll deg ",twist," sole mm ",[drift*1000.,slipped*1000.]," rounds ",rounds," shortest ",closest)
	app.queue_free()
	await process_frame
	await process_frame
	print("CORNER: %d checks, %d failures"%[checks,errors])
	quit(int(errors>0))
