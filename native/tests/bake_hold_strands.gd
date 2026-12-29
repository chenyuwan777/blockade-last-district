extends RefCounted
## Sparse tapered hairs sampled on the actual brow, lip and chin triangles.
## Barycentric roots move with all eight expression shapes, including blinks.
static func build(mesh:ArrayMesh,a,blends,id):
	var rng=RandomNumberGenerator.new()
	rng.seed=4219+id*967
	var surface=[]
	surface.resize(Mesh.ARRAY_MAX)
	var indices=a[Mesh.ARRAY_INDEX]
	var p=a[Mesh.ARRAY_VERTEX]
	var ns=a[Mesh.ARRAY_NORMAL]
	var roots=PackedVector3Array()
	var hair_normal=PackedVector3Array()
	var pigment=PackedColorArray()
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	var poses:Array[Array]=[]
	var offsets=[]
	var amount=[.31,.63,.49,.06,.48,.53,.44,.19,.59,.04,.51,.08,.36,.81,.39,.57][id]
	var lengths=[.00115,.00286,.0018,.00063,.0019,.0031,.0028,.0013,.0049,.0007,.0036,.00082,.002,.0052,.0038,.0025][id]
	for j in blends.size():offsets.append(PackedVector3Array())
	for k in range(0,indices.size(),3):
		var i=indices[k]
		var j=indices[k+1]
		var l=indices[k+2]
		var mid=(p[i]+p[j]+p[l])/3.
		var brow=mid.y>1.712 and mid.y<1.74 and mid.z>.036
		var chin=mid.y>1.575 and mid.y<1.663 and mid.z>.016
		if not (brow or chin):continue
		var area=.5*(p[j]-p[i]).cross(p[l]-p[i]).length()*1.e6
		var density=1.21 if brow else amount*.69
		for trial in mini(134,int(area*density+rng.randf())):
			var u=rng.randf()
			var v=rng.randf()
			if u+v>1.:
				u=1.-u
				v=1.-v
			var w=1.-u-v
			var base=p[i]*w+p[j]*u+p[l]*v
			var x=absf(base.x)*1000.
			var y=(base.y-1.7)*1000.
			var sign_x=signf(base.x)
			var n=(ns[i]*w+ns[j]*u+ns[l]*v).normalized()
			var center=24.-.017*(x-29.)*(x-29.)-.095*(x-30.)+id%3*.38
			var width=3.27*smoothstep(9.,18.,x)*(1.-smoothstep(39.,53.,x))
			if brow:
				if absf(y-center)>width or width<.08:continue
			else:
				var moustache=absf(y+51.+.13*x)<2.33 and x<22. and x>2.
				var beard=y<minf(-44.,-77.+.52*x) and y> -112. and (x>28. or y< -78.)
				if id==8:beard=beard and x<18.+.28*(-y-76.)
				if id in [9,11,12]:moustache=false
				if id==10:beard=beard and x>34.
				if id==14:beard=false
				if id==13 and x<24. and x>1. and absf(y+52.+.14*x)<3.4:moustache=true
				if not beard and not moustache:continue
				if n.z<.16 and n.y>.0:continue
			var direction=Vector3(sign_x,-.03*(x-29.)+.32+rng.randf_range(-.32,.37),0.) if brow else Vector3(sign_x*.15+rng.randf_range(-.32,.32),-1.,0.)
			var side=direction.cross(n).normalized()
			if side.length_squared()<.95:continue
			var tangent=n.cross(side).normalized()
			var length=rng.randf_range(.68,1.28)*(.0047 if brow else lengths)
			var r=rng.randf_range(.000064,.000112)
			var tip=(tangent+(.27 if brow else .92)*n).normalized()*length
			var tint=Color("34241b").srgb_to_linear()*(rng.randf_range(.53,2.1))
			if rng.randf()<[.023,.067,.27,.002,.21,.14,.13,.04,.4,0.,.16,.006,.12,.56,.08,.32][id]:tint=Color("847a68").srgb_to_linear()
			var origin=base+n*.000085
			var near=i if w>u and w>v else j if u>v else l
			for d in [side*r,-side*r,tip]:
				roots.append(origin+d)
				hair_normal.append(n)
				pigment.append(Color(tint.r,tint.g,tint.b,1.))
				if id<4:
					for b in 4:
						bones.append(a[Mesh.ARRAY_BONES][near*4+b])
						weights.append(a[Mesh.ARRAY_WEIGHTS][near*4+b])
			for h in blends.size():
				var verts=blends[h][Mesh.ARRAY_VERTEX]
				var q=verts[i]*w+verts[j]*u+verts[l]*v+n*.000085
				offsets[h].append(q+side*r)
				offsets[h].append(q-side*r)
				offsets[h].append(q+tip)
	if roots.size()<90:return false
	surface[Mesh.ARRAY_VERTEX]=roots
	surface[Mesh.ARRAY_NORMAL]=hair_normal
	surface[Mesh.ARRAY_COLOR]=pigment
	if id<4:
		surface[Mesh.ARRAY_BONES]=bones
		surface[Mesh.ARRAY_WEIGHTS]=weights
	for h in blends.size():
		var pose=[]
		pose.resize(Mesh.ARRAY_MAX)
		pose[Mesh.ARRAY_VERTEX]=offsets[h]
		pose[Mesh.ARRAY_NORMAL]=hair_normal
		poses.append(pose)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface,poses)
	if mesh.get_surface_count()!=2:return false
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.81
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1,mat)
	print("strand count ",roots.size()/3)
	return true
