extends RefCounted
## Capture the evaluated pose (including the last reseat on the bent slat).
## No copy of Stroke: a broken door cannot become a contact target again.
var pose=[]
var fingers=[]
var age=0.
var span=.33
var weight=1.
var lean=0.
var hold=0.
var side=""
var heel
var pressed=false
var approach=false
var pitch=0.
var forward=Vector3.FORWARD

func _init(actor,stroke):
	var rig=actor.skeleton
	side=stroke.side
	approach=not stroke.arrived
	pressed=not approach and stroke.loaded and stroke.drive>.85 and stroke.gap<.012
	span=.374 if pressed else .296 if not approach else .284
	hold=actor.press.pressure if pressed else 0.
	heel=rig.global_transform*rig.get_bone_global_pose(0).origin-actor.global_position
	pitch=(1. if side=="L" else -1.)
	for key in ["mixamorig_Spine","mixamorig_Spine1","Torso","mixamorig_Neck","Head_2",
			"mixamorig_LeftShoulder","mixamorig_RightShoulder","UpperArm.L","UpperArm.R",
			"LowerArm.L","LowerArm.R","Index1.L","Index1.R"]:
		var id=rig.find_bone(key)
		if id<0:continue
		var rot=(rig.global_basis*rig.get_bone_global_pose(id).basis).orthonormalized().get_rotation_quaternion()
		# The moving gait target can pass the antipode of the braced palm.
		# Keep its quaternion on the same branch for the entire release.
		if key.begins_with("Index1."):
			rot=rig.get_bone_pose_rotation(id)
		pose.append([id,rot,key,rot])
	for j in rig.get_bone_count():
		var label=String(rig.get_bone_name(j))
		if "Hand" in label:fingers.append([j,rig.get_bone_pose_rotation(j)])

func advance(dt):
	age+=dt
	weight=1.-smoothstep(0.,span,age)
	lean=smoothstep(0.,span*.36,age)*(1.-smoothstep(span*.36,span,age))
	lean*=1. if pressed else .47 if not approach else .12
	return age>=span

func pelvis(actor,wanted,inv):
	# Keep the landing foot in the stride solver. The hip gives forward
	# and down while the planted trailing leg still carries the weight.
	var from=inv*(actor.global_position+heel)
	var bias=forward*(.038*lean)+Vector3.DOWN*(.057*lean)
	return wanted.lerp(from,weight)+inv.basis*bias

func unload(actor):
	var rig=actor.skeleton
	var frame=rig.global_basis.orthonormalized().get_rotation_quaternion()
	var dest=[]
	for part in pose:
		var target=rig.get_bone_pose_rotation(part[0]) if part[2].begins_with("Index1.") else frame*rig.get_bone_global_pose(part[0]).basis.get_rotation_quaternion()
		if part[3].dot(target)<0.:target=-target
		part[3]=target
		dest.append(target)
	for i in pose.size():
		var part=pose[i]
		var label=part[2]
		var arm=i>=7
		var active=arm and label.ends_with(side)
		# The elbow starts the return. Fingers let go before the
		# forearm uncurls, with a longer arc for the open hand.
		var duration=span*(1. if active else .94 if arm else .78)
		if label.begins_with("Index1."):duration=span
		var t=smoothstep(0.,duration,age)
		var q=dest[i]
		if t<1.:
			q=part[1].slerpni(dest[i],t).normalized() if part[1].dot(dest[i])<0. else part[1].slerp(dest[i],t)
		# Flex the hand relative to its parent so the elbow carries the
		# palm through the fall. No second world-space bend at the wrist.
		if label.begins_with("Index1."):
			if not actor._bone_base.has(part[0]):actor._bone_base[part[0]]=rig.get_bone_pose_rotation(part[0])
			rig.set_bone_pose_rotation(part[0],q)
			continue
		var amount=.23 if label=="Torso" else .142 if i<5 else .25
		if arm:amount=-.31 if active and i>=9 else -.10
		# Bend about the world right axis towards the collapsed panel.
		q=Quaternion(Vector3.RIGHT,-amount*lean)*q
		if label=="Torso":q=Quaternion(Vector3.BACK,pitch*lean*.071)*q
		actor._set_global_bone_rotation(part[0],frame.inverse()*q)
	for part in fingers:
		var j=part[0]
		var label=String(rig.get_bone_name(j))
		var delay=.013 if "Thumb" in label else .026 if "Index" in label else .036 if "Middle" in label else .048
		var t=smoothstep(delay,(.152 if pressed else .105)+delay,age)
		if not actor._bone_base.has(j):actor._bone_base[j]=rig.get_bone_pose_rotation(j)
		var target=rig.get_bone_pose_rotation(j)
		var open=rig.get_bone_rest(j).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(j,part[1].slerp(target,t).slerp(open,lean*.64))
	actor.press.pressure=hold*(1.-smoothstep(0.,.057,age))
	actor.enemy_face.tailor.hand_load(side,actor.press.pressure)
