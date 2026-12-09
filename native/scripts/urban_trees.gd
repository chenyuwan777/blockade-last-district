extends RefCounted
const Surfaces=preload("res://scripts/surface_library.gd")
const LEAVES=preload("res://assets/vegetation/leaves.gdshader")
static var variants={}
var random=RandomNumberGenerator.new()
var branches:SurfaceTool
var leaf_transforms=[]
var leaf_colors=[]
var leaf_variation=[]
var species=0

static func spawn(parent,p,index):
	var kind=index%3
	if not variants.has(kind):variants[kind]=load("res://scripts/urban_trees.gd").new().generate(kind)
	var data=variants[kind]
	var tree=Node3D.new();tree.name=["PlaneTree","WeepingWillow","GinkgoTree"][kind]
	parent.add_child(tree);tree.position=p;tree.rotation.y=index*2.399;tree.scale=Vector3.ONE*(.91+float(index%4)*.065)
	var trunk=MeshInstance3D.new();trunk.name="BarkAndBranches";trunk.mesh=data.wood;tree.add_child(trunk)
	for low in [false,true]:
		var crown=MultiMeshInstance3D.new();crown.name="DistantLeafCanopy" if low else "VolumetricLeaves"
		crown.multimesh=data.distant if low else data.leaves;crown.extra_cull_margin=.15
		if low:crown.visibility_range_begin=8.
		else:crown.visibility_range_end=8.
		tree.add_child(crown)
	tree.set_meta("species",kind);tree.set_meta("leaf_count",data.leaves.instance_count)
	return tree

func curve(a,b,bend,t):return a.lerp(b,t)+bend*(4.*t*(1.-t))

func generate(kind):
	species=kind;random.seed=81173+kind*417
	branches=SurfaceTool.new();branches.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height=[7.6,6.5,7.0][kind]
	var top=Vector3(.18,height,0.12);var trunk_bend=Vector3(.13,0,-.10)
	branch(Vector3.ZERO,top,.23,.025,trunk_bend)
	for i in range(6):
		var angle=i*TAU/6
		branch(Vector3(cos(angle)*.65,.015,sin(angle)*.65),Vector3(0,.42,0),.025,.12,Vector3(0,.04,0))
	# Unequal primary forks, then secondary branches and actual leafy twigs.
	for primary in range(9):
		var az=primary*2.399+random.randf_range(-.23,.23)
		var level=.36+primary*.055
		var start=curve(Vector3.ZERO,top,trunk_bend,level)
		var spread=lerpf(2.05,.75,float(primary)/8.)*[1.,1.12,.86][kind]
		var end=start+Vector3(cos(az)*spread,random.randf_range(1.0,1.8),sin(az)*spread)
		var bend=Vector3(cos(az)*.22,.2,sin(az)*.22)
		branch(start,end,lerpf(.085,.04,float(primary)/8.),.012,bend)
		for sub in range(5):
			var t=.38+sub*.13
			var base=curve(start,end,bend,t)
			var angle=az+(-1. if sub%2==0 else 1.)*random.randf_range(.5,1.1)
			var tip=base+Vector3(cos(angle)*.68,random.randf_range(.25,.65) if kind!=1 else -.45,sin(angle)*.68)
			var secondary_bend=Vector3(0,.18 if kind!=1 else -.15,0)
			branch(base,tip,.019,.004,secondary_bend)
			for twig in range(4):
				var tb=curve(base,tip,secondary_bend,.35+twig*.2)
				var ta=angle+random.randf_range(-1.25,1.25)
				var te=tb+Vector3(cos(ta)*.50,random.randf_range(.15,.4) if kind!=1 else -random.randf_range(.75,1.20),sin(ta)*.50)
				var droop=Vector3(0,-.08 if kind==1 else .04,0)
				branch(tb,te,.006,.0012,droop)
				var count=36 if kind==1 else 22
				for j in range(count):
					var u=.08+.90*(j+.5)/count
					var leaf_angle=j*2.399+ta
					var direction=Vector3(cos(leaf_angle),random.randf_range(-.25,.35) if kind!=1 else -.65,sin(leaf_angle)).normalized()
					var right=Vector3.UP.cross(direction).normalized();var up=direction.cross(right)
					var scale=random.randf_range(.16,.23) if kind!=1 else random.randf_range(.18,.28)
					var pos=curve(tb,te,droop,u)+direction*.004
					leaf_transforms.append(Transform3D(Basis(right,up,direction).scaled(Vector3.ONE*scale),pos))
					var color=[Color("536737"),Color("607340"),Color("728347")][kind]
					leaf_colors.append(color.darkened(random.randf_range(0,.20)).lightened(.05 if j%9==0 else 0.))
					leaf_variation.append(Color(random.randf(),random.randf(),random.randf(),1.))
	branches.generate_normals();branches.generate_tangents();branches.index()
	branches.set_material(Surfaces.get_surface(["bark_platanus","bark_willow","bark_brown_02"][kind],1.,Color.WHITE,false))
	var material=ShaderMaterial.new();material.shader=LEAVES;material.set_shader_parameter("species",float(kind))
	var result={"wood":branches.commit()}
	for low in [false,true]:
		var mesh=leaf_mesh(kind,low);mesh.surface_set_material(0,material)
		var multi=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_colors=true;multi.use_custom_data=true;multi.mesh=mesh;multi.instance_count=leaf_transforms.size()
		for i in range(leaf_transforms.size()):
			multi.set_instance_transform(i,leaf_transforms[i]);multi.set_instance_color(i,leaf_colors[i]);multi.set_instance_custom_data(i,leaf_variation[i])
		result["distant" if low else "leaves"]=multi
	return result

