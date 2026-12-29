extends Node3D
## All scenery is built from solids in metres. Instance batches are separated
## by room so the ground floor, upper floor and cutaway can change independently.
const FINISH=preload("res://hold/finish.gdshader")
const Forms=preload("res://hold/furniture_mesh.gd")
const ENAMEL=8
const BROCADE=9
const CHECK=10
const RUG=11
const PAVER=12
const FACADE=13
const PAINT=14
const WOOD=1
const TILE=2
const METAL=3
const ROAD=4
const GLOW=5
const CLOTH=6
const PLASTER=7
const IRON="384344"
const BRASS="be9760"
const OAK="906549"
const DARK="614332"
const WHITE="e3dcc8"
const GREEN="647e70"
const SAGE="849886"
const GOLD="f6c27a"
static var shapes={}
static var surfaces={}
var parts={}
var pieces=0
var moving_finishes={}

func group(title:String,p=Vector3.ZERO,angle=0.0):
	var layer=get_script().new()
	layer.name=title
	layer.position=p
	layer.rotation.y=angle
	add_child(layer)
	return layer

static func _cushion(radius=.12):
	var result=SurfaceTool.new()
	result.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge=.5-radius
	var samples=[-.5,-.5+radius*.39,-edge,edge,.5-radius*.39,.5]
	for n in [Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
		var u=Vector3.UP if absf(n.y)<.5 else Vector3.RIGHT
		var v=n.cross(u)
		for i in 5:
			for j in 5:
				for ij in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,0)]:
					var p=n*.5+u*samples[i+ij.x]+v*samples[j+ij.y]
					var inner=p.clamp(Vector3.ONE*-edge,Vector3.ONE*edge)
					var normal=(p-inner).normalized()
					result.set_normal(normal)
					result.add_vertex(inner+normal*radius)
	result.index()
	return result.commit()

static func shape(key:String):
	if shapes.has(key):return shapes[key]
	var m
	match key:
		"round":m=_cushion()
		"bevel":m=_cushion(.034)
		"orb":
			m=SphereMesh.new()
			m.radial_segments=24
			m.rings=10
		"pole","cone":
			m=CylinderMesh.new()
			m.height=1.
			m.radial_segments=16
			m.rings=1
			if key=="cone":m.top_radius=.31
		"ring":
			m=TorusMesh.new()
			m.inner_radius=.42
			m.outer_radius=.5
			m.rings=24
			m.ring_segments=8
		"box":m=BoxMesh.new()
		_:m=Forms.build(key)
	shapes[key]=m
	return m

func add_piece(key:String,p:Vector3,sz:Vector3,hex:String,finish:int,basis:Basis):
	var id=key+str(finish)
	if not parts.has(id):parts[id]={"shape":key,"finish":finish,"instances":[]}
	parts[id].instances.append([Transform3D(basis*Basis.from_scale(sz),p),Color(hex).srgb_to_linear()])
	pieces+=1

func box(x,y,z,w,h,d,c,f=0,r=0.0):
	add_piece("box",Vector3(x,y,z),Vector3(w,h,d),c,f,Basis(Vector3.UP,r))
func trim(x,y,z,w,h,d,c,f=WOOD,r=0.0):
	add_piece("bevel",Vector3(x,y,z),Vector3(w,h,d),c,f,Basis(Vector3.UP,r))
func form(key,x,y,z,w,h,d,c,f=ENAMEL,r=0.0):
	add_piece(key,Vector3(x,y,z),Vector3(w,h,d),c,f,Basis(Vector3.UP,r))
func cable(a:Vector3,b:Vector3,sag:float,width:float,c:String):
	var p=a
	for j in range(1,13):
		var t=j/12.
		var q=a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t))
		rod(p,q,width,c)
		p=q
func soft(x,y,z,w,h,d,c,r=0.0):
	add_piece("round",Vector3(x,y,z),Vector3(w,h,d),c,CLOTH,Basis(Vector3.UP,r))
func ball(x,y,z,w,h,d,c,f=0):
	add_piece("orb",Vector3(x,y,z),Vector3(w,h,d),c,f,Basis.IDENTITY)
func cyl(x,y,z,w,h,c,f=0,taper=false):
	add_piece("cone" if taper else "pole",Vector3(x,y,z),Vector3(w,h,w),c,f,Basis.IDENTITY)
func rod(a:Vector3,b:Vector3,width,c,f=METAL):
	add_piece("pole",(a+b)*.5,Vector3(width,a.distance_to(b),width),c,f,Basis(Quaternion(Vector3.UP,a.direction_to(b))))
func hoop(x,y,z,diameter,c,rotation=Vector3.ZERO):
	add_piece("ring",Vector3(x,y,z),Vector3.ONE*diameter,c,METAL,Basis.from_euler(rotation))

func light(p:Vector3,hex:String,power:float,radius:float,shadows=false):
	var lamp=OmniLight3D.new()
	lamp.position=p
	lamp.light_color=Color(hex)
	lamp.light_energy=power
	lamp.omni_range=radius
	lamp.omni_attenuation=1.44
	lamp.shadow_enabled=shadows
	lamp.shadow_bias=.065
	lamp.shadow_normal_bias=.46
	lamp.light_size=.092 if shadows else .0
	add_child(lamp)
	return lamp

# The cache is shared by static scenery. Only moving assemblies need their
# own uniforms. Reuse one copy per finish across all the instance batches.
func move_assembly(frame:Transform3D):
	if moving_finishes.is_empty():
		for node in get_children():
			if not node is MultiMeshInstance3D:continue
			var base=node.material_override
			if not moving_finishes.has(base):
				var surface=base.duplicate()
				surface.set_shader_parameter("moving_part",true)
				moving_finishes[base]=surface
			node.material_override=moving_finishes[base]
	elif transform==frame:return
	transform=frame
	var inverse=global_transform.affine_inverse()
	for surface in moving_finishes.values():
		surface.set_shader_parameter("world_to_part",inverse)

func finish():
	for id in parts:
		var data=parts[id]
		var mat_key=data.finish
		if not surfaces.has(mat_key):
			var surface=ShaderMaterial.new()
			surface.shader=FINISH
			surface.set_shader_parameter("finish",mat_key)
			surfaces[mat_key]=surface
		var multi=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.use_colors=true
		multi.mesh=shape(data.shape)
		multi.instance_count=data.instances.size()
		var bounds:AABB
		var audit_bounds=[]
		var audit=DisplayServer.get_name()=="headless"
		for i in multi.instance_count:
			var entry=data.instances[i]
			multi.set_instance_transform(i,entry[0])
			multi.set_instance_color(i,entry[1])
			var volume:AABB=entry[0]*multi.mesh.get_aabb()
			if audit:audit_bounds.append(volume)
			bounds=volume if i==0 else bounds.merge(volume)
		multi.custom_aabb=bounds
		var node=MultiMeshInstance3D.new()
		if audit:node.set_meta("audit_bounds",audit_bounds)
		node.name=id
		node.multimesh=multi
		node.material_override=surfaces[mat_key]
		if mat_key==GLOW or mat_key==PAINT:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	parts.clear()
	for child in get_children():
		if child.has_method("finish"):
			child.finish()
			pieces+=child.pieces
