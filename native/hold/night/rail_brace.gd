extends RefCounted
## Free hand only, after a confirmed miss. The attack tip, its target and
## the health ledger belong to the other arm and to the fixed-step sim.
const Rail=preload("res://hold/night/stair_rail.gd")
var number=-1
var side=""
var axis=0.
var normal=Vector3.ZERO
var anchor=Vector3.ZERO
var weight=0.
var indices=PackedInt32Array()
var touch=-1
var gap=INF
var palm_gap=INF
var max_reach=0.
var palm_frame:Basis
var contact_frame:Basis
var base:Vector3
var installed=[]
var support_pressure=0.
var twist=0.
var rail_direction:Vector3
const DIGITS=["Index","Middle","Ring","Pinky","Thumb"]
const BEND=[Vector3(.08,.13,.06),Vector3(.02,.095,.045),Vector3(.12,.19,.08),Vector3(.21,.32,.11),Vector3(-.11,.19,.13)]
const SPLAY=[.062,.015,-.045,-.109,-.093]

static func bind_frame(rig,hand):
	var root=rig.get_bone_global_rest(rig.find_bone("Index1."+hand)).origin
	var prefix="mixamorig_"+("Right" if hand=="R" else "Left")+"Hand"
	var tip=rig.get_bone_global_rest(rig.find_bone(prefix+"Middle1")).origin
	var index=rig.get_bone_global_rest(rig.find_bone(prefix+"Index1")).origin
	var little=rig.get_bone_global_rest(rig.find_bone(prefix+"Pinky1")).origin
	var along=root.direction_to(tip)
	var up=along.cross(index-little).normalized()*(1. if hand=="R" else -1.)
	return Basis(along,up.cross(along),up)


func choose(actor,attack):
	number=attack.serial
	side=""
	indices.clear()
	if attack.runner:return
	var surface=actor.contact_surface
	var hand="L" if attack.arm=="R" else "R"
	var arm=surface.joint("UpperArm."+hand)
	var elbow=surface.joint("LowerArm."+hand)
	var palm=surface.joint("Index1."+hand)
	max_reach=arm.distance_to(elbow)+palm.distance_to(elbow)-.012
	for x in installed:
		var end=Rail.top(x)
		var bottom=Rail.bottom(x)
		var tangent=end.direction_to(bottom)
		var nearest=Geometry3D.get_closest_point_to_segment(arm,end+tangent*.14,bottom-tangent*.14)
		if arm.distance_to(nearest)>max_reach+.028:continue
		if (arm.x-actor.global_position.x)*(x-actor.global_position.x)<0.:continue
		side=hand
		axis=x
		rail_direction=tangent
		normal=(Vector3.RIGHT*signf(arm.x-x)+Vector3.UP.slide(tangent)*.69).normalized()
		palm_frame=bind_frame(actor.skeleton,side)
		base=nearest
		anchor=nearest+normal*(Rail.DIAMETER*.5+.0025)
		contact_frame=Basis(tangent,normal.cross(tangent),normal)
		for i in surface.rest.size():
			var label=surface.label(i)
			if label[2]==side and ("Hand" in label[0] or "Index1" in label[0]):indices.append(i)
		break

func pose_digits(actor,prefix,rotation,w):
	var rig=actor.skeleton
	for digit in DIGITS.size():
		var phalanx=rotation
		for j in 3:
			var name=prefix+DIGITS[digit]+str(j+1)
			var bone=rig.find_bone(name)
			if bone<0:continue
			var start=rig.get_bone_global_pose(bone).basis.get_rotation_quaternion()
			var load=1.-support_pressure*(.25 if digit<3 else .13)
			var curl=BEND[digit][j]*load
			if j==0:phalanx=phalanx*Basis(palm_frame.z,SPLAY[digit]*(1. if side=="R" else -1.))
			phalanx=phalanx*Basis(palm_frame.y,curl)
			var turn=phalanx*rig.get_bone_global_rest(bone).basis
			actor._set_global_bone_rotation(bone,start.slerp(turn.orthonormalized().get_rotation_quaternion(),w))

