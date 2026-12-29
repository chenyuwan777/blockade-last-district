extends RefCounted
## A moving limb, not an attack clip. The loaded pad deforms in bind space.
const Rail=preload("res://hold/night/rail_brace.gd")
var wrist=[]
var palm=[]
var pads=[]
var delta=[]
var tips=[]
var trim=[]
var bind=-1
var local_side=""
var pressure=0.
var gathering=[null,null]
var folded_hand=[null,null]
var pronation=[null,null]


func configure(a,side):
	if local_side==side:return
	local_side=side
	var kit=a.enemy_face.tailor
	var mesh=kit.core.mesh
	var xyz=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shape=mesh.surface_get_blend_shape_arrays(0)[0 if side=="L" else 1][Mesh.ARRAY_VERTEX]
	var region=kit.ranges["pad"+side]
	bind=kit.index["Index1."+side]
	pads.clear()
	delta.clear()
	tips.clear()
	for j in range(3,18,2):
		for k in range(4,17,2):
			var i=region.x+j*21+k
			pads.append(xyz[i])
			delta.append(shape[i]-xyz[i])
	for n in 2:
		var hand="L" if n==0 else "R"
		wrist.append(a.skeleton.find_bone("Index1."+hand))
		palm.append(Rail.bind_frame(a.skeleton,hand))
	var s=a.contact_surface
	var used=PackedByteArray()
	used.resize(s.rest.size())
	for i in a.model.find_child("geometry_0",true,false).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:used[i]=1
	for i in s.rest.size():
		if not used[i]:continue
		var tag=s.label(i)
		if tag[2]==side and ("Hand" in tag[0] or "Index1" in tag[0]):tips.append(i)
	# The fine nail plate and the permanent nail bed share a surface.
	trim.clear()
	for item in [kit.core,kit.close]:
		var arr=item.mesh.surface_get_arrays(0)
		var verts=arr[Mesh.ARRAY_VERTEX]
		var joints=arr[Mesh.ARRAY_BONES]
		var weights=arr[Mesh.ARRAY_WEIGHTS]
		for k in verts.size():
			var label=s.labels[joints[k*4]]
			if label[2]!=side or "Hand" not in label[0]:continue
			trim.append([verts[k],joints[k*4],weights[k*4],joints[k*4+1],weights[k*4+1]])

func lean(a,r):
	var through=a.global_basis.inverse()*Vector3.FORWARD
	var bend=Vector3.UP.cross(through)
	var side=1. if r.side=="R" else -1.
	a.turn("mixamorig_Spine",bend,(.102 if r.runner else .075)*r.drive-.052*r.brace)
	a.turn("Torso",bend,.089*r.drive-.067*r.brace)
	a.turn("Torso",Vector3.UP,side*(.115*r.drive-.19*r.brace))
	a.turn("Head_2",bend,-.11*r.drive+.06*r.brace)
	a.turn("Head_2",Vector3.UP,-side*.087*r.drive)

