extends RefCounted
## Select a single authored jacket vertex and a hand surface point. Neither
## selection changes with the camera or jumps to the next target on a miss.
const Ground=preload("res://hold/night/ground.gd")
var active=-1
var ring
var column=0
var finger=-1
var sleeve=""
var planted=""
var clearance=0.
var palm_candidates={}
var guarded_flank=Vector3.ZERO
var contact_serial=-1
var loaded_palm=Quaternion.IDENTITY
var free_palm=Quaternion.IDENTITY

# When a rifleman's raised elbow covers the yoke, hook the exposed
# sleeve from the outside. Keep one material vertex throughout the lunge.
func _screened_sleeve(guard,swing,garment,preferred):
	if not guard.outfit.get("has_rest") or swing.runner or preferred=="shoulders":return
	var across=Vector3.UP.cross(swing.forward)*(1. if swing.arm=="L" else -1.)
	var contact=_skin(guard.skeleton,guard.outfit.take.skin,ring)*ring.rest[column]
	for patch in garment.patches:
		if patch.label!=preferred:continue
		var band=patch.rings[8]
		var f=_skin(guard.skeleton,guard.outfit.take.skin,band)
		var centre=Vector3.ZERO
		var edge=-INF
		var selected=0
		for j in band.rest.size():
			var p=f*band.rest[j]
			centre+=p
			if (p-contact).dot(across)>edge:
				selected=j
				edge=(p-contact).dot(across)
		centre/=band.rest.size()
		var delta=centre-contact
		if delta.dot(swing.forward)>-.016 or absf(delta.dot(across))>.13 or absf(delta.y)>.216:return
		if (f*band.rest[selected]-swing.origin).length_squared()>(contact-swing.origin).length_squared():return
		ring=band
		column=selected
		sleeve=preferred
		guarded_flank=across


func locate(guard,swing,garment):
	swing.requires_sample=true
	var rig=guard.skeleton
	var starting=swing.serial!=active
	if starting:
		active=swing.serial
		guarded_flank=Vector3.ZERO
		ring=null
		finger=-1
		sleeve="shoulders" if swing.part=="torso" else "left" if swing.side=="L" else "right"
		if garment!=null:
			# Use the combat mesh's rest coordinates and skin weights. Do not
			# resample rain sweeps or touch their previous-step transforms.
			var best=INF
			var preferred=sleeve
			for patch in garment.patches:
				if patch.label=="helmet":continue
				for j in patch.rings.size():
					if patch.label!="shoulders" and (j<2 or j>5):continue
					var row=patch.rings[j]
					var frame=_skin(rig,guard.outfit.take.skin,row)
					for k in row.rest.size():
						var point=frame*row.rest[k]
						# A raised shoulder nearer the reaching hand can
						# cover the intended torso, even for a runner.
						var delta=point-swing.aim
						var dist=delta.length_squared()+.065*delta.dot(swing.forward)
						if patch.label!=preferred:dist+=.0036
						if dist<best:
							sleeve=patch.label
							ring=row
							column=k
							best=dist
			if ring!=null:_screened_sleeve(guard,swing,garment,preferred)
	if ring!=null:
		if starting:
			# The continuous jacket panel includes the shoulder yoke as
			# well as the chest. Classify the actual site in bind space.
			var at=ring.rest[column]
			var yoke=absf(at.x)>.112 and at.y>1.38
			swing.part="shoulder" if sleeve!="shoulders" or yoke else "torso"
			swing.side="L" if at.x>0. else "R"
		swing.surface=_skin(rig,guard.outfit.take.skin,ring)*ring.rest[column]
	else:
		var bone="Torso" if swing.part=="torso" else "UpperArm."+swing.side
		swing.surface=rig.global_transform*rig.get_bone_global_pose(rig.find_bone(bone)).origin-swing.forward*.09
	if starting:swing.aim=swing.surface

func _skin(rig,skin,row):
	var x=Vector3.ZERO
	var y=Vector3.ZERO
	var z=Vector3.ZERO
	var origin=Vector3.ZERO
	for i in row.ids.size():
		var bone=row.ids[i]
		var t=rig.global_transform*rig.get_bone_global_pose(bone)*skin.get_bind_pose(bone)
		x+=row.weights[i]*t.basis.x
		y+=row.weights[i]*t.basis.y
		z+=row.weights[i]*t.basis.z
		origin+=row.weights[i]*t.origin
	return Transform3D(Basis(x,y,z),origin)

