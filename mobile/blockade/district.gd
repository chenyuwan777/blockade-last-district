extends Node3D
# The desktop navigation data also drives the phone scenery and floor cutaways.
const City=preload("res://scripts/world_data.gd")
const Actor=preload("res://scripts/actor_visual.gd")
var camera=Camera3D.new()
var focus=Vector2(48,44)
var zoom=1.0
var scale_width=100.0
var building=""
var level=0
var floors={}
var interiors={}
var people={}
var moving=MultiMeshInstance3D.new()
var cubes=[]
var colors=[]
var box=BoxMesh.new()
var root:Node3D
var ground_color=Color("4b5659")

func _ready():
	var material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=0.95
	box.material=material
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202d31")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d3e0ee")
	env.ambient_light_energy=0.78
	camera.environment=env
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.far=350
	add_child(camera)
	camera.current=true
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-51,-31,0)
	sun.light_color=Color("ffe3ba")
	sun.light_energy=1.08
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=210
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	_streets()
	_flush(self)
	for b in City.create_buildings():
		var exterior=Node3D.new()
		add_child(exterior)
		floors[b.id]=exterior
		_block(b)
		_flush(exterior)
	add_child(moving)
	moving.multimesh=_batch(1800)
	position_camera()

func _batch(count):
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=box
	batch.instance_count=count
	return batch

func _cube(x,y,z,w,h,d,c,angle=0.0):
	var basis=Basis(Vector3.UP,angle).scaled_local(Vector3(w,h,d))
	cubes.append(Transform3D(basis,Vector3(x,y,z)))
	colors.append(c if c is Color else Color(c))

func _flush(parent,dynamic=false):
	if cubes.is_empty() and not dynamic:return
	var instance=moving if dynamic else MultiMeshInstance3D.new()
	if not dynamic:
		parent.add_child(instance)
		instance.multimesh=_batch(cubes.size())
	var batch=instance.multimesh
	var count=mini(batch.instance_count,cubes.size())
	batch.visible_instance_count=count
	for i in range(count):
		batch.set_instance_transform(i,cubes[i])
		batch.set_instance_color(i,colors[i])
	cubes.clear()
	colors.clear()

func _streets():
	_cube(48,-0.11,44,110,0.2,100,ground_color)
	for x in [16,48,80]:
		for z in [23,65]:
			_cube(x,0.02,z,26.1,0.1,28.1,"9a998e")
			_cube(x,0.077,z,25.1,0.03,27.1,"858984")
			for i in range(-10,11,5):
				_cube(x+i,0.1,z,0.06,0.012,27,"707571")
				_cube(x,0.1,z+i,25,0.014,0.055,"707571")
	for i in range(0,98,4):
		if i%32!=0:
			_cube(i,0.009,44,2,0.02,0.12,"dcbe72")
	for x in [32,64]:
		for z in range(0,89,4):
			if abs(z-44)>4:_cube(x,0.01,z,0.12,0.025,1.8,"c4bfa8")
		for side in [-1,1]:
			for stripe in range(-4,5):
				_cube(x+stripe*0.6,0.015,44+side*6,0.33,0.025,1.6,"c2c3b8")
			for stripe in range(-6,7):
				_cube(x+side*4.2,0.015,44+stripe*0.95,1.35,0.025,0.48,"c2c3b8")
	for i in range(16):
		var a=i*TAU/16
		_cube(48+sin(a)*2.65,0.03,44+cos(a)*2.65,0.66,0.04,0.17,"f8c252",a)
	for patch in City.surface_patches():
		var p=patch.pos
		for j in range(13):
			var wet=patch.kind=="puddle"
			_cube(p.x+sin(j*1.7)*1.2,0.025,p.y+cos(j*5.1)*1.6,1.1 if wet else 0.7,0.025 if wet else 0.34,1.4 if wet else 0.42,"819899" if wet else "857a6b",float(j))
	var number=0
	for obj in City.street_obstacles():
		var p=obj.pos
		var v=obj.size
		var paint=["916352","77888b","b7b5a8","56676e","92764b"][number%5]
		number+=1
		_cube(p.x,0.5,p.y,v.x,0.74,v.y,paint)
		_cube(p.x,1.04,p.y,v.x*(0.57 if v.x>v.y else 0.94),0.58,v.y*(0.57 if v.y>v.x else 0.94),"283b42")
		_cube(p.x,1.37,p.y,v.x*(0.46 if v.x>v.y else 0.93),0.12,v.y*(0.46 if v.y>v.x else 0.93),paint)
		if p==City.food_cart().pos:
			for j in range(9):_cube(p.x-2+j*0.5,2,p.y,0.5,0.17,2.15,"b94f3c" if j%2==0 else "e8d9b7")

