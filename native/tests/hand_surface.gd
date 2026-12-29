extends RefCounted
## CPU audit of the rendered hand and the actual magazine instances. All
## calculations below are in millimetres in a rigid magazine-local frame.
const DIGITS=["index","middle","ring","pinky","thumb"]
var hand:MeshInstance3D
var rig:Skeleton3D
var magazine:Node3D
var vertices:PackedVector3Array
var indices:PackedInt32Array
var bones:PackedInt32Array
var weights:PackedFloat32Array
var pads=[]
var pieces=[]
var bounds:AABB
var positions=PackedVector3Array()
var nearest=PackedVector3Array()

class Piece:
	var center:Vector3
	var axes:Basis
	var half:Vector3
	var volume:AABB
	var faces:PackedVector3Array

	func _init(mesh:Mesh,instance:Transform3D,mm:float):
		center=instance.origin*mm
		axes=instance.basis.orthonormalized().transposed()
		var size=instance.basis.get_scale()*mm
		half=mesh.get_aabb().size*size*.5
		faces=Transform3D(Basis.from_scale(size),Vector3.ZERO)*mesh.get_faces()
		volume=Transform3D(axes.transposed(),center)*AABB(-half,2.*half)

	# Conservative intersection test. Even the uncut box around each
	# individual bevel must be clear of the entire skinned triangle.
	func separated(axis:Vector3,a:Vector3,b:Vector3,c:Vector3)->bool:
		var r=half.dot(axis.abs())
		var u=axis.dot(a)
		var v=axis.dot(b)
		var w=axis.dot(c)
		return minf(u,minf(v,w))>r or maxf(u,maxf(v,w))< -r

	func overlaps(a:Vector3,b:Vector3,c:Vector3)->bool:
		a=axes*(a-center)
		b=axes*(b-center)
		c=axes*(c-center)
		var low=a.min(b).min(c)
		var high=a.max(b).max(c)
		if low.x>half.x or low.y>half.y or low.z>half.z or high.x< -half.x or high.y< -half.y or high.z< -half.z:return false
		if separated((b-a).cross(c-a),a,b,c):return false
		for edge in [b-a,c-b,a-c]:
			for unit in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
				if separated(edge.cross(unit),a,b,c):return false
		return true

	# Project onto the triangle plane or the nearest edge outside the face.
	func distance_squared(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->float:
		var normal=(b-a).cross(c-a).normalized()
		if normal.is_zero_approx():return INF
		if normal.dot((b-a).cross(p-a))>=0. and normal.dot((c-b).cross(p-b))>=0. and normal.dot((a-c).cross(p-c))>=0.:
			var h=normal.dot(p-a)
			return h*h
		var ab=Geometry3D.get_closest_point_to_segment(p,a,b)
		var bc=Geometry3D.get_closest_point_to_segment(p,b,c)
		var ca=Geometry3D.get_closest_point_to_segment(p,c,a)
		return minf(p.distance_squared_to(ab),minf(p.distance_squared_to(bc),p.distance_squared_to(ca)))

	func nearest_squared(point:Vector3,best:float)->float:
		var p=axes*(point-center)
		var lower=(p.abs()-half).max(Vector3.ZERO).length_squared()
		if lower>=best:return best
		for j in range(0,faces.size(),3):
			best=minf(best,distance_squared(p,faces[j],faces[j+1],faces[j+2]))
		return best

func setup(hero):
	hand=hero.outfit.get_node("LeftHand")
	rig=hero.skeleton
	magazine=hero.magazine
	var a=hand.mesh.surface_get_arrays(0)
	vertices=a[Mesh.ARRAY_VERTEX]
	indices=a[Mesh.ARRAY_INDEX]
	bones=a[Mesh.ARRAY_BONES]
	weights=a[Mesh.ARRAY_WEIGHTS]
	positions.resize(vertices.size())
	nearest.resize(5)
	var tips=[]
	for digit in DIGITS:
		tips.append(rig.find_bone(digit+"_03_l"))
		pads.append(PackedInt32Array())
	# Select the distal fleshy surface once in the bind pose. The thumb
	# pad has a different normal from the other four. Exclude nail backs.
	for i in vertices.size():
		var best=4*i
		for j in range(best+1,best+4):
			if weights[j]>weights[best]:best=j
		var digit=tips.find(bones[best])
		if digit<0:continue
		var pad_normal=Vector3(.75,-.24,-.62) if digit==4 else Vector3.DOWN
		if vertices[i].x>rig.get_bone_global_rest(tips[digit]).origin.x+.003 and a[Mesh.ARRAY_NORMAL][i].dot(pad_normal)>.4:
			pads[digit].append(i)
	var parts=magazine.get_meta("audit_parts")
	var mm=magazine.global_basis.get_scale().x*1000.
	for key in parts:
		var batch=magazine.get_node(key).multimesh
		assert(batch.instance_count==parts[key].instances.size())
		for item in parts[key].instances:
			var piece=Piece.new(batch.mesh,item[0],mm)
			bounds=piece.volume if pieces.is_empty() else bounds.merge(piece.volume)
			pieces.append(piece)

func skin():
	var to_mag=magazine.global_transform.orthonormalized().affine_inverse()*rig.global_transform
	var transforms:Array[Transform3D]=[]
	for i in hand.skin.get_bind_count():
		transforms.append(rig.get_bone_global_pose(hand.skin.get_bind_bone(i))*hand.skin.get_bind_pose(i))
	for i in vertices.size():
		var p=Vector3.ZERO
		for k in range(4*i,4*i+4):
			if weights[k]>0.:p+=weights[k]*(transforms[bones[k]]*vertices[i])
		positions[i]=(to_mag*p)*1000.

func intersections(offset=Vector3.ZERO)->int:
	var count=0
	for j in range(0,indices.size(),3):
		var a=positions[indices[j]]+offset
		var b=positions[indices[j+1]]+offset
		var c=positions[indices[j+2]]+offset
		var low=a.min(b).min(c)
		var box=AABB(low,a.max(b).max(c)-low)
		if not bounds.intersects(box):continue
		for part in pieces:
			if part.volume.intersects(box) and part.overlaps(a,b,c):
				count+=1
				break
	return count

func distances(offset=Vector3.ZERO)->Array[float]:
	var result:Array[float]=[]
	for i in pads.size():
		var best=INF
		for id in pads[i]:
			var p=positions[id]+offset
			for part in pieces:
				var d=part.nearest_squared(p,best)
				if d<best:
					nearest[i]=p
					best=d
		result.append(sqrt(best))
	return result
