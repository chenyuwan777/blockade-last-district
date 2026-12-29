extends RefCounted
## Flat rest-space transforms are already retargeted. No additional animation
## player, root motion, or rest-pose transform can be applied a second time.
var rig=Skeleton3D.new()
var skin=Skin.new()
var rest:PackedVector3Array
var pose:Array[Transform3D]=[]
var takes=[]
var lengths=[]
var clip=0
var time=0.
var sockets={}
var prior=[]
var fade=0.

func build(actor:Node3D):
	actor.add_child(rig)
	rig.name="Performance"
	var f=FileAccess.open("res://sentinel/capture.bin",FileAccess.READ)
	var n=f.get_32()
	var tracks=f.get_32()
	for k in tracks:lengths.append(f.get_32())
	rest=f.get_buffer(n*12).to_vector3_array()
	for i in n:
		rig.add_bone("capture_%02d"%i)
		var basis_pose=Transform3D(Basis.IDENTITY,rest[i])
		rig.set_bone_rest(i,basis_pose)
		skin.add_bind(i,basis_pose.inverse())
		pose.append(Transform3D.IDENTITY)
	for size in lengths:takes.append(f.get_buffer(size*n*28).to_float32_array())
	assert(f.get_position()==f.get_length())

func socket(actor:Node3D,id:int,label:String):
	if sockets.has(id):return sockets[id]
	var node=Node3D.new()
	node.name=label
	actor.add_child(node)
	sockets[id]=node
	return node

func bind(part:MeshInstance3D):
	part.skin=skin
	part.skeleton=part.get_path_to(rig)
	part.custom_aabb=AABB(Vector3(-1.13,-.28,-1.14),Vector3(2.26,2.51,2.28))

func play(index:int):
	prior=pose.duplicate()
	fade=.235
	clip=index
	time=0.

func sample(dt:float):
	fade=maxf(fade-dt,0.)
	time=fposmod(time+dt,lengths[clip]/60.)
	var frame=int(time*60.)
	var alpha=time*60.-frame
	var data:PackedFloat32Array=takes[clip]
	var a=frame*rest.size()*7
	var b=((frame+1)%lengths[clip])*rest.size()*7
	for i in rest.size():
		var v=Vector3(data[a],data[a+1],data[a+2]).lerp(Vector3(data[b],data[b+1],data[b+2]),alpha)
		var q1=Quaternion(data[a+3],data[a+4],data[a+5],data[a+6]).normalized()
		var q2=Quaternion(data[b+3],data[b+4],data[b+5],data[b+6]).normalized()
		var rot=Basis(q1.slerp(q2,alpha))
		var t=Transform3D(rot,v-rot*rest[i])
		if fade>0.:
			var old=prior[i]
			var frac=smoothstep(0.,.235,fade)
			v=v.lerp(old*rest[i],frac)
			rot=rot.slerp(old.basis,frac)
			t=Transform3D(rot,v-rot*rest[i])
		pose[i]=t
		rig.set_bone_pose_position(i,v)
		rig.set_bone_pose_rotation(i,rot.get_rotation_quaternion())
		a+=7
		b+=7
	for id in sockets:sockets[id].transform=pose[id]