func _block(b):
	var x=b.pos.x
	var z=b.pos.y
	var w=b.size.x
	var d=b.size.y
	var h=b.floors*3.4
	_cube(x,h/2,z,w,h,d,b.color)
	for i in range(b.floors):
		var y=i*3.4+1.82
		_cube(x,y+1.46,z,w+0.25,0.21,d+0.25,"b7b4a6")
		for sign_z in [-1,1]:
			for j in range(1,int(w/2)):
				var dx=j*2.0-w/2
				if i==0 and abs(dx)<1.8:continue
				_cube(x+dx,y,z+sign_z*d/2,1.32,1.81,0.14,"dbc184" if (i+j+int(x/16))%9==0 else "33444a")
				_cube(x+dx,y-0.92,z+sign_z*d/2,1.5,0.16,0.38,"b6b2a2")
			for j in range(1,int(d/2)):
				_cube(x+sign_z*w/2,y,z+j*2.0-d/2,0.15,1.5,1.3,"2e434d")
	_cube(x,h+0.09,z,w-0.65,0.17,d-0.65,"656d6d")
	for i in range(3):
		_cube(x+w*0.27,h+0.57,z-2+i*2.05,2.2,1,1.62,"a5aba2")
		_cube(x+w*0.27,h+1.1,z-2+i*2.05,1.03,0.08,1.02,"464e51")
	var front=z+b.door_side*d/2
	_cube(x,1.43,front,2.6,2.7,0.23,"23363a")
	_cube(x,0.17,b.door.y,3.2,0.14,1.5,"dac899")
	for i in range(9):
		_cube(x-3.2+i*0.8,2.86,front+b.door_side*0.7,0.8,0.2,1.55,"f3e2bc" if b.id=="market" and i%2==1 else "aa4937" if b.id in ["market","clinic"] else "37545c")
	if b.id=="clinic":
		_cube(x-3,h+0.22,z,5,0.14,1.6,"ecebe2")
		_cube(x-3,h+0.23,z,1.6,0.15,5,"ecebe2")
	if b.id=="power":
		for j in range(5):_cube(x-2.5+j*0.73,h+0.65,z,0.22,1.25,4.5,"c19a49")

func inspect(b,f):
	if floors.has(building):floors[building].show()
	for inside in interiors.values():inside.hide()
	building=b.get("id","")
	level=f
	if building=="":return
	floors[building].hide()
	var key=building+str(f)
	if not interiors.has(key):
		var inside=Node3D.new()
		add_child(inside)
		interiors[key]=inside
		var l=City.floor_layout(b,f)
		var y=f*3.4+0.4
		_cube(b.pos.x,y/2,b.pos.y,b.size.x,y,b.size.y,"89877a")
		for room in l.rooms:
			var p=room.rect.get_center()
			_cube(p.x,y+0.01,p.y,room.rect.size.x-0.1,0.02,room.rect.size.y,"ac9f86" if room.kind in ["bed","sofa","dining"] else "8e9f97")
		for wall in l.walls:
			var p=wall.get_center()
			_cube(p.x,y+0.74,p.y,wall.size.x,1.45,wall.size.y,"dfdac5")
		for item in l.furniture:
			var p=item.pos
			var v=item.size
			_cube(p.x,y+item.height/2,p.y,v.x,item.height,v.y,"695342" if item.action else "596c70")
			_cube(p.x,y+item.height,p.y,v.x+0.05,0.08,v.y+0.06,"caae78" if item.action else "bec5b8")
			if item.kind=="bed":_cube(p.x,y+item.height+0.12,p.y-0.67,v.x*0.73,0.18,0.61,"ecead5")
		if b.floors>1:
			for i in range(10):_cube(l.stair_bottom.x,y+0.1+i*0.1,l.stair_bottom.y+i*0.6,1.65,0.2,0.56,"c8c8b7")
		_flush(inside)
	interiors[key].show()