func solve(actor,attack):
	weight=0.
	support_pressure=0.
	twist=0.
	touch=-1
	gap=INF
	palm_gap=INF
	if attack==null or not attack.resolved or attack.hit or attack.runner:return
	if number!=attack.serial:choose(actor,attack)
	if side=="" or indices.is_empty() or not installed.has(axis):return
	var t=attack.elapsed-attack.contact_at
	weight=lerpf(smoothstep(0.,.145,t),clampf(t/.145,0.,1.),.46)*(1.-smoothstep(.218,.391,t))
	if weight<.00001:return
	var surface=actor.contact_surface
	var rig=actor.skeleton
	var limb=surface.joint("UpperArm."+side)
	var wrist=surface.joint("Index1."+side)
	var elbow=surface.joint("LowerArm."+side)
	var hand_id=rig.find_bone("Index1."+side)
	var prefix="mixamorig_"+("Right" if side=="R" else "Left")+"Hand"
	var pose=rig.get_bone_global_pose(hand_id).basis.get_rotation_quaternion()
	var local=rig.global_basis.orthonormalized().inverse()
	var rot=local*contact_frame*palm_frame.inverse()
	var target=anchor+normal*.017-rail_direction*.049
	weight*=1.-smoothstep(max_reach-.008,max_reach+.018,limb.distance_to(target))
	if weight<.00001:return
	support_pressure=weight*smoothstep(.086,.173,t)*(1.-smoothstep(.19,.302,t))
	var facing=pose.slerp((rot*rig.get_bone_global_rest(hand_id).basis).orthonormalized().get_rotation_quaternion(),weight)
	var pole=limb+Vector3.DOWN*.32-rail_direction*.13+normal*.066
	var aim=wrist.lerp(target,weight)+normal*.012*sin(PI*weight)
	var turn_id=rig.find_bone("LowerArm."+side)
	var neutral=rig.get_bone_global_pose(turn_id).basis.get_rotation_quaternion()
	var shoulder_id=rig.find_bone("UpperArm."+side)
	var original=rig.get_bone_global_pose(shoulder_id).basis.get_rotation_quaternion()
	for iteration in 4:
		actor._set_global_bone_rotation(shoulder_id,original)
		actor._set_global_bone_rotation(turn_id,neutral)
		var line=limb.direction_to(aim)
		var start_line=limb.direction_to(wrist)
		var end_line=limb.direction_to(target)
		# Transport the two elbow planes before interpolating them. Projecting
		# a single world pole directly can cross a singularity mid-reach.
		var radial=Quaternion(start_line,line)*(elbow-limb).slide(start_line)
		var towards=Quaternion(end_line,line)*(pole-limb).slide(end_line)
		var swivel=radial.signed_angle_to(towards,line)
		var bend=radial.rotated(line,swivel*weight)
		actor._aim_arm(side,aim,limb+bend)
		var roll_axis=(local*(surface.joint("Index1."+side)-surface.joint("LowerArm."+side))).normalized()
		var forearm=rig.get_bone_global_pose(turn_id).basis
		var back=forearm*rig.get_bone_global_rest(turn_id).basis.inverse()*palm_frame.z
		var from=back.slide(roll_axis)
		var to=(local*normal).slide(roll_axis)
		# When the arm lines up with the rail normal its projection
		# has no reliable roll direction. Relax back into the free
		# reach along the same pronation arc, even on a skipped tick.
		var roll=1.12 if side=="R" else -1.12
		var align=smoothstep(.15,.48,minf(from.length(),to.length()))*smoothstep(.6,.95,weight)
		if align>0.:
			var measured=from.signed_angle_to(to,roll_axis)
			roll=lerpf(roll,clampf(roll+wrapf(measured-roll,-PI,PI),-1.27,1.27),align)
		twist=roll*weight*.69
		actor._set_global_bone_rotation(turn_id,Quaternion(roll_axis,twist)*forearm.get_rotation_quaternion())
		actor._set_global_bone_rotation(hand_id,facing)
		if iteration==0:pose_digits(actor,prefix,rot,weight)
		surface.pose()
		gap=INF
		palm_gap=INF
		for k in indices:
			var point=surface.vertex(k)
			var d=point.distance_to(Rail.closest(point,axis))-Rail.DIAMETER*.5
			if d<gap:
				touch=k
				gap=d
			if surface.label(k)[0].begins_with("Index1."):palm_gap=minf(palm_gap,d)
		if weight<.999 and gap>.005:break
		var required=.0028-.00128*support_pressure if weight>.999 else .0048
		var correction=clampf(gap-required,-.045,.042 if weight>.999 else 0.)
		if absf(correction)<.00008:break
		aim=limb+(aim-limb-normal*correction).limit_length(max_reach)
