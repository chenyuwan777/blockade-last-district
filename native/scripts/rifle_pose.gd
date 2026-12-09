extends RefCounted
# The weapon is placed from the posed right shoulder. Both arms then solve
# to wrist positions derived from contacts on the physical receiver/handguard.
static var hand_frames={}
static var curls={}
var low_ready=0.0

static func prepare(actor):
	if not hand_frames.is_empty():return
	var rig=actor.skeleton
	for side in ["L","R"]:
		var hand=rig.find_bone("Index1."+side);var h=rig.get_bone_global_rest(hand)
		var index=rig.get_bone_global_rest(rig.find_bone("index_01_"+side.to_lower())).origin
		var middle=rig.get_bone_global_rest(rig.find_bone("middle_01_"+side.to_lower())).origin
		var pinky=rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side.to_lower())).origin
		var forward=(middle-h.origin).normalized();var across=(index-pinky).normalized()
		var normal=forward.cross(across).normalized()
		# In the source T pose palms face down/back; use the same outward half
		# space on both hands instead of letting mirrored rest axes flip a wrist.
		if normal.y>0:normal=-normal
		var frame=Basis(forward,normal.cross(forward).normalized(),normal)
		hand_frames[side]={"bone":hand,"rest":h.basis,"frame":frame,"center":h.basis.inverse()*((index+middle+pinky)/3.-h.origin)*.48}
		for finger in ["index","middle","ring","pinky","thumb"]:
			for segment in range(1,4):
				var name="%s_%02d_%s"%[finger,segment,side.to_lower()];var bone=rig.find_bone(name)
				var transform=rig.get_bone_global_rest(bone)
				var axis=transform.basis.inverse()*(forward.cross(normal).normalized())
				curls[name]={"bone":bone,"axis":axis.normalized(),"rest":rig.get_bone_rest(bone).basis.get_rotation_quaternion(),"segment":segment,"finger":finger,"side":side}

func update(actor,dt):
	low_ready=move_toward(low_ready,1. if actor.moving and actor._attack_grace<=0 else 0.,dt*5.)

func solve(a):
	prepare(a)
	var rig=a.skeleton
	var shoulder=a.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(rig.find_bone("UpperArm.R")).origin
	var recoil=sin(clampf(a._recoil_time/.14,0,1)*PI)
	var pitch=-.30*low_ready-.015+sin(a.clock*1.5)*.003
	var direction=Vector3(0,sin(pitch),cos(pitch))
	var up=Vector3.UP-direction*Vector3.UP.dot(direction);up=up.normalized()
	var basis=Basis(direction,up,direction.cross(up)).scaled(Vector3.ONE*a._rifle_ratio)
	var stock=shoulder+Vector3(.025,-.035-low_ready*.09,.005-recoil*.008)
	a.weapon.transform=Transform3D(basis,stock-basis*Vector3(-.385,-.018,0))
	var actor_from_rig=a.global_transform.affine_inverse()*rig.global_transform
	var targets={}
	for side in ["R","L"]:
		var info=hand_frames[side]
		var normal=Vector3.RIGHT if side=="R" else up
		var forward=direction if side=="R" else Vector3.LEFT
		var frame=Basis(forward,normal.cross(forward).normalized(),normal)
		var rotation=frame*info.frame.inverse()*info.rest
		var contact=Vector3(-.105,-.06,.032) if side=="R" else Vector3(.025,-.047,-.020)
		targets[side]={"rotation":rotation,"contact":contact}
	# Jog and recoil clips move the shoulder girdle. Project the gun into the
	# overlap of the two arms' reach volumes before solving; don't stretch arms
	# or let a support hand silently fall short of its contact.
	for iteration in range(2):
		for side in ["L","R"]:
			var t=targets[side];var info=hand_frames[side]
			var wrist=a.weapon.transform*t.contact-t.rotation*info.center
			var upper=actor_from_rig*rig.get_bone_global_pose(rig.find_bone("UpperArm."+side)).origin
			var elbow=actor_from_rig*rig.get_bone_global_pose(rig.find_bone("LowerArm."+side)).origin
			var hand=actor_from_rig*rig.get_bone_global_pose(info.bone).origin
			var reach=upper.distance_to(elbow)+elbow.distance_to(hand)-.014
			var distance=upper.distance_to(wrist)
			if distance>reach:a.weapon.position+=(upper-wrist).normalized()*(distance-reach)
	for side in ["R","L"]:
		var info=hand_frames[side];var t=targets[side]
		var wrist=a.weapon.transform*t.contact-t.rotation*info.center
		var pole=Vector3(-.40,shoulder.y-.28,-.02) if side=="R" else Vector3(.28,shoulder.y-.30,.25)
		a._aim_arm(side,a.global_transform*wrist,a.global_transform*pole)
		a._set_global_bone_rotation(info.bone,(actor_from_rig.basis.inverse()*t.rotation).get_rotation_quaternion())
	for record in curls.values():
		var angle=([1.05,1.12,.73] if record.side=="L" else [.90,1.05,.75])[record.segment-1]
		if record.finger=="thumb":angle=([.70,.50,.45] if record.side=="L" else [.30,.40,.45])[record.segment-1]
		elif record.finger=="index" and record.side=="R":angle=[.22,.65,.35][record.segment-1]
		if not a._bone_base.has(record.bone):a._bone_base[record.bone]=rig.get_bone_pose_rotation(record.bone)
		rig.set_bone_pose_rotation(record.bone,record.rest*Quaternion(record.axis,angle))
	a.flash.position=a.weapon.transform*Vector3(.46,.016,0)