func branch(a,b,r0,r1,bend):
	var points=[];var sides=18 if r0>.08 else 10 if r0>.012 else 6;var levels=10 if r0>.012 else 5
	var direction=(b-a).normalized();var initial=Vector3.UP.cross(direction).normalized()
	if initial.length()<.1:initial=Vector3.RIGHT
	for j in range(levels+1):
		var t=float(j)/levels;var p=curve(a,b,bend,t)
		var tangent=((b-a)+bend*(4.-8.*t)).normalized()
		var axis=(initial-tangent*initial.dot(tangent)).normalized();var other=tangent.cross(axis)
		for k in range(sides+1):
			var angle=TAU*k/sides
			var radius=lerpf(r0,r1,pow(t,.8))*(1.+.035*sin(angle*5.+t*3.))
			points.append(p+(axis*cos(angle)+other*sin(angle))*radius)
	for j in range(levels):
		for k in range(sides):
			var index=j*(sides+1)+k
			for offset in [0,sides+1,1,1,sides+1,sides+2]:
				var idx=index+offset
				branches.set_uv(Vector2(float(idx%(sides+1))/sides*maxf(.08,TAU*r0),float(idx/(sides+1))/levels*a.distance_to(b)))
				branches.add_vertex(points[idx])

func leaf_mesh(kind,low):
	var s=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels=3 if low else 8;var across=2 if low else 4;var stride=across+1
	var points=[];var tex=[]
	for i in range(levels+1):
		var t=float(i)/levels
		var blade=maxf(0.,(t-.10)/.90)
		var width=sin(blade*PI)*.39
		if kind==0:width*=.77+.23*cos(blade*PI*5.)
		elif kind==1:width*=.24
		else:width=pow(blade,.65)*.55*(1.-smoothstep(.80,1.,blade)*.25)
		if t<.11:width=.006
		for j in range(across+1):
			var u=float(j)/across*2.-1.
			var curl=sin(blade*PI)*(.10+.12*u*u)+u*.035*sin(blade*TAU)
			var z=t-(.10*(1.-absf(u))*smoothstep(.80,1.,t) if kind==2 else 0.)
			points.append(Vector3(u*width,curl,z));tex.append(Vector2((u+1.)*.5,t))
	var layer_count=points.size()
	for bottom in [false,true]:
		for i in range(levels):
			for j in range(across):
				var idx=i*stride+j
				var order=[0,1,stride,1,stride+1,stride] if not bottom else [0,stride,1,1,stride,stride+1]
				for offset in order:
					var p=points[idx+offset];p.y+=-.003 if bottom else .003
					s.set_uv(tex[idx+offset]);s.add_vertex(p)
	if not low:
		var boundary=[]
		for i in range(levels+1):boundary.append(i*stride)
		for j in range(1,across+1):boundary.append(levels*stride+j)
		for i in range(levels-1,-1,-1):boundary.append(i*stride+across)
		for j in range(across-1,0,-1):boundary.append(j)
		for i in range(boundary.size()):
			var a=boundary[i];var b=boundary[(i+1)%boundary.size()]
			for pair in [[a,1],[b,1],[a,-1],[b,1],[b,-1],[a,-1]]:
				s.set_uv(tex[pair[0]]);s.add_vertex(points[pair[0]]+Vector3(0,.003*pair[1],0))
	s.generate_normals();s.generate_tangents();s.index();return s.commit()
