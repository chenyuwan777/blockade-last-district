extends SceneTree
## Offline only. Preserve each authored resident likeness, expression names
## and UV islands. Fit all targets and strand roots in the same helmet space.
const OFFSET=Vector3(0.,-.006,-.018)
var character="chen"
var edges:Array[Vector2i]=[]
var boundary={}
var lookup={}
var offset:int

func split(i,j):
	var pair=Vector2i(mini(i,j),maxi(i,j))
	if not lookup.has(pair):
		lookup[pair]=offset+edges.size()
		edges.append(pair)
		boundary[pair]=true
	else:boundary.erase(pair)
	return lookup[pair]

func refine(a,blends):
	var indices=a[Mesh.ARRAY_INDEX]
	var result=PackedInt32Array()
	offset=a[0].size()
	for k in range(0,indices.size(),3):
		var i=indices[k]
		var j=indices[k+1]
		var l=indices[k+2]
		var x=split(i,j)
		var y=split(j,l)
		var z=split(l,i)
		result.append_array(PackedInt32Array([i,x,z,x,j,y,z,y,l,x,y,z]))
	a[Mesh.ARRAY_INDEX]=result
	for attr in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		var data=a[attr]
		for pair in edges:data.append(data[int(pair.x)].lerp(data[int(pair.y)],.5))
		a[attr]=data
	for pose in [a]+blends:
		var v=pose[0]
		var n=pose[1]
		var t=pose[2]
		for pair in edges:
			var i=int(pair.x)
			var j=int(pair.y)
			var mid=v[i].lerp(v[j],.5)
			# Project the midpoint toward the two tangent planes. Pin UV
			# boundaries so adjacent UV islands cannot open cracks.
			var d=v[j]-v[i]
			var curvature=(n[j]*n[j].dot(d)-n[i]*n[i].dot(d))*.125
			v.append(mid if boundary.has(pair) else mid+curvature.limit_length(.00026))
			var normal=n[i].lerp(n[j],.5).normalized()
			n.append(normal)
			var ti=Vector3(t[4*i],t[4*i+1],t[4*i+2])
			var tj=Vector3(t[4*j],t[4*j+1],t[4*j+2])
			var tangent=(ti+tj).slide(normal).normalized()
			if tangent.length_squared()<.9:tangent=ti
			t.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,t[4*i+3]]))
		pose[0]=v
		pose[1]=n
		pose[2]=t

func lashes(poses,skin,colors):
	# Follow the narrow band of upper lid vertices with the largest closing
	# displacement. Each translucent-looking tip is a tapered 3D triangle.
	var rng=RandomNumberGenerator.new()
	rng.seed=9211
	var bands={}
	var vertices=skin[0][0]
	var left=skin[1][0]
	var right=skin[2][0]
	for i in vertices.size():
		var p=vertices[i]
		var drop=2.*p.y-left[i].y-right[i].y
		if drop<.0035 or p.z<.078:continue
		var group=roundi(p.x/.00048)
		if not bands.has(group) or bands[group].y<drop:bands[group]=Vector2(i,drop)
	var positions=[]
	var normals=[]
	for pose in poses:
		positions.append(pose[0].duplicate())
		normals.append(pose[1].duplicate())
		pose[2]=null
	for band in bands.values():
		var i=int(band.x)
		var x=skin[0][0][i].x
		for j in 2:
			var shift=Vector3(j*.00021,0.,.00009)
			var fan=signf(x)*(.18+smoothstep(.025,.044,absf(x))*.42)+rng.randf_range(-.11,.11)
			var length=rng.randf_range(.003,.0055)*smoothstep(.013,.026,absf(x))
			var edge=Vector3.RIGHT*rng.randf_range(.000042,.000071)
			var tip=Vector3(fan,rng.randf_range(.05,.26),1.).normalized()*length
			for k in poses.size():
				var root=skin[k][0][i]+shift
				var angle=clampf((skin[0][0][i].y-skin[k][0][i].y)*76.,0.,.76)
				for d in [edge,-edge,tip.rotated(Vector3.RIGHT,angle)]:
					positions[k].append(root+d)
					normals[k].append(Vector3(0,.85,.527).normalized())
					if k==0:colors.append(Color(.025,.014,.009))
	for k in poses.size():
		poses[k][0]=positions[k]
		poses[k][1]=normals[k]
	return colors

func save(label,a,blends,source):
	var mesh=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for j in blends.size():mesh.add_blend_shape(source.get_blend_shape_name(j))
	a[Mesh.ARRAY_BONES]=null
	a[Mesh.ARRAY_WEIGHTS]=null
	for pose in [a]+blends:
		var v=pose[0]
		for i in v.size():v[i]+=OFFSET
		pose[0]=v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,blends)
	print(label," vertices ",a[0].size()," triangles ",mesh.surface_get_array_index_len(0)/3 if a[Mesh.ARRAY_INDEX]!=null else a[0].size()/3)
	return ResourceSaver.save(mesh,"res://sentinel/"+character+"_"+label+".res",ResourceSaver.FLAG_COMPRESS)==OK

func _initialize():
	if "--lin" in OS.get_cmdline_user_args():character="lin"
	if "--zhou" in OS.get_cmdline_user_args():character="zhou"
	var id={"chen":1,"lin":2,"zhou":3}[character]
	var source=load("res://assets/characters/realistic/resident_%d.res"%id)
	var head=source.surface_get_arrays(0)
	var skin=source.surface_get_blend_shape_arrays(0)
	var hair=source.surface_get_arrays(1)
	var groom=source.surface_get_blend_shape_arrays(1)
	refine(head,skin)
	hair[Mesh.ARRAY_COLOR]=lashes([hair]+groom,[head]+skin,hair[Mesh.ARRAY_COLOR])
	var ok=save("face",head,skin,source) and save("whiskers",hair,groom,source)
	quit(0 if ok else 1)
