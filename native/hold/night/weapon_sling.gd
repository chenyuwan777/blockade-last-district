extends RefCounted
## A three-dimensional webbing loop from the stock over the right shoulder
## to the handguard swivel. Only the unsupported middle carries inertia.
var web
var material
var offset=Vector3.ZERO
var torso
var carrier_rest
var anchors=[]
var path=PackedVector3Array()
const N=22

func fit(actor):
	torso=actor.skeleton.find_bone("Torso")
	carrier_rest=actor.skeleton.get_bone_global_rest(torso).affine_inverse()
	web=MeshInstance3D.new()
	web.name="RifleWebbing"
	material=ShaderMaterial.new()
	material.shader=preload("res://hold/night/weapon_sling.gdshader")
	web.material_override=material
	web.custom_aabb=AABB(Vector3(-1.,.12,-1.),Vector3(2.,2.,2.))
	var ribbon=SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile=[Vector2(-.015,-.0015),Vector2(-.015,.002),Vector2(-.012,.002),Vector2(-.012,.0013),Vector2(.012,.0013),Vector2(.012,.002),Vector2(.015,.002),Vector2(.015,-.0015),Vector2(-.015,-.0015)]
	for k in profile.size()-1:
		var dir=profile[k].direction_to(profile[k+1])
		for j in N+1:
			for q in [profile[k],profile[k+1]]:
				ribbon.set_normal(Vector3(-dir.y,dir.x,0.))
				ribbon.set_uv(Vector2(q.x/.03+.5,float(j)/N))
				ribbon.add_vertex(Vector3(q.x,q.y,j))
			if j>0:
				var index=k*(N+1)*2+(j-1)*2
				for corner in [0,1,2,2,1,3]:ribbon.add_index(index+corner)
	web.mesh=ribbon.commit()
	actor.add_child(web)
	path.resize(N+1)

func sync(actor):
	var rig=actor.skeleton
	web.visible=actor.weapon.visible and not actor._dying
	if not web.visible:return
	var base=actor.global_transform.affine_inverse()*rig.global_transform
	var vest=base*rig.get_bone_global_pose(torso)*carrier_rest
	var inverse=vest.affine_inverse()
	# The shoulder keeper is sewn into the kit's 68 mm strap. A humerus
	# socket sweeps behind the carrier when the shooter turns the elbow.
	var crown=vest*Vector3(-.153,1.539,-.029)
	var stock=actor.weapon.transform*Vector3(-.318,-.021,.028)
	var swivel=actor.weapon.transform*Vector3(.212,-.023,.033)
	anchors=[stock,crown,swivel]
	offset=actor.feet.sling if actor.feet!=null else Vector3.ZERO
	var edge=vest*Vector3(-.267,1.556,.088)
	var press=actor.rifle_pose.cheek.cushion.compression if actor.rifle_pose.cheek!=null else 0.
	var hang=Vector3(-.098,-.223+.014*press,.032-.009*press)+offset
	for j in N+1:
		if j<=6:
			var u=j/6.
			path[j]=stock.bezier_interpolate(stock+vest.basis*Vector3(-.068,.061,.008),vest*Vector3(-.211,1.539,-.084),crown,u)
		else:
			var u=(j-6)/float(N-6)
			path[j]=crown.bezier_interpolate(edge,swivel+hang*1.37,swivel,u)+hang*sin(PI*u)*.54
	# Keep the loose loop outside the plate, yoke and three front pouches.
	# Include the whole half width and feather the projected edge.
	for j in range(7,N):
		var p=inverse*path[j]
		var overlap=minf(smoothstep(.015,.068,p.z),1.-smoothstep(.263,.331,p.z))
		overlap*=1.-smoothstep(1.493,1.549,p.y)
		p.x=lerpf(p.x,minf(-.203,p.x),overlap)
		path[j]=vest*p
	# Force a short straight through the actual shoulder keeper.
	path[5]=vest*Vector3(-.153,1.539,-.056)
	path[7]=vest*Vector3(-.153,1.539,-.002)
	# Sweep a rectangular profile with two folded selvedges. Transport
	# the across vector to prevent a 180 degree flip at a vertical tangent.
	var across=vest.basis.x.normalized()
	var axes=PackedVector3Array()
	var normals=PackedVector3Array()
	axes.resize(N+1)
	normals.resize(N+1)
	for run in [range(6,-1,-1),range(6,N+1)]:
		across=vest.basis.x.normalized()
		for j in run:
			var tangent=path[maxi(0,j-1)].direction_to(path[mini(N,j+1)])
			across=across.slide(tangent).normalized()
			if across.length_squared()<.9:across=tangent.cross(Vector3.UP).normalized()
			axes[j]=across
			normals[j]=tangent.cross(across)
	material.set_shader_parameter("points",path)
	material.set_shader_parameter("across",axes)
	material.set_shader_parameter("outside",normals)