func position_camera():
	var view=get_viewport().get_visible_rect().size
	var aspect=view.x/maxf(view.y,1)
	scale_width=maxf(101,86*aspect)/zoom
	camera.size=scale_width
	var target=Vector3(focus.x,level*3.4 if building!="" else 0,focus.y)
	camera.position=target+Vector3(0,114,60)
	camera.look_at(target,Vector3.UP)

func point(p,height=0.0):
	var pt=camera.unproject_position(Vector3(p.x,height,p.y))/get_viewport().get_visible_rect().size
	return [pt.x,pt.y]

func ground(x,y):
	var pt=get_viewport().get_visible_rect().size*Vector2(x,y)
	var hit=Plane(Vector3.UP,level*3.4+0.45 if building!="" else 0.0).intersects_ray(camera.project_ray_origin(pt),camera.project_ray_normal(pt))
	return Vector2(hit.x,hit.z)

func _person(m,style,tint,chosen,dt,paused,live):
	if m.hp<=0 or m.get("rescued",false):return
	if m.building_id!="" and (m.building_id!=building or m.floor!=level):return
	var p=m.pos
	var y=m.get("elevation",0.0)
	var pt=point(p,y)
	if pt[0]<-0.1 or pt[0]>1.1 or pt[1]<-0.12 or pt[1]>1.15:return
	var infected=style in ["walker","runner","brute"]
	var near_view=scale_width<48 and style!="civilian" and live.size()<32
	if near_view:
		if not people.has(m.id):
			var actor=Actor.new()
			add_child(actor)
			actor.setup(infected,tint,style,people.size())
			people[m.id]=actor
		people[m.id].pose(m,dt,chosen,paused)
		live[m.id]=true
	else:
		var size=1.4 if style=="brute" else 0.86
		_cube(p.x,y+0.95,p.y,size,1.34,size*0.72,tint,m.heading)
		_cube(p.x,y+1.76,p.y,size*0.72,0.46,size*0.72,"865048" if infected else "bda88a" if style=="civilian" else "344348")
		if not infected and style!="civilian":_cube(p.x+0.56*sin(m.heading),y+1.36,p.y+0.56*cos(m.heading),0.19,0.19,1.0,"1c2829",m.heading)
	if chosen or infected or style=="civilian":
		_cube(p.x,y+0.24,p.y,1.24,0.07,1.24,tint,PI/4)

func sync(sim,selected,dt):
	var live={}
	for s in sim.squads:
		for m in s.members:_person(m,s.role,s.color,s.id==selected,dt,sim.paused,live)
	for z in sim.enemies:_person(z,z.type,Color("ee5947"),false,dt,sim.paused,live)
	for c in sim.civilians:_person(c,"civilian",Color("f4d179"),false,dt,sim.paused,live)
	for key in people.keys():
		if not live.has(key):
			people[key].queue_free()
			people.erase(key)
	for fx in sim.effects:
		var a=fx.from
		var b=fx.to
		if fx.type=="shot" and a.distance_to(b)>0.01:
			var v=b-a
			var mid=(a+b)*0.5
			var t=Transform3D(Basis(),Vector3(mid.x,1.3+(fx.from_elevation+fx.to_elevation)*0.5,mid.y))
			var delta=Vector3(v.x,fx.to_elevation-fx.from_elevation,v.y)
			t.basis=Basis.looking_at(delta.normalized(),Vector3.UP).scaled_local(Vector3(0.065,0.065,delta.length()))
			cubes.append(t)
			colors.append(Color("ffd178"))
		elif fx.type in ["hit","death","grenade"]:
			_cube(b.x,0.17+fx.to_elevation,b.y,1.23,0.09,1.18,"993c30" if fx.type!="grenade" else "ffba42",0.34)
	_flush(self,true)
