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
	span=.374 if pressed else .296 if not approach else .245
	hold=actor.press.pressure if pressed else 0.
	heel=rig.global_transform*rig.get_bone_global_pose(0).origin-actor.global_position
	pitch=(1. if side=="L" else -1.)
	for key in ["mixamorig_Spine","mixamorig_Spine1","Torso","mixamorig_Neck","Head_2",
			"mixamorig_LeftShoulder","mixamorig_RightShoulder","UpperArm.L","UpperArm.R",
			"LowerArm.L","LowerArm.R","Index1.L","Index1.R"]:
		var id=rig.find_bone(key)
		if id<0:continue
		var rot=(rig.global_basis*rig.get_bone_global_pose(id).basis).orthonormalized().get_rotation_quaternion()
		pose.append([id,rot,key])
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
	for part in pose:dest.append(frame*rig.get_bone_global_pose(part[0]).basis.get_rotation_quaternion())
	for i in pose.size():
		var part=pose[i]
		var label=part[2]
		var arm=i>=7
		var active=arm and label.ends_with(side)
		var duration=span*(1. if active else .84 if arm else .78)
		var t=smoothstep(0.,duration,age)
		var q=part[1].slerp(dest[i],t)
		var amount=.23 if label=="Torso" else .142 if i<5 else .25
		if arm:amount=-.31 if active and i>=9 else -.10
		# Bend about the world right axis towards the collapsed panel.
		q=Quaternion(Vector3.RIGHT,-amount*lean)*q
		if label=="Torso":q=Quaternion(Vector3.BACK,pitch*lean*.071)*q
		actor._set_global_bone_rotation(part[0],frame.inverse()*q)
	for part in fingers:
		var j=part[0]
		var t=smoothstep(.012,.174 if pressed else .13,age)
		if not actor._bone_base.has(j):actor._bone_base[j]=rig.get_bone_pose_rotation(j)
		var target=rig.get_bone_pose_rotation(j)
		var open=rig.get_bone_rest(j).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(j,part[1].slerp(target,t).slerp(open,lean*.64))
	actor.press.pressure=hold*(1.-smoothstep(0.,.057,age))
	actor.enemy_face.tailor.hand_load(side,actor.press.pressure)
