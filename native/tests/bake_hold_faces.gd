extends SceneTree
## Author guard and civilian identities on the fitted CC0 base, keeping its eyelids, UV seams,
## hand/neck rig and all skin weights. Bake both LODs with the same deformation.
var review_mode=true
const PATH="res://assets/characters/realistic/"
# Jaw, chin length, cheek width, nose bridge, nose width, brow projection, lips (mm).
const FITS=[
	[4.,2.5,1.25,2.5,-1.5,1.8,-.7],
	[8.,-2.,4.8,-1.7,2.2,2.8,1.],
	[-4.8,6.,-1.5,5.,-.8,3.,-1.6],
	[-2.6,-4.,3.,-2.1,1.4,-1.,2.5],
	[-5.6,3.,.5,3.,-.9,2.,-2.],
	[4.,4.,-3.,4.6,3.,2.2,1.3],
	[7.,-3.,5.,1.2,2.9,1.,2.1],
	[-3.,1.,-3.5,.7,1.,-1.,-.3],
	[1.,7.,-4.,5.5,-1.5,3.4,-1.8],
	[-7.,-4.,2.7,-2.4,.6,-2.,2.4],
	[8.,4.5,1.,-2.2,4.,2.5,-.5],
	[.5,-5.2,6.,-2.6,-1.8,-1.,2.],
	[-4.,6.2,3.7,1.8,-2.1,.1,-1.5],
	[6.4,6.1,-4.,5.,1.5,3.2,-2.4],
	[-7.8,-1.5,-4.,3.,.5,2.,.8],
	[3.,-6.,-1.8,-1.4,3.2,-2.1,1.1]]

func patch(p:Vector2,x,y,w,h):
	var delta=(p-Vector2(x,y))/Vector2(w,h)
	return exp(-delta.length_squared())

func fit(v:Vector3,a:Array):
	var p=Vector2(absf(v.x),v.y-1.70)*1000.
	var s=signf(v.x)
	var front=smoothstep(-.04,.058,v.z)
	var jaw=patch(p,51,-80,35,34)
	var chin=patch(p,0,-103,41,26)
	var cheek=patch(p,48,-33,23,20)
	var nose=patch(p,0,-25,12,26)
	var ala=patch(p,13,-39,11,10)
	var brow=patch(p,34,26,27,11)
	var lip=patch(p,0,-61,30,12)
	var eye=1.-patch(p,30,6,19,9)
	var offset=Vector3(s*(a[0]*jaw+a[2]*cheek+a[4]*ala),-a[1]*chin+.29*a[2]*cheek,a[3]*nose+a[5]*brow+a[6]*lip+.4*a[2]*cheek+.32*a[0]*chin)
	return v+.001*offset*front*eye

func recalc(vertices,indices,reference):
	var normals=PackedVector3Array()
	normals.resize(vertices.size())
	for j in range(0,indices.size(),3):
		var a=indices[j]
		var b=indices[j+1]
		var c=indices[j+2]
		var n=(vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
		if n.dot(reference[a])<0:n=-n
		normals[a]+=n
		normals[b]+=n
		normals[c]+=n
	for i in vertices.size():
		normals[i]=normals[i].normalized() if normals[i].length_squared()>1e-19 else reference[i]
	return normals

func bake(base:ArrayMesh,id:int,suffix:String):
	var a=base.surface_get_arrays(0)
	var source=a[Mesh.ARRAY_VERTEX]
	var indices=a[Mesh.ARRAY_INDEX]
	var points=source.duplicate()
	var uv=PackedVector2Array()
	var front=PackedColorArray()
	var offsets=[PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	for i in points.size():
		var v=source[i]
		points[i]=fit(v,FITS[id])
		var p=Vector2(v.x,v.y-1.70)
		uv.append(p)
		var f=smoothstep(.004,.075,v.z)
		front.append(Color(f,0,0,1))
		var w=Vector2(absf(p.x),p.y)*1000.
		var side=signf(p.x)
		var jaw=patch(w,0,-92,52,28)
		var corners=patch(w,22,-64,9,9)
		var brow=patch(w,29,26,27,11)
		var nose=patch(w,13,-39,8,6)
		offsets[0].append(points[i]+Vector3(.0007*side*jaw,-.005*jaw,-.0014*jaw)*f)
		offsets[1].append(points[i]+Vector3(0,.0034*brow*(1. if side>0 else .58),.0009*brow)*f)
		offsets[2].append(points[i]+Vector3(.0017*corners*side,-.0024*corners,.0007*corners)*f)
		offsets[3].append(points[i]+Vector3(.0016*side*nose,.0006*nose,.00052*nose)*f)
	var mesh=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var blends:Array[Array]=[]
	for morph in base.surface_get_blend_shape_arrays(0):
		mesh.add_blend_shape(base.get_blend_shape_name(blends.size()))
		var raw=morph[Mesh.ARRAY_VERTEX]
		for i in points.size():raw[i]=raw[i]-source[i]+points[i]
		morph[Mesh.ARRAY_VERTEX]=raw
		blends.append(morph)
	for j in offsets.size():
		mesh.add_blend_shape(["JawRelease","BrowLift","LipTension","NostrilFlare"][j])
		var shape=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=offsets[j]
		shape[Mesh.ARRAY_TANGENT]=a[Mesh.ARRAY_TANGENT]
		blends.append(shape)
	for morph in blends:
		morph[Mesh.ARRAY_NORMAL]=recalc(morph[Mesh.ARRAY_VERTEX],indices,a[Mesh.ARRAY_NORMAL])
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=recalc(points,indices,a[Mesh.ARRAY_NORMAL])
	a[Mesh.ARRAY_TEX_UV2]=uv
	a[Mesh.ARRAY_COLOR]=front
	if id>=4:
		# These heads are driven by rigid bone attachments on the four enemy rigs.
		a[Mesh.ARRAY_BONES]=null
		a[Mesh.ARRAY_WEIGHTS]=null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,blends)
	if suffix=="" and not preload("res://tests/bake_hold_strands.gd").build(mesh,a,blends,id):return false
	var filename=PATH+"resident_"+str(id)+suffix+".res"
	if mesh.get_blend_shape_count()!=8 or mesh.get_surface_count()<1: return false
	print(filename,"  ",points.size()," vertices  ",mesh.get_blend_shape_count()," expressions")
	return ResourceSaver.save(mesh,filename,ResourceSaver.FLAG_COMPRESS)==OK

func _initialize():
	if DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	AudioServer.set_bus_mute(0,true)
	for suffix in ["","_low"]:
		var base=load(PATH+"field_head"+suffix+".res")
		for id in FITS.size():
			if (id>=8)!=("--civilian-set" in OS.get_cmdline_user_args()):continue
			if "--only-enemies" in OS.get_cmdline_user_args() and id<4:continue
			if not bake(base,id,suffix):
				quit(1)
				return
	quit()
