extends RefCounted

# Attach rigid kit to the authored body rig. Merge its parts per bone/material:
# buckles and webbing do not each add a separate draw call to every soldier.
const GEAR=preload("res://assets/characters/adult/gear.gdshader")
var groups={}
var owner_actor
var fabric:Material
var webbing:Material
var rubber:Material
var metal:Material
var pale:Material

func material(color,rough=0.9,metallic=0.0,cloth=1.0):
	var m=ShaderMaterial.new();m.shader=GEAR
	m.set_shader_parameter("tint",color);m.set_shader_parameter("surface_roughness",rough)
	m.set_shader_parameter("metal",metallic);m.set_shader_parameter("fabric",cloth)
	return m

func build(actor,color):
	owner_actor=actor
	fabric=material(Color("77745b"))
	fabric.set_shader_parameter("camouflage",true)
	webbing=material(Color("414836"))
	rubber=material(Color("272c29"),0.78,0.0,0.0)
	metal=material(Color("62675f"),0.40,0.7,0.0)
	pale=material(Color("b3ae8d"))
	var chest=actor._anchor("Torso")
	# Shaped plate carrier, padded shoulder straps and front magazine pouches.
	soft_box(chest,Vector3(0,1.29,0.105),Vector3(0.33,0.32,0.085),fabric,0.035)
	soft_box(chest,Vector3(0,1.30,-0.145),Vector3(0.32,0.31,0.06),fabric,0.025)
	for side in [-1,1]:
		soft_box(chest,Vector3(side*0.137,1.455,0),Vector3(0.055,0.05,0.29),webbing,0.012)
		box(chest,Vector3(side*0.14,1.415,0.17),Vector3(0.047,0.06,0.014),rubber)
		box(chest,Vector3(side*0.14,1.416,0.18),Vector3(0.026,0.033,0.008),metal)
	for x in [-0.12,0.0,0.12]:
		pouch(chest,Vector3(x,1.20,0.22),Vector3(0.10,0.17,0.075),1)
		box(chest,Vector3(x,1.302,0.21),Vector3(0.065,0.035,0.036),rubber)
		box(chest,Vector3(x,1.335,0.205),Vector3(0.012,0.065,0.012),webbing)
	for row in range(3):
		box(chest,Vector3(0,1.335+row*0.032,0.176),Vector3(0.27,0.012,0.009),webbing)
		for x in [-0.09,0,0.09]:box(chest,Vector3(x,1.335+row*0.032,0.182),Vector3(0.009,0.014,0.006),pale)
	# Radio, antenna and shoulder microphone.
	soft_box(chest,Vector3(-0.22,1.28,0.035),Vector3(0.075,0.15,0.075),rubber,0.009)
	rod(chest,Vector3(-0.22,1.36,0.035),Vector3(-0.22,1.58,0.03),0.006,rubber)
	box(chest,Vector3(-0.22,1.30,0.076),Vector3(0.043,0.035,0.009),metal)
	soft_box(chest,Vector3(-0.13,1.43,0.15),Vector3(0.042,0.055,0.025),rubber,0.006)
	for i in range(6):
		rod(chest,Vector3(-0.18+0.012*sin(i),1.36+i*0.012,0.12),Vector3(-0.18+0.012*sin(i+1),1.372+i*0.012,0.12),0.004,rubber)
	# Backpack has a rounded lid, front pocket, compression straps and pull tabs.
	soft_box(chest,Vector3(0,1.29,-0.235),Vector3(0.29,0.35,0.145),fabric,0.045)
	soft_box(chest,Vector3(0,1.45,-0.235),Vector3(0.29,0.065,0.15),webbing,0.025)
	pouch(chest,Vector3(0,1.23,-0.322),Vector3(0.235,0.17,0.045),-1)
	for side in [-1,1]:
		box(chest,Vector3(side*0.098,1.30,-0.322),Vector3(0.021,0.30,0.012),webbing)
		box(chest,Vector3(side*0.098,1.15,-0.35),Vector3(0.03,0.042,0.014),rubber)
		box(chest,Vector3(side*0.098,1.152,-0.36),Vector3(0.014,0.020,0.008),metal)
		pouch(chest,Vector3(side*0.17,1.25,-0.24),Vector3(0.055,0.15,0.11),-1)
	rod(chest,Vector3(-0.065,1.51,-0.25),Vector3(-0.05,1.56,-0.25),0.012,webbing)
	rod(chest,Vector3(-0.05,1.56,-0.25),Vector3(0.05,1.56,-0.25),0.012,webbing)
	rod(chest,Vector3(0.05,1.56,-0.25),Vector3(0.065,1.51,-0.25),0.012,webbing)
	# Belt kit follows the pelvis, so it moves independently from the backpack.
	var belt=actor._anchor("Hips")
	soft_box(belt,Vector3(0,0.99,0),Vector3(0.35,0.045,0.24),webbing,0.025)
	box(belt,Vector3(0,0.99,0.135),Vector3(0.065,0.04,0.015),metal)
	pouch(belt,Vector3(-0.20,0.94,-0.08),Vector3(0.10,0.15,0.10),-1)
	soft_box(belt,Vector3(0.20,0.91,0.015),Vector3(0.07,0.20,0.09),rubber,0.015)
	box(belt,Vector3(0.20,1.015,0.015),Vector3(0.055,0.07,0.035),metal)
	if actor.role=="medic":
		pouch(chest,Vector3(0,1.05,-0.31),Vector3(0.26,0.12,0.16),-1)
		box(chest,Vector3(0,1.22,-0.35),Vector3(0.10,0.042,0.005),pale)
	elif actor.role=="engineer":
		rod(chest,Vector3(0.25,1.02,-0.24),Vector3(0.25,1.45,-0.24),0.018,webbing)
		soft_box(chest,Vector3(0.25,1.47,-0.24),Vector3(0.12,0.08,0.04),metal,0.008)
	elif actor.role=="gunner":
		pouch(belt,Vector3(0,0.94,-0.19),Vector3(0.28,0.15,0.12),-1)
	var head=actor._anchor("Head_2")
	var dome=SphereMesh.new();dome.radius=0.115;dome.height=0.11;dome.is_hemisphere=true;dome.radial_segments=24;dome.rings=12
	part(head,dome,Transform3D(Basis.IDENTITY.scaled(Vector3(1.07,1,1.15)),Vector3(0,1.74,-0.015)),fabric)
	soft_box(head,Vector3(0,1.745,0.12),Vector3(0.18,0.018,0.032),webbing,0.01)
	for side in [-1,1]:
		soft_box(head,Vector3(side*0.108,1.69,-0.02),Vector3(0.025,0.067,0.075),rubber,0.014)
		rod(head,Vector3(side*0.105,1.65,0.025),Vector3(side*0.068,1.52,0.075),0.008,webbing)
		rod(head,Vector3(side*0.068,1.52,0.075),Vector3(0,1.50,0.095),0.008,webbing)
	box(head,Vector3(0,1.78,0.12),Vector3(0.045,0.05,0.018),metal)
	rod(head,Vector3(-0.14,1.61,0.025),Vector3(-0.10,1.55,0.14),0.005,rubber)
	# Merge rigid subparts without flattening any animated skeleton joints.
	for parent in groups:
		var mesh=ArrayMesh.new()
		for mat in groups[parent]:
			var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			for record in groups[parent][mat]:surface.append_from(record.mesh,0,record.transform)
			surface.set_material(mat);surface.index();surface.commit(mesh)
		var n=MeshInstance3D.new();n.name="RiggedFieldEquipment";n.mesh=mesh;parent.add_child(n)
	groups.clear()

