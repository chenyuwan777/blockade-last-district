extends SceneTree
# Actual animated actor contacts, expressions and near/far geometry; no save I/O.
var checks=0
var failures=0
func _init():call_deferred("run")
func check(value,label):
	checks+=1
	if value:print("PASS: ",label)
	else:failures+=1;push_error(label)
func run():
	AudioServer.set_bus_mute(0,true)
	var actor=load("res://scripts/field_visual.gd").new();root.add_child(actor);actor.setup(false,Color.WHITE)
	var data={"pos":Vector2.ZERO,"hp":100.,"max_hp":100.,"heading":0.,"task":"待命"}
	var rig=actor.skeleton
	var max_contact=0.;var max_stock=0.;var min_normal_dot=1.;var low_ready=0.;var max_focus=0.
	for frame in range(200):
		if frame>=30 and frame<150:
			data.pos+=Vector2(.025,.035);data.heading=frame*.012
		if frame==75:data.hp=55.
		if frame==95:data.hp=100.
		if frame>=100 and frame<150:
			data.attack_flash=.2
			if frame%10==0:actor.shoot()
		else:data.attack_flash=0.
		actor.pose(data,1./60)
		if frame<100:low_ready=maxf(low_ready,actor.rifle_pose.low_ready)
		max_focus=maxf(max_focus,actor.face_detail.focus)
		for side in ["R","L"]:
			var info=actor.rifle_pose.hand_frames[side]
			var hand=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(info.bone)
			var grip=Vector3(-.105,-.06,.032) if side=="R" else Vector3(.025,-.047,-.020)
			max_contact=maxf(max_contact,(hand*info.center).distance_to(actor.weapon.transform*grip))
			var palm=hand.basis*info.rest.inverse()*info.frame.z
			var expected=Vector3.RIGHT if side=="R" else actor.weapon.basis.y.normalized()
			min_normal_dot=minf(min_normal_dot,palm.normalized().dot(expected))
		var shoulder=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(rig.find_bone("UpperArm.R")).origin
		max_stock=maxf(max_stock,shoulder.distance_to(actor.weapon.transform*Vector3(-.385,-.018,0)))
	check(max_contact<.005,"palms remain within 5 mm of the physical grip/handguard while walking, turning, wounded and firing (%.5f m)"%max_contact)
	check(max_stock<.15,"stock remains at the shoulder/low-ready pocket throughout animation")
	check(min_normal_dot>.98,"mirrored hands keep their palm surfaces facing the weapon")
	check(low_ready>.9 and actor.rifle_pose.low_ready<.05,"walking lowers the rifle and stopping raises it again")
	check(max_focus>.8,"actual firing state drives the focus expression")
	data.hp=65.;actor.pose(data,.05)
	check(actor.face_detail.pain>.3,"simulation HP loss drives a visible pain blend")
	var expression=actor.face_detail.pain;actor.pose(data,.1,false,true)
	check(is_equal_approx(actor.face_detail.pain,expression),"tactical pause freezes facial animation")
	data.interacting=true;actor.pose(data,.05)
	check(actor.hands_busy and not actor.weapon.visible,"furniture work releases the two-hand pose and stows the gun")
	data.interacting=false;actor.pose(data,.05)
	check(actor.weapon.visible,"ending furniture work restores the held weapon")
	actor.clock=0.08-actor.face_detail.variant*.371;actor.face_detail.pain=0.;actor._hit_time=0.;actor.face_detail.update(.01,false)
	check(actor.face_detail.faces[0].get_blend_shape_value(0)>.95,"blink timer closes the actual eyelid geometry")
	data.hp=0.;actor.pose(data,.05)
	check(actor.face_detail.faces[0].get_blend_shape_value(0)>.9,"fatal injury closes the eyes on the death pose")
	var head=actor.face_detail.faces[0].mesh
	var base=head.surface_get_arrays(0)
	var largest_shift=0.;var smallest_normal=1.;var changed=0
	for shape in head.surface_get_blend_shape_arrays(0):
		for i in range(base[Mesh.ARRAY_VERTEX].size()):
			var shift=base[Mesh.ARRAY_VERTEX][i].distance_to(shape[Mesh.ARRAY_VERTEX][i])
			largest_shift=maxf(largest_shift,shift)
			if shift>.0001:changed+=1
			smallest_normal=minf(smallest_normal,shape[Mesh.ARRAY_NORMAL][i].length())
	check(changed>100 and largest_shift<.05,"facial shapes deform local features without stretching the whole head")
	check(smallest_normal>.98,"blinking retains valid surface normals, preventing whole-face shading jumps")
	check(actor.face_detail.faces[1].mesh.get_blend_shape_count()==4,"distant head retains all four facial shapes")
	actor.free()
	for kind in range(3):
		var tree=load("res://scripts/urban_trees.gd").new().generate(kind)
		var near=tree.leaves.mesh;var far=tree.distant.mesh
		check(tree.leaves.instance_count>=3900 and tree.distant.instance_count==tree.leaves.instance_count,"species %d retains leaf positions across distance levels"%kind)
		check(near.get_aabb().size.y>.05,"species %d leaves have a curved volume, not a flat quad"%kind)
		check(far.surface_get_array_index_len(0)<near.surface_get_array_index_len(0)/2,"species %d reduces distant leaf geometry"%kind)
	print("Native field art: %d checks, %d failures; worst palm error %.5f m"%[checks,failures,max_contact])
	quit(1 if failures else 0)