func lean(actor,swing):
	var drive=swing.extension
	var crouch=swing.crouch
	var side=1. if swing.arm=="L" else -1.
	var runner=swing.runner
	var local=actor.global_basis.inverse()*swing.forward
	var bend=Vector3.UP.cross(local)
	var reach=clampf(swing.origin.distance_to(swing.anchor)-.56,0.,.43)
	var missed=swing.resolved and not swing.hit
	var overshoot=0.
	if missed:
		var after=swing.elapsed-swing.contact_at
		overshoot=smoothstep(0.,.09,after)*(1.-smoothstep(.10,.33,after))
	actor.turn("mixamorig_Spine",bend,(.22 if runner else .17)*drive+.09*overshoot)
	actor.turn("Torso",bend,(.21 if runner else .17)*drive-.17*crouch)
	actor.turn("Torso",Vector3.UP,side*(.14*crouch-.21*drive))
	actor.turn("Head_2",bend,-.24*drive)
	actor.turn("UpperArm."+("R" if side>0. else "L"),Vector3.RIGHT,(.46 if runner else -.21)*drive)
	for label in ["mixamorig_Left","mixamorig_Right"]:
		var knee=(.42 if runner else .16)*crouch+.16*overshoot
		actor.turn(label+"UpLeg",Vector3.RIGHT,-knee)
		actor.turn(label+"Leg",Vector3.RIGHT,1.7*knee)
		actor.turn(label+"Foot",Vector3.RIGHT,-.7*knee)
	var stride=reach*(.72 if runner else .542)
	actor.model.position+=local*(stride*drive-(.064 if runner else .021)*crouch+.065*overshoot)
	if actor.motion!=null:return
	# The front toe takes the new step. Raise the hips over the riser
	# and leave a brief flight interval only for the runner.
	var lift=-INF
	for leg in ["mixamorig_LeftToeBase","mixamorig_RightToeBase"]:
		var toe=actor.contact_surface.joint(leg)
		var above=Ground.surface(toe)[1]+.009-toe.y
		if above>lift:
			lift=above
			planted=leg
	var air=0.
	if runner and not swing.resolved:
		air=.086*sin(PI*drive)
	var correction=clampf(lift,-.18,.23)*swing.weight+air
	actor.model.position.y+=correction
	clearance=correction-lift
	if runner and swing.due() and absf(clearance)<.003:
		var toe=actor.contact_surface.joint(planted)
		var ankle=actor.contact_surface.joint(planted.replace("ToeBase","Foot"))
		var heading=atan2(toe.x-ankle.x,toe.z-ankle.z)
		var front=Vector3(sin(heading),0.,cos(heading))
		var at=Ground.surface(toe)
		toe.y=at[1]
		swing.landing={"toe":toe,"heading":heading,"center":toe-front*Ground.row_z(10),
			"side":0 if "Left" in planted else 1,"surface":at[0]}

func _finger(actor,swing,wrist):
	var skin=actor.contact_surface
	if not palm_candidates.has(swing.arm):
		var list=PackedInt32Array()
		for k in skin.samples:
			var tag=skin.label(k)
			if tag[2]==swing.arm and ("Hand" in tag[0] or "Index1" in tag[0]):list.append(k)
		palm_candidates[swing.arm]=list
	var far=0.
	for k in palm_candidates[swing.arm]:
		var dist=skin.vertex(k).distance_squared_to(wrist)
		if dist>far:
			finger=k
			far=dist

func solve(actor,swing):
	var rig=actor.skeleton
	var skin=actor.contact_surface
	var wrist_id=rig.find_bone("Index1."+swing.arm)
	var wrist=skin.joint("Index1."+swing.arm)
	var arm=skin.joint("UpperArm."+swing.arm)
	swing.shoulder=arm
	var along=swing.forward
	var lead=1. if swing.arm=="L" else -1.
	var engaged=swing.committed() and swing.victim.hp>0. and (not swing.resolved or swing.hit)
	if swing.victim.point.distance_squared_to(swing.anchor)>.0009:engaged=false
	var goal=swing.surface if engaged else swing.aim
	var direction=(arm.direction_to(goal)-guarded_flank*.965).normalized()
	var w=swing.extension
	var pull=swing.crouch
	var side=Vector3.UP.cross(along)*lead
	var elbow=arm+side*.37+Vector3.DOWN*.32-along*.1
	var hand="mixamorig_"+("Left" if lead>0. else "Right")+"Hand"
	var curl=clampf((.5*pull+.92*smoothstep(swing.contact_at,swing.contact_at+.084,swing.elapsed))*swing.weight,0.,1.)
	for digit in ["Index","Middle","Ring","Pinky"]:
		for j in [1,2,3]:
			actor.turn(hand+digit+str(j),Vector3.RIGHT,(.15 if j==1 else .34)*curl)
	skin.pose()
	if finger<0:_finger(actor,swing,wrist)
	if finger<0:return
	var offset=skin.vertex(finger)-wrist
	var palm=rig.get_bone_global_pose(wrist_id).basis.get_rotation_quaternion()
	var relative=rig.global_basis.orthonormalized().inverse()
	var orient=Quaternion((relative*offset).normalized(),(relative*direction).normalized())*palm
	var target=goal-direction*(offset.length()+.0015)
	if guarded_flank!=Vector3.ZERO:
		# Supinate the reaching hand, then release laterally as the
		# shoulder recoils instead of pulling through the bent elbow.
		orient=Quaternion((relative*direction).normalized(),.75*lead)*orient
		if swing.hit:
			target+=guarded_flank*.048*smoothstep(.0,.071,swing.elapsed-swing.contact_at)
	var start=wrist.lerp(arm+along*.19+side*.145-Vector3.UP*.23,pull)
	var place=start.lerp(target,w)
	if w+pull>.00001:
		actor._aim_arm(swing.arm,place,elbow)
		# Once the sleeve has taken the load, unwind from the last
		# contact, not a fresh shortest arc to a retreating target.
		if swing.elapsed<=swing.contact_at+.00001:
			contact_serial=swing.serial
			loaded_palm=orient
			free_palm=palm if palm.dot(orient)>=0. else -palm
		elif contact_serial==swing.serial:
			orient=loaded_palm
			if free_palm.dot(palm)<0.:palm=-palm
			free_palm=palm
		var release=swing.elapsed>swing.contact_at+.00001 and contact_serial==swing.serial
		var pose=orient.slerpni(palm,1.-w).normalized() if release else palm.slerp(orient,w)
		actor._set_global_bone_rotation(wrist_id,pose)
	skin.pose()
	swing.tip=skin.vertex(finger)
	swing.pose_sampled=true