func part(parent,mesh,transform,mat):
	if not groups.has(parent):groups[parent]={}
	if not groups[parent].has(mat):groups[parent][mat]=[]
	groups[parent][mat].append({"mesh":mesh,"transform":transform})

func box(parent,pos,size,mat):
	var m=BoxMesh.new();m.size=size;part(parent,m,Transform3D(Basis.IDENTITY,pos),mat)

func soft_box(parent,pos,size,mat,bevel):
	# A sewn, softly stuffed volume: tapered corners, asymmetric bulge and
	# compression folds replace the previous hard octagonal box silhouette.
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides=32;var levels=12;var points=[]
	for j in range(levels+1):
		var t=float(j)/levels
		var cap=pow(maxf(0.0,sin(PI*t)),0.18)
		for i in range(sides+1):
			var angle=TAU*i/sides
			var cx=signf(cos(angle))*pow(absf(cos(angle)),0.45)
			var cz=signf(sin(angle))*pow(absf(sin(angle)),0.45)
			var crease=1.0+0.035*sin(t*33+angle*3)*sin(t*PI)
			var x=cx*size.x*.5*cap*crease
			var z=cz*size.z*.5*cap*(1.0+0.08*sin(t*PI))*crease
			points.append(Vector3(x,(t-.5)*size.y,z))
	for j in range(levels):
		for i in range(sides):
			var index=j*(sides+1)+i
			for offset in [0,1,sides+1,1,sides+2,sides+1]:
				surface.set_uv(Vector2(float((index+offset)%(sides+1))/sides,float((index+offset)/(sides+1))/levels))
				surface.add_vertex(points[index+offset])
	surface.generate_normals();surface.generate_tangents();surface.index();part(parent,surface.commit(),Transform3D(Basis.IDENTITY,pos),mat)

func rod(parent,start,end,radius,mat):
	var mesh=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=start.distance_to(end);mesh.radial_segments=10
	var direction=(end-start).normalized()
	part(parent,mesh,Transform3D(Basis(Quaternion(Vector3.UP,direction)),(start+end)/2),mat)

func pouch(parent,pos,size,front):
	soft_box(parent,pos,size,fabric,0.015)
	soft_box(parent,pos+Vector3(0,size.y*0.35,front*size.z*0.45),Vector3(size.x*0.93,size.y*0.24,0.015),webbing,0.005)
	for side in [-1,1]:box(parent,pos+Vector3(side*size.x*0.39,0,front*(size.z/2+0.003)),Vector3(0.004,size.y*0.77,0.004),pale)
	box(parent,pos+Vector3(0,size.y*0.20,front*(size.z/2+0.012)),Vector3(0.018,0.03,0.007),rubber)
