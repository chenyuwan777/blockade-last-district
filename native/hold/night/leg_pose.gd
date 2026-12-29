extends RefCounted
## Analytic two-joint legs, solved after the source clip and before the hands.
## All distances in metres. The boot hardware and the skinned outsole share
## the same rest-space transform at the ankle.
const Ground=preload("res://hold/night/ground.gd")
var rest=[]
var lengths=[]
var thigh=[]
var origin=[]
var targets=[Transform3D.IDENTITY,Transform3D.IDENTITY]
var pelvis_drop=0.
var delta=0.
var restore_hips=false
var hips=Vector3.ZERO
var animated_offsets={}

func bind(rig:Skeleton3D):
	for i in 2:
		var ankle=rig.find_bone("foot_l" if i==0 else "foot_r")
		var calf=rig.get_bone_parent(ankle)
		var hip=rig.get_bone_parent(calf)
		thigh.append(hip)
		var a=rig.get_bone_global_rest(hip)
		var b=rig.get_bone_global_rest(calf)
		var c=rig.get_bone_global_rest(ankle)
		rest.append([a,b,c])
		lengths.append(Vector2(a.origin.distance_to(b.origin),b.origin.distance_to(c.origin)))
		var pad=Vector3(.091 if i==0 else -.091,Ground.LUG_Y,0.)
		origin.append(Transform3D(c.basis,c.origin-pad))

func restore(rig):
	for id in animated_offsets:rig.set_bone_pose_position(id,animated_offsets[id])
	animated_offsets.clear()
	if restore_hips:
		rig.set_bone_pose_position(1,hips)
		restore_hips=false

func solve(actor,feet):
	var rig=actor.skeleton
	if thigh.is_empty():bind(rig)
	var local=rig.global_transform.affine_inverse()
	var drop=0.
	# The centre of mass rises as the last loaded boot releases.
	if feet.rebound>0. or feet.stair_mix>0. or feet.check_stride>.0001 or absf(feet.lateral)>.0001:
		hips=rig.get_bone_pose_position(1)
		restore_hips=true
		var root=rig.get_bone_global_pose(rig.get_bone_parent(1))
		# Lateral weight shift starts after sole contact. Push off the
		# lower tread, then absorb the next landing through both knees.
		var lift=feet.rebound+feet.effort*(.019 if feet.incline>0. else .007)
		lift-=feet.stair_mix*.035+feet.impact*(.025 if feet.incline<0. else .016)
		var sway=Vector3(.031*feet.balance+.023*feet.lateral,lift-.024*feet.check_stride,.018*feet.incline)
		rig.set_bone_pose_position(1,hips+root.basis.inverse()*sway)
	for i in 2:
		# Source clips key translations as well as rotations. A sprint
		# shortens the calf and thigh by up to 58 mm together. Restore
		# the adult's bind lengths before solving the two links.
		for id in [thigh[i]+1,thigh[i]+2]:
			animated_offsets[id]=rig.get_bone_pose_position(id)
			rig.set_bone_pose_position(id,rig.get_bone_rest(id).origin)
		var target=local*feet.boots[i].frame*origin[i]
		targets[i]=target
		var leg=target.origin-rig.get_bone_global_pose(thigh[i]).origin
		var span=lengths[i].x+lengths[i].y-.002
		var available=sqrt(maxf(.0001,span*span-leg.x*leg.x-leg.z*leg.z))
		drop=maxf(drop,-leg.y-available)
	# Redistribute reach through the pelvis instead of lengthening a shin.
	# Return gradually to the source clip after releasing the loaded foot.
	pelvis_drop=maxf(drop,pelvis_drop-1.44*delta)
	if pelvis_drop>.00001:
		if not restore_hips:hips=rig.get_bone_pose_position(1)
		restore_hips=true
		var parent=rig.get_bone_global_pose(rig.get_bone_parent(1))
		rig.set_bone_pose_position(1,rig.get_bone_pose_position(1)-parent.basis.inverse()*Vector3.UP*pelvis_drop)
	for i in 2:
		var hip=thigh[i]
		var a=rig.get_bone_global_pose(hip).origin
		var end=targets[i].origin
		var axis=a.direction_to(end)
		var d=maxf(a.distance_to(end),.0001)
		var upper=lengths[i].x
		var lower=lengths[i].y
		var along=(upper*upper-lower*lower+d*d)/(2.*d)
		var bend=sqrt(maxf(0.,upper*upper-along*along))
		var toe=local.basis*feet.boots[i].frame.basis.z
		var pole=Vector3(0.,0.,.68)+toe*.32+Vector3.RIGHT*(.07 if i==0 else -.07)
		var knee=a+axis*along+pole.slide(axis).normalized()*bend
		var bind_pose=rest[i]
		for segment in 2:
			var source=bind_pose[segment]
			var dir=source.origin.direction_to(bind_pose[segment+1].origin)
			var dst=a.direction_to(knee) if segment==0 else knee.direction_to(end)
			var rot_axis=dir.cross(dst)
			var turn=Quaternion(rot_axis.normalized(),atan2(rot_axis.length(),dir.dot(dst))) if rot_axis.length_squared()>.000000000001 else Quaternion.IDENTITY
			actor._set_global_bone_rotation(hip+segment,turn*source.basis.get_rotation_quaternion())
		actor._set_global_bone_rotation(hip+2,targets[i].basis.orthonormalized().get_rotation_quaternion())
