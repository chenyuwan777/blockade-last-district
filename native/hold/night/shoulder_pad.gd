extends RefCounted
## A stitched foam insert in torso bind space. Both the support samples
## and the uploaded mesh use the same deformed vertices, in metres.
const COLS=23
const ROWS=23
const FACE=-.396
const STANDOFF=.0011
var node=MeshInstance3D.new()
var rest=PackedVector3Array()
var surface=PackedVector3Array()
var triangles=PackedInt32Array()
var pressure=0.
var depth=0.
var compression=0.
var gap=INF
var count=0
var active=false
var fabric
var web

func fit(actor):
	node.name="QuiltedButtRest"
	actor.add_child(node)
	web=actor.strap
	fabric=actor.outfit.get_node("Uniform").material_override
	var normals=PackedVector3Array()
	var uv=PackedVector2Array()
	var colors=PackedColorArray()
	for row in ROWS:
		var v=float(row)/(ROWS-1)
		for col in COLS:
			var u=float(col)/(COLS-1)
			var border=minf(minf(u,1.-u),minf(v,1.-v))
			var rim=smoothstep(0.,.1,border)
			var x=lerpf(-.131,-.035,u)+.006*v
			var y=lerpf(1.447,1.534,v)
			var hem=exp(-pow((border-.065)*39.,2.))
			var seam=cos(v*PI*10.)
			var z=.141-.51*(x+.08)+.083*(y-1.50)-.013*(1.-rim)-.023*(1.-smoothstep(.0,.09,border))
			z+=rim*(.00068*seam-.00082*hem)
			rest.append(Vector3(x,y,z))
			normals.append(Vector3(.51,.21*sin(v*PI*10.)-.083,1.).normalized())
			uv.append(Vector2(u,v))
			var thread=hem*maxf(0.,sin(PI*11.*(u+v)))
			colors.append(Color("514d3c").srgb_to_linear().lerp(Color("a39770").srgb_to_linear(),thread*.87))
			var i=rest.size()-1
			if row>0 and col>0:
				for k in [i-COLS-1,i-1,i,i-COLS-1,i,i-COLS]:triangles.append(k)
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=rest
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_INDEX]=triangles
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	node.mesh=mesh
	node.custom_aabb=mesh.get_aabb().grow(.04)
	surface=rest.duplicate()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://hold/night/shoulder_pad.gdshader")
	node.material_override=mat

func sync(actor,mount):
	var sk=actor.skeleton
	node.transform=actor.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(4)*web.carrier_rest
	var engaged=mount>.3 and actor.weapon.visible and not actor._dying
	if not engaged and not active:return
	active=engaged
	gap=INF
	count=0
	depth=0.
	var to_stock=actor.weapon.transform.affine_inverse()*node.transform
	var push=to_stock.basis.inverse().x
	for j in rest.size():
		var q=to_stock*rest[j]
		var edge=maxf(absf(q.y+.018)-.0625,absf(q.z)-.024)
		var inset=clampf(q.x-FACE+STANDOFF,0.,.032)*(1.-smoothstep(.007,.021,edge)) if active else 0.
		surface[j]=rest[j]-push*inset
		if not active or edge>0.:continue
		var clearance=FACE-q.x+inset
		gap=minf(gap,clearance)
		if inset>.0001:count+=1
		depth=maxf(depth,inset)
	pressure=smoothstep(.0,.016,depth)
	compression=clampf(depth/.017,0.,1.)
	node.mesh.surface_update_vertex_region(0,0,surface.to_byte_array())
	node.material_override.set_shader_parameter("load_amount",compression)
	fabric.set_shader_parameter("shoulder_load",compression)
