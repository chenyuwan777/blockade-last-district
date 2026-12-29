extends RefCounted
## Live two-bone IK. All dimensions are metres in the same frame as GateBrace.
const Rifle=preload("res://scripts/rifle_pose.gd")
const DIGITS=["index","middle","ring","pinky","thumb"]
const SUPPORT=[[.064,.166,.395],[.079,.16,.36],[.07,.162,.33],[.08,.22,.236],[.206,.09,.06]]
const PRESS=[[.11,.04,.03],[.53,1.08,.7],[.65,1.04,.72],[.78,1.2,.8],[.5,.3,.3]]
var brace
var door
var window
var paneling=false
var left_window=false
var departing={}
var blend_time=.19
var working=false
var approaching=false
var originals={}
var joints=[]
var arms=[]
var transition={}
var elapsed=0.
var release=0.
var last_panel=Vector3.ZERO
var held_wrists={}
var goal=Vector3.ZERO
var weight=0.
var reaching=0.

func _init(state,panel=null):
	door=state
	window=panel
	brace=state

func begin(actor,data,dt):
	var rig=actor.skeleton
	for id in originals:rig.set_bone_pose_position(id,originals[id])
	originals.clear()
	var job=data.get("job","")
	var active=data.get("interacting",false) and (job=="gate" or (job=="panel" and window!=null)) and data.hp>0
	if working and paneling and not active:
		left_window=true
		# On cancellation the cassette moves down while the feet brake.
		# Keep the same world-space wrist reference as a finished panel.
		departing=held_wrists.duplicate()
		held_wrists.clear()
	paneling=job=="panel" and window!=null
	brace=window if paneling else door
	var distance=data.point.distance_to(data.destination.back()) if data.get("job","")=="gate" and not data.destination.is_empty() else INF
	var arriving=data.get("job","")=="gate" and data.moving and distance<1.32 and data.hp>0
	if (active or arriving)!=(working or approaching):
		if joints.is_empty():
			Rifle.prepare(actor)
			for side in ["L","R"]:
				for bone in ["UpperArm.","LowerArm.","Index1."]:
					joints.append(rig.find_bone(bone+side))
			arms=joints.duplicate()
			for item in Rifle.curls.values():joints.append(item.bone)
		for id in joints:transition[id]=rig.get_bone_pose_rotation(id)
		blend_time=.32 if not departing.is_empty() and window.secured else .19
		release=blend_time if not (active or arriving) else 0.
	if active or arriving:left_window=false
	working=active
	approaching=arriving
	var prep=smoothstep(0.,1.,(1.32-distance)/.96) if approaching else 1.
	release=maxf(0.,release-dt)
	elapsed=data.elapsed if working else 0.
	if release<=0.:
		left_window=false
		departing.clear()
	weight=prep if active or approaching else smoothstep(0.,blend_time,release)
	reaching=smoothstep(.865,1.31,elapsed)
	if paneling and working:
		last_panel=window.beam.origin
		var t=clampf(elapsed/.353,0.,1.)
		weight=lerpf(t,smoothstep(0.,1.,t),.455)
		reaching=smoothstep(.89,1.23,elapsed)
		var grasp=brace.beam*Vector3(-.445,-.088,-brace.HALF.z)
		grasp.y=maxf(grasp.y,window.PICKUP.y-.088)
		goal=grasp.lerp(brace.pin(brace.side),smoothstep(.69,1.14,elapsed))
	elif working or approaching:
		var edge=brace.beam*Vector3(brace.side*.42,.081,-brace.HALF.z)
		goal=edge.lerp(brace.pin(brace.side),smoothstep(.66,1.19,elapsed))

func posture(actor):
	var rig=actor.skeleton
	# Square the shoulders to the runners and hinge at the waist rather than
	# stretching the forearms to compensate for the pickup animation.
	var spine=rig.find_bone("spine_01")
	var across=rig.get_bone_global_pose(8).origin-rig.get_bone_global_pose(32).origin
	var twist=atan2(across.z,across.x)+brace.side*.19*reaching
	var lean=lerpf(.405,.255,brace.lift) if working else .09
	if paneling:lean=lerpf(.087,.136,brace.lift)
	var q=Quaternion(Vector3.RIGHT,lean*weight)*Quaternion(Vector3.UP,twist*weight)
	actor._set_global_bone_rotation(spine,q*rig.get_bone_global_pose(spine).basis.get_rotation_quaternion())
	var head=rig.find_bone("Head_2")
	var current=rig.get_bone_global_pose(head)
	var look=rig.to_local(goal)-current.origin
	if look.length_squared()<.0001:return
	var up=Vector3.RIGHT if absf(look.normalized().y)>.999 else Vector3.UP
	var aim=Basis.looking_at(look,up,true)
	var neutral=rig.get_bone_global_rest(head).basis
	# The eyes are about 10 cm above the head pivot. Leave the last
	# few degrees for the eye sockets rather than aiming the pivot itself.
	var dip=asin(clampf(.099/maxf(.2,look.length()),0.,.5))-.068
	aim=aim*Basis(Vector3.RIGHT,dip)
	var turn=(aim*neutral).get_rotation_quaternion()
	actor._set_global_bone_rotation(head,current.basis.get_rotation_quaternion().slerp(turn,.957*weight))

