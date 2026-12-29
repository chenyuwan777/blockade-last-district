extends RefCounted
## Group adjacent vertices by identical skin weights, never by bind position.
## Faces crossing groups retain the union of all three posed bounds.
const CENTER=Vector3(-.385,-.018,0)
const HALF=Vector3(.011,.0625,.024)
const BOX=AABB(-HALF,2.*HALF)
var rings=[]
var batches=[]
var vertex_group=PackedInt32Array()
var points=PackedVector3Array()
var normals=PackedVector3Array()
var wrinkles=PackedFloat32Array()
var faces=PackedInt32Array()
var skin
var checked=0

class Band:
	var rest:AABB
	var ids=PackedInt32Array()
	var weights=PackedFloat32Array()
	var pose:Transform3D
	var bounds:AABB
	func deform(bones:Array[Transform3D],local:Transform3D):
		var x=Vector3.ZERO
		var y=Vector3.ZERO
		var z=Vector3.ZERO
		var origin=Vector3.ZERO
		for k in ids.size():
			var m=bones[ids[k]]
			x+=m.basis.x*weights[k]
			y+=m.basis.y*weights[k]
			z+=m.basis.z*weights[k]
			origin+=m.origin*weights[k]
		pose=local*Transform3D(Basis(x,y,z),origin)
		bounds=(pose*rest).grow(.005)

func _init(uniform):
	skin=uniform.skin
	var a=uniform.mesh.surface_get_arrays(0)
	points=a[Mesh.ARRAY_VERTEX]
	normals=a[Mesh.ARRAY_NORMAL]
	faces=a[Mesh.ARRAY_INDEX]
	var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var entry:Band
	for j in points.size():
		var changed=j==0
		for k in 4:
			var n=j*4+k
			if j>0 and (bones[n-4]!=bones[n] or weights[n-4]!=weights[n]):changed=true
		if changed:
			entry=Band.new()
			entry.rest=AABB(points[j],Vector3.ZERO)
			for k in 4:
				var n=j*4+k
				if weights[n]>0.:
					entry.ids.append(bones[n])
					entry.weights.append(weights[n])
			rings.append(entry)
		entry.rest=entry.rest.expand(points[j])
		vertex_group.append(rings.size()-1)
		var p=points[j]
		var q=(p-Vector3(-.124,1.46,.09))/Vector3(.128,.094,.104)
		wrinkles.append((1.-smoothstep(.19,1.,q.length()))*(.00145*sin(195.*p.y+34.*p.x)-.0024))
	var groups={}
	for j in range(0,faces.size(),3):
		var key=Vector3i(vertex_group[faces[j]],vertex_group[faces[j+1]],vertex_group[faces[j+2]])
		if not groups.has(key):groups[key]=[]
		groups[key].append(j)
	for k in groups:batches.append([k,PackedInt32Array(groups[k])])

static func separated(axis:Vector3,a:Vector3,b:Vector3,c:Vector3):
	var r=HALF.dot(axis.abs())
	var x=a.dot(axis)
	var y=b.dot(axis)
	var z=c.dot(axis)
	return minf(minf(x,y),z)>r or maxf(maxf(x,y),z)<-r

static func intersects(a:Vector3,b:Vector3,c:Vector3):
	if not BOX.intersects(AABB(a,Vector3.ZERO).expand(b).expand(c)):return false
	if separated((b-a).cross(c-a),a,b,c):return false
	for e in [b-a,c-b,a-c]:
		for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
			if separated(e.cross(axis),a,b,c):return false
	return true

func displaced(v:Vector3,i:int,load_amount:float):
	var frame:Transform3D=rings[vertex_group[i]].pose
	return v+(frame.basis*normals[i]).normalized()*(wrinkles[i]*load_amount*frame.basis.x.length())

func counts(actor,load_amount:float):
	var transforms:Array[Transform3D]=[]
	var sk=actor.skeleton
	for i in skin.get_bind_count():
		transforms.append(sk.global_transform*sk.get_bone_global_pose(skin.get_bind_bone(i))*skin.get_bind_pose(i))
	var local=actor.weapon.global_transform.affine_inverse()
	local.origin-=CENTER
	for band in rings:band.deform(transforms,local)
	var result=Vector2i.ZERO
	checked=0
	for batch in batches:
		var k:Vector3i=batch[0]
		var ids:PackedInt32Array=batch[1]
		checked+=ids.size()
		var envelope:AABB=rings[k.x].bounds
		if k.x!=k.y:envelope=envelope.merge(rings[k.y].bounds)
		if k.x!=k.z:envelope=envelope.merge(rings[k.z].bounds)
		if not envelope.intersects(BOX):continue
		for i in ids:
			var l=faces[i]
			var m=faces[i+1]
			var n=faces[i+2]
			var a:Vector3=rings[k.x].pose*points[l]
			var b:Vector3=rings[k.y].pose*points[m]
			var c:Vector3=rings[k.z].pose*points[n]
			var hit=intersects(a,b,c)
			if hit:result.x+=1
			if load_amount>0. and (wrinkles[l]!=0. or wrinkles[m]!=0. or wrinkles[n]!=0.):
				hit=intersects(displaced(a,l,load_amount),displaced(b,m,load_amount),displaced(c,n,load_amount))
			if hit:result.y+=1
	return result