func set_arm(a,r,j,active):
	var rig=a.skeleton
	var side="R" if j else "L"
	var x=1. if j else -1.
	var skin=a.contact_surface
	var start=skin.joint("Index1."+side)
	var shoulder=skin.joint("UpperArm."+side)
	var elbow=skin.joint("LowerArm."+side)
	var w=r.weight
	var board=r.panel.board_at(r.anchor.y,r.hp)
	var edge=r.panel.face(r.anchor.x,r.anchor.y,board)
	var drive=r.drive
	var folded=a.global_position+Vector3(x*.247,1.003 if r.runner else .97,-.257)
	folded.y+=r.lift*.134+r.brace*.04
	folded.z+=.119*r.brace
	var goal=Vector3(r.anchor.x,r.anchor.y-.033,edge+.024)
	var target=folded.lerp(goal,drive) if active else a.global_position+Vector3(x*.242,.893+.159*r.lift,-.238+.105*r.drive)
	# The unused fingertips fold inwards beside the bent ribs. Give
	# the passive elbow room when a walker twists into the door.
	if not active and not r.runner:
		target+=Vector3(.076*x,0.,-.036)
	var pole=shoulder+Vector3(x*.26,-.25 if r.runner else .085,.52)
	var aim=start.lerp(target,w)
	var axis=shoulder.direction_to(aim)
	var radial=(elbow-shoulder).slide(axis)
	var plane=(pole-shoulder).slide(axis)
	if radial.length_squared()>.00001 and plane.length_squared()>.00001:
		pole=shoulder+radial.rotated(axis,radial.signed_angle_to(plane,axis)*w)
	var hand=wrist[j]
	var rest=rig.get_bone_global_rest(hand).basis
	var old=rig.get_bone_global_pose(hand).basis.get_rotation_quaternion()
	var turn=Basis(Vector3.UP,x*.486)*Basis(Vector3.FORWARD,-x*(.18+.27*(1.-drive)))*Basis(Vector3.RIGHT,.13+.47*(1.-drive))
	var along=turn*Vector3.UP
	var normal=turn*Vector3.BACK
	var rot=rig.global_basis.orthonormalized().inverse()*Basis(along,normal.cross(along),normal)*palm[j].inverse()
	# Catch the incoming wrist in the shoulder frame. The free swing can
	# cross the antipode of the shutter normal as the torso turns. Pick
	# the pronation arc once, then transport it all the way to palm load.
	var to=(rot*rest).orthonormalized().get_rotation_quaternion()
	if r.age<0 and w<1.:
		if gathering[j]!=r:
			gathering[j]=r
			folded_hand[j]=old
			pronation[j]=old
		old=folded_hand[j]
		if pronation[j].dot(to)<0.:to=-to
		pronation[j]=to
	var face=old.slerpni(to,w).normalized() if w<1. and r.age<0 else old.slerp(to,w)
	a._aim_arm(side,aim,pole)
	var lower=rig.find_bone("LowerArm."+side)
	var axis_local=rig.global_basis.orthonormalized().inverse()*skin.joint("LowerArm."+side).direction_to(skin.joint("Index1."+side))
	var roll=.47*x*w*(1.-.76*drive)
	a._set_global_bone_rotation(lower,Quaternion(axis_local.normalized(),roll)*rig.get_bone_global_pose(lower).basis.get_rotation_quaternion())
	a._set_global_bone_rotation(hand,face)
	var prefix="mixamorig_"+("Right" if j else "Left")+"Hand"
	for d in 5:
		# Pose the knuckles relative to the transported metacarpals.
		var basis=Basis(face)*rest.inverse()
		for k in 3:
			var id=rig.find_bone(prefix+Rail.DIGITS[d]+str(k+1))
			if id<0:continue
			var curl=(.12+.026*d)*(1.-drive if active else 1.) if d<4 else 0.
			if k==0:basis*=Basis(palm[j].z,-x*Rail.SPLAY[d])
			basis*=Basis(palm[j].y,curl)
			if d==4 and k==0:basis=Basis(rig.global_basis.orthonormalized().inverse()*Vector3.UP,x*.92)*basis
			var angle=(basis*rig.get_bone_global_rest(id).basis).orthonormalized().get_rotation_quaternion()
			a._set_global_bone_rotation(id,rig.get_bone_global_pose(id).basis.get_rotation_quaternion().slerp(angle,w))
	if not active or drive<.65:return
	# Approach the actual outer surface, retain the wrist angle while the
	# elbow flexes. Never lengthen the chain when the target is out of range.
	var wanted=.00035+.204*(1.-drive)
	if a.flinch>.22:wanted+=.10*a.flinch
	for i in 5:
		skin.pose()
		var frame=rig.global_transform*rig.get_bone_global_pose(hand)*skin.skin.get_bind_pose(bind)
		r.gap=INF
		for k in pads.size():
			var p=frame*(pads[k]+delta[k]*pressure)
			var dist=p.z-edge
			if dist>r.gap+.009:continue
			var b=r.panel.board_at(p.y,r.hp)
			dist=p.z-r.panel.face(p.x,p.y,b)
			if dist>=r.gap:continue
			r.gap=dist
			r.point=p
			r.board=b
			r.sample=k
		for k in tips:
			var p=skin.vertex(k)
			if p.z>r.gap+7.796:continue
			var b=r.panel.board_at(p.y,r.hp)
			var dist=p.z-r.panel.face(p.x,p.y,b)
			if dist<r.gap:
				r.gap=dist
				r.point=p
				r.board=b
				r.sample=k+10000
		for k in trim.size():
			var t=trim[k]
			var p=(skin.matrices[t[1]]*t[0])*t[2]
			if t[4]>0.:p+=(skin.matrices[t[3]]*t[0])*t[4]
			if p.z>r.gap+7.796:continue
			var b=r.panel.board_at(p.y,r.hp)
			var dist=p.z-r.panel.face(p.x,p.y,b)
			if dist<r.gap:
				r.gap=dist
				r.point=p
				r.board=b
				r.sample=k+30000
		if i==4 or absf(r.gap-wanted)<.000025:break
		aim.z+=wanted-r.gap
		a._aim_arm(side,aim,pole)
		a._set_global_bone_rotation(hand,face)

func solve(a,r,again=false):
	r.attached=true
	if r.weight<=0.:return
	configure(a,r.side)
	pressure=smoothstep(-1.,3.,r.age)*(1.-smoothstep(4.,10.,r.age)) if r.spent or again else 0.
	if not again:set_arm(a,r,int(r.side=="L"),false)
	set_arm(a,r,int(r.side=="R"),true)
	r.loaded=a.motion==null or a.motion.loaded.has(true)
	if r.gap>.002 or not r.loaded:pressure=0.
	a.enemy_face.tailor.hand_load(r.side,pressure)
