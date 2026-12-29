extends RefCounted
# The weapon is placed from the posed right shoulder. Both arms then solve
# to wrist positions derived from contacts on the physical receiver/handguard.
static var hand_frames={}
static var curls={}
var lift=0.
var yaw=0.
var compression=0.
var bore=Vector3.ZERO
var settle=0.
var rest_axis=Vector3.ZERO
var low_ready=0.0
var cheek
var support_hand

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
	var feet=actor.get("feet")
	var ready=feet.poise if feet!=null else 0.
	low_ready=move_toward(low_ready,1.-ready if actor.moving and actor._attack_grace<=0 else 0.,dt*5.)

func solve(a, aim_pitch:float=0.0,grip_weight=0.,mag_offset=Vector3.ZERO,shield=0.):
	prepare(a)
	var rig=a.skeleton
	var shoulder=a.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(rig.find_bone("UpperArm.R")).origin
	var recoil=sin(clampf(a._recoil_time/.14,0,1)*PI)
	var pitch=aim_pitch+lift-.30*low_ready-.015+sin(a.clock*1.5)*.003
	# Draw the receiver across the chest while retaining both hand contacts.
	var feet=a.get("feet")
	var lead=.103*feet.chest_turn if feet!=null and a.moving and a._attack_grace<=0 else 0.
	var guard=cheek.protect if cheek!=null else 0.
	var cover_turn=.165*guard+.29*cheek.sightline if cheek!=null else 0.
	pitch+=.135*guard
	var direction=Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,.54*shield+yaw+lead+cover_turn)
	if settle>0.:
		var rise=Vector3.UP.cross(rest_axis).normalized()
		var follow=rest_axis.rotated(rise,-lift).rotated(Vector3.UP,yaw)
		direction=direction.slerp(a.global_basis.inverse()*follow,settle).normalized()
	if not bore.is_zero_approx():direction=bore
	var up=Vector3.UP-direction*Vector3.UP.dot(direction);up=up.normalized()
	var basis=Basis(direction,up,direction.cross(up)).scaled(Vector3.ONE*a._rifle_ratio)
	var stock=shoulder+Vector3(.025,-.035-low_ready*.09,.005-recoil*.008-compression)-Vector3(0.,.044,.052)*absf(shield)
	if cheek!=null:
		stock=cheek.pocket(a,stock,basis.x)
		stock+=Vector3(.009,.022,.003)*guard
	a.weapon.transform=Transform3D(basis,stock-basis*Vector3(-.385,-.018,0))
	if cheek!=null:cheek.adjust(a)
	var actor_from_rig=a.global_transform.affine_inverse()*rig.global_transform
	var targets={}
	for side in ["R","L"]:
		var info=hand_frames[side]
		if side=="L" and support_hand!=null:
			targets[side]=support_hand.target(a,info)
			continue
		if side=="R" and cheek!=null and support_hand!=null:
			targets[side]=support_hand.firing_target(a,info)
			continue
		var normal=Vector3.RIGHT if side=="R" else up
		var forward=direction if side=="R" else Vector3.LEFT
		var frame=Basis(forward,normal.cross(forward).normalized(),normal)
		var rotation=frame*info.frame.inverse()*info.rest
		var contact=Vector3(-.105,-.06,.032) if side=="R" else Vector3(.025,-.047,-.020)
		if side=="L" and grip_weight>0:
			contact=contact.lerp(Vector3(-.01,-.096,-.024)+mag_offset,grip_weight)
		targets[side]={"rotation":rotation,"contact":contact,"offset":info.center}
	# Jog and recoil clips move the shoulder girdle. Project the gun into the
	# overlap of the two arms' reach volumes before solving; don't stretch arms
	# or let a support hand silently fall short of its contact.
	for iteration in range(2):
		for side in ["L","R"]:
			var t=targets[side];var info=hand_frames[side]
			var wrist=a.weapon.transform*t.contact-t.rotation*t.offset
			var upper=actor_from_rig*rig.get_bone_global_pose(rig.find_bone("UpperArm."+side)).origin
			var elbow=actor_from_rig*rig.get_bone_global_pose(rig.find_bone("LowerArm."+side)).origin
			var hand=actor_from_rig*rig.get_bone_global_pose(info.bone).origin
			var reach=upper.distance_to(elbow)+elbow.distance_to(hand)-.014
			var distance=upper.distance_to(wrist)
			if distance>reach:a.weapon.position+=(upper-wrist).normalized()*(distance-reach)
	if cheek!=null:cheek.clearance(a)
	for side in ["R","L"]:
		var info=hand_frames[side];var t=targets[side]
		var wrist=a.weapon.transform*t.contact-t.rotation*t.offset
		var pole=Vector3(-.40,shoulder.y-.28,-.02) if side=="R" else Vector3(.28,shoulder.y-.30,.25)
		if side=="R" and cheek!=null:
			pole+=basis*Vector3(.02,.012,.128)*smoothstep(.0,.60,cheek.open)
			pole+=Vector3(-.04,.039,.118)*guard
		if side=="L" and support_hand!=null:pole=support_hand.elbow_pole(a,pole,wrist,t.rotation,info)
		a._aim_arm(side,a.global_transform*wrist,a.global_transform*pole)
		a._set_global_bone_rotation(info.bone,(actor_from_rig.basis.inverse()*t.rotation).get_rotation_quaternion())
	for record in curls.values():
		if support_hand!=null and (record.side=="L" or cheek!=null):continue
		var angle=([1.05,1.12,.73] if record.side=="L" else [.90,1.05,.75])[record.segment-1]
		if record.finger=="thumb":angle=([.70,.50,.45] if record.side=="L" else [.30,.40,.45])[record.segment-1]
		elif record.finger=="index" and record.side=="R":angle=[.22,.65,.35][record.segment-1]
		if record.side=="L" and grip_weight>0:
			angle*=1.-.37*(1.-absf(2.*grip_weight-1.))
		if not a._bone_base.has(record.bone):a._bone_base[record.bone]=rig.get_bone_pose_rotation(record.bone)
		rig.set_bone_pose_rotation(record.bone,record.rest*Quaternion(record.axis,angle))
	if support_hand!=null:
		support_hand.articulate(a)
		if cheek!=null:support_hand.firing_grip(a)
	a.flash.position=a.weapon.transform*Vector3(.46,.016,0)