func fingers(actor,side,s,press):
	var rig=actor.skeleton
	for i in 5:
		for j in 3:
			var id=rig.find_bone("%s_%02d_%s"%[DIGITS[i],j+1,side.to_lower()])
			if not actor._bone_base.has(id):actor._bone_base[id]=rig.get_bone_pose_rotation(id)
			var local=rig.get_bone_rest(id)
			var bind=rig.get_bone_global_rest(id).basis.get_rotation_quaternion()
			var flex=lerpf(SUPPORT[i][j],PRESS[i][j],press)
			if paneling:flex*=smoothstep(.468,.544,elapsed)*(1.-brace.release)
			var delta=Quaternion(Vector3.FORWARD,flex*s)
			originals[id]=rig.get_bone_pose_position(id)
			rig.set_bone_pose_position(id,local.origin)
			rig.set_bone_pose_rotation(id,(local.basis.get_rotation_quaternion()*bind.inverse()*delta*bind).normalized())

func solve(actor):
	var rig=actor.skeleton
	for side in ["L","R"]:
		var s=1. if side=="L" else -1.
		var press=reaching if brace.side==s else 0.
		# In the bind pose fingers extend along +/-X and the palm faces -Y.
		# Calibrated against the weighted proximal pad and index fingertip.
		var rest=Basis(Vector3.BACK*s,Vector3.DOWN,Vector3.RIGHT*s)
		var carry=brace.beam.basis*Basis(Vector3.RIGHT,.025)*rest
		var push=Basis(Vector3.UP,.7*s)*Basis(Vector3.BACK,1.26*s)*rest
		var axis=carry.slerp(push,press)
		var from=brace.support(s)+brace.beam.basis*Vector3(.04365*s,-.02995,-.16584)
		var to=brace.pin(s)-Vector3(.11979*s,.03402,.15974)
		var wrist:Vector3
		if paneling:
			# Slide in only after the spring has lifted the edge past the sill.
			var carry_in=smoothstep(.410,.549,elapsed)
			var ready=actor.global_position+Vector3(.255*s,.846,-.037)
			wrist=ready.lerp(from,carry_in).lerp(to,press)
			wrist.y=maxf(wrist.y,actor.global_position.y+.824)
			wrist.y-=.029*sin(PI*carry_in)+.099*sin(PI*press)
			wrist.z-=.105*sin(PI*press)
			wrist+=Vector3(.018*s,-.058+.03*press,-.104)*brace.release
		else:
			var low=actor.global_position+Vector3(.18*s,1.083,.135)
			var under=Vector3(from.x,from.y-.008,low.z)
			var lower=smoothstep(0.,.125,elapsed)*smoothstep(.63,1.,brace.location)
			var slide=smoothstep(.092,.24,elapsed)*smoothstep(.82,1.,brace.location)
			wrist=low.lerp(under,lower).lerp(from,slide).lerp(to,press)
			wrist.z-=.104*sin(PI*press)
			wrist.y-=.048*sin(PI*press)
		var hand=Rifle.hand_frames[side]
		var pole=actor.global_position+Vector3(s*.41,1.,.015)
		actor._aim_arm(side,wrist,pole)
		var rotation=rig.global_basis.inverse()*axis*hand.rest
		actor._set_global_bone_rotation(hand.bone,rotation.get_rotation_quaternion())
		fingers(actor,side,s,press)
	blend(actor,weight)
	if paneling and working:
		# Save the solved world pose before a new order rotates the character.
		for side in ["L","R"]:
			held_wrists[side]=rig.global_transform*rig.get_bone_global_pose(Rifle.hand_frames[side].bone)

func blend(actor,t):
	if t>=1.:return
	var rig=actor.skeleton
	# Crossing a newly closed window requires a curved return in world
	# space. A local shoulder blend alone swings the palm into the planks.
	for side in departing:
		var id=Rifle.hand_frames[side].bone
		var target=rig.global_transform*rig.get_bone_global_pose(id)
		var wrist=departing[side].interpolate_with(target,t)
		wrist.origin.z-=.117*sin(PI*t)
		if not window.secured:
			var retreat=sin(PI*sqrt(t))
			var follow=window.beam.origin-last_panel
			wrist.origin.y+=maxf(-.064,follow.y)*(1.-t)-.134*retreat
			wrist.origin.z+=minf(0.,follow.z)*(1.-t)-.101*retreat
		var pole=actor.global_position+Vector3(.41 if side=="L" else -.41,1.,.015)
		actor._aim_arm(side,wrist.origin,pole)
		actor._set_global_bone_rotation(id,(rig.global_basis.inverse()*wrist.basis).get_rotation_quaternion())
	for id in transition:
		if not departing.is_empty() and id in arms:continue
		var current=rig.get_bone_pose_rotation(id)
		if not actor._bone_base.has(id):actor._bone_base[id]=current
		rig.set_bone_pose_rotation(id,transition[id].slerp(current,t))
