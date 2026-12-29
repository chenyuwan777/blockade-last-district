extends Node3D
## Fixed seeds, wind and time. The cloth hem follows the same rolled arc as
## FurnitureMesh. Canvas and the steel lintel discharge at different edges.
const COUNT=36
var sheet=ShaderMaterial.new()
var beads
var steps
var toes
var circles
var spatter
var spray_points=[]
var clock=-1.
var wind=Vector2.ZERO
var hits=0
var origins=[]
var landings=[]

func batch(label,mesh,count,mat):
	var node=MultiMeshInstance3D.new()
	node.name=label
	add_child(node)
	var b=MultiMesh.new()
	b.transform_format=MultiMesh.TRANSFORM_3D
	b.use_custom_data=true
	b.mesh=mesh
	b.instance_count=count
	b.custom_aabb=AABB(Vector3(-17.,-.1,-14.),Vector3(34.,11.,31.))
	node.multimesh=b
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b

func setup():
	var rng=RandomNumberGenerator.new()
	rng.seed=4198
	sheet.shader=preload("res://hold/night/street_rain.gdshader")
	var drop=SphereMesh.new()
	drop.radial_segments=5
	drop.rings=2
	var field=batch("Street",drop,2100,sheet)
	for j in field.instance_count:
		field.set_instance_transform(j,Transform3D.IDENTITY)
		field.set_instance_custom_data(j,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var clear=StandardMaterial3D.new()
	clear.albedo_color=Color(.63,.718,.79,.48)
	clear.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness=.11
	clear.metallic_specular=.8
	beads=batch("Hem",drop,COUNT,clear)
	spatter=batch("SplashCrown",drop,COUNT*4,clear)
	var torus=TorusMesh.new()
	torus.inner_radius=.92
	torus.outer_radius=1.
	torus.rings=18
	torus.ring_segments=4
	circles=batch("Rings",torus,COUNT,clear)
	steps=batch("WetBoot",torus,16,clear)
	toes=batch("ToeSpray",drop,96,clear)
	steps.visible_instance_count=0
	toes.visible_instance_count=0
	var end=preload("res://hold/furniture_mesh.gd").rolled(1.6,1.21,.099)
	for i in COUNT:
		var x=(i%15-7)*.322+(-3.55 if i<15 else 3.55)
		var hem=Vector3(x,2.671-.158*end.x-end.y-.018-.058*end.y,5.982+end.x)
		if i>=30:hem=Vector3((i-32.5)*.392,2.494,7.749)
		origins.append(hem)

func sync(time,wind_now):
	if clock==time and wind==wind_now:return
	clock=time
	wind=wind_now
	sheet.set_shader_parameter("seconds",clock)
	sheet.set_shader_parameter("wind",wind)
	hits=0
	landings.clear()
	spray_points.clear()
	var drips=0
	for j in COUNT:
		var start=origins[j]
		var fall=sqrt(2.*(start.y-.006)/9.81)
		var period=fall+.346+.035*(j%8)
		var t=fposmod(time+.81874*j,period)
		var travel=minf(fall,t)
		var v=Vector3(wind.x,0.,wind.y)*.046
		var p=start+v*travel+Vector3.DOWN*4.905*travel*travel
		if t<fall:
			var stretch=.006+.045*t
			beads.set_instance_transform(drips,Transform3D(Basis.from_scale(Vector3(.006,stretch,.006)),p))
			drips+=1
		else:
			landings.append(p)
			var age=(t-fall)/(period-fall)
			# Four short ballistic beads rise where each hem drop actually
			# reaches the street. Clear the frame when no drop is in range.
			var flight=t-fall
			for k in 4:
				var theta=j*5.891+k*1.571
				var velocity=Vector3(cos(theta)*.41,.458+.129*cos(theta*3.),sin(theta)*.41)+v*.63
				var bead=p+velocity*flight+Vector3.DOWN*4.905*flight*flight
				if bead.y<=.008:continue
				spatter.set_instance_transform(spray_points.size(),Transform3D(Basis.from_scale(Vector3(.004,.006,.004)),bead))
				spray_points.append(bead)
			var radius=.015+.109*sqrt(age)
			circles.set_instance_transform(hits,Transform3D(Basis.from_scale(Vector3(radius,.019*(1.-age),radius*.82)),p))
			hits+=1
	spatter.visible_instance_count=spray_points.size()
	beads.visible_instance_count=drips
	circles.visible_instance_count=hits

func step_water(tracks):
	var count=0
	var rings=0
	for mark in tracks.road_contact:
		var t=tracks.current-mark.time
		if t<0. or t>=.49:continue
		var sole=mark.frame
		var u=t/.49
		var size=.048+.13*sqrt(u)
		var stretch=Basis.from_scale(Vector3(size,.011*(1.-u),size+.092))
		steps.set_instance_transform(rings,Transform3D(sole.basis*stretch,sole.origin+Vector3.UP*.002))
		rings+=1
		for j in 6:
			var sign_x=1. if j%2==0 else -1.
			var v=Vector3(sign_x*(.23+.03*j),.53+.069*cos(j+mark.id),.22+.022*j)
			var q=Vector3(sign_x*.054,.002,-.107+float(j/2)*.103)+t*v+Vector3.DOWN*4.905*t*t
			if q.y<.002:continue
			toes.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(.004,.007,.004)),sole*q))
			count+=1
	steps.visible_instance_count=rings
	toes.visible_instance_count=count
