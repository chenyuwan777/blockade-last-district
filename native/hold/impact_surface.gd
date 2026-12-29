extends RefCounted
## Point samples on the tailored body, with the same four bone weights as the
## visible mesh. Share only immutable source buffers between matching bodies.
static var sources={}
var rest:PackedVector3Array
var normals:PackedVector3Array
var bones:PackedInt32Array
var weights:PackedFloat32Array
var samples:PackedInt32Array
var ids=PackedInt32Array()
var labels=[]
var skin:Skin
var rig:Skeleton3D
var matrices=[]

func _init(actor):
	rig=actor.skeleton
	var body=actor.model.find_child("geometry_0",true,false)
	skin=body.skin
	if not sources.has(body.mesh):
		var a=body.mesh.surface_get_arrays(0)
		var used=PackedByteArray()
		used.resize(a[Mesh.ARRAY_VERTEX].size())
		for index in a[Mesh.ARRAY_INDEX]:used[index]=1
		var subset=PackedInt32Array()
		for k in range(0,used.size(),5):
			if used[k]:subset.append(k)
		sources[body.mesh]=[a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_NORMAL],a[Mesh.ARRAY_BONES],a[Mesh.ARRAY_WEIGHTS],subset]
	var buffers=sources[body.mesh]
	rest=buffers[0]
	normals=buffers[1]
	bones=buffers[2]
	weights=buffers[3]
	samples=buffers[4]
	matrices.resize(skin.get_bind_count())
	for j in matrices.size():
		var name=str(skin.get_bind_name(j))
		ids.append(rig.find_bone(name))
		var arm="Arm" in name or "Shoulder" in name or "Hand" in name or "Index1" in name
		var leg="Leg" in name or "Foot" in name or "Toe" in name
		var side="L" if "Left" in name or name.ends_with(".L") else "R"
		labels.append([name,"arm" if arm else "leg" if leg else "torso",side])

func pose(marks=null):
	var world=rig.global_transform
	if marks==null:
		for j in ids.size():matrices[j]=world*rig.get_bone_global_pose(ids[j])*skin.get_bind_pose(j)
	else:
		# Between shots, only refresh the influences used by live marks.
		for mark in marks:
			for k in range(mark.index*4,mark.index*4+4):
				if weights[k]<=0.:continue
				var j=bones[k]
				matrices[j]=world*rig.get_bone_global_pose(ids[j])*skin.get_bind_pose(j)

func vertex(index:int)->Vector3:
	var point=Vector3.ZERO
	for k in range(index*4,index*4+4):
		if weights[k]>0.:point+=matrices[bones[k]]*rest[index]*weights[k]
	return point

func normal(index:int)->Vector3:
	var n=Vector3.ZERO
	for k in range(index*4,index*4+4):
		if weights[k]>0.:n+=matrices[bones[k]].basis*normals[index]*weights[k]
	return n.normalized()

func label(index:int):
	var top=4*index
	for k in range(top+1,top+4):
		if weights[k]>weights[top]:top=k
	return labels[bones[top]]

func joint(name):
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone(name)).origin

func sight_point(part,hand):
	if part=="arm":return joint("UpperArm."+hand).lerp(joint("LowerArm."+hand),.31)
	if part=="leg":
		var side="Left" if hand=="L" else "Right"
		return joint("mixamorig_"+side+"UpLeg").lerp(joint("mixamorig_"+side+"Leg"),.69)
	return joint("mixamorig_Spine1").lerp(joint("Torso"),.46)

func resolve(shot,sim,man,victim):
	pose()
	var aim=sight_point(shot.part,shot.side)
	if not sim.can_hit(man,victim,aim):aim=shot.to
	var ray=shot.origin.direction_to(aim)
	var best=INF
	var pick=-1
	# Prefer the near side of a limb, including a forearm crossing the chest.
	# Recheck the aperture at the actual vertex, not just at the joint.
	for k in samples:
		var p=vertex(k)
		var d=p-aim
		var z=d.dot(ray)
		var radius2=maxf(0.,d.length_squared()-z*z)
		var score=radius2+.0035*z
		if score>=best or not sim.can_hit(man,victim,p):continue
		if normal(k).dot(ray)>.02:continue
		best=score
		pick=k
		shot.to=p
	if pick>=0:
		var region=label(pick)
		shot.vertex=pick
		shot.bone=region[0]
		shot.part=region[1]
		shot.side=region[2] if region[1]!="torso" else ("L" if rest[pick].x>=0. else "R")
		shot.normal=normal(pick)
	else:
		# A slit narrower than the sample spacing keeps the legal combat ray.
		shot.bone="Torso"
		shot.part="torso"
		shot.normal=-shot.direction
	shot.direction=shot.origin.direction_to(shot.to)
