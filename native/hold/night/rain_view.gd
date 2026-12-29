extends Node3D
## Snapshot only. One batch for airborne streaks and another for the
## short-lived beads that spread from their points of impact.
const House=preload("res://hold/defense.gd")
var source
var surfaces={}
var linked={}
var maps={}
var revisions={}
var streaks
var beads
var last_time=-1.

func receiver(label,node):
	# The underlying batches normally share materials with the rest of
	# the house. A wet sill must not darken the furniture or shop below.
	var private_surface=node.material_override.duplicate()
	node.material_override=private_surface
	if not linked.has(label):linked[label]=[]
	linked[label].append(private_surface)
	surfaces[label]=private_surface

func batch(label,capacity):
	var item=MultiMeshInstance3D.new()
	add_child(item)
	item.name=label
	var m=MultiMesh.new()
	m.mesh=SphereMesh.new()
	m.mesh.radial_segments=8
	m.mesh.rings=4
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=true
	m.instance_count=capacity
	m.visible_instance_count=0
	m.custom_aabb=AABB(Vector3(1.94,House.H-.03,.42),Vector3(4.1,2.7,5.64))
	item.multimesh=m
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness=.085
	mat.metallic_specular=.84
	item.material_override=mat
	return m

func setup(house):
	name="DiningRoomRain"
	receiver("wall",house.upstairs.get_node("box7"))
	receiver("wall",house.upstairs.get_node("East/box7"))
	receiver("wood",house.upstairs.get_node("Slabs/box1"))
	receiver("sill",house.upstairs.get_node("South/box0"))
	var dining=house.upstairs.get_node("DiningRoom")
	receiver("table",dining.get_node("linen10"))
	for tag in ["bevel1","box1","pole3","pole1"]:receiver("joinery",dining.get_node(tag))
	for tag in ["bowl8","cup8","orb0","ring3","pole0","bowl3"]:
		if dining.has_node(tag):receiver("ware",dining.get_node(tag))
	receiver("trim",house.upstairs.get_node("South/UpperWall/box3"))
	for node in dining.get_children():
		if node is Node3D and node.has_node("round6"):
			receiver("chair",node.get_node("round6"))
			for tag in ["box1","pole1"]:
				if node.has_node(tag):receiver("back",node.get_node(tag))
	streaks=batch("Streaks",288)
	beads=batch("Splash",192)

func attach_sash(sash):
	# A restart replaces the sash, keeping the building and its light rig.
	source=null
	linked.trim.resize(1)
	receiver("trim",sash.get_node("bevel3"))

func bind(rain):
	source=rain
	last_time=-1.
	for label in surfaces:
		var film=rain.films[label]
		var area=film.area
		var tex=ImageTexture.create_from_image(film.image())
		maps[label]=tex
		revisions[label]=film.revision
		var band={"chair":.015,"back":.52,"wall":.71,"joinery":.58,"ware":.11,"trim":.05}.get(label,.005)
		for surface in linked[label]:
			surface.set_shader_parameter("rain_film",tex)
			surface.set_shader_parameter("rain_layout",{"joinery":1,"back":2,"wall":3}.get(label,0))
			surface.set_shader_parameter("rain_bounds",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))
			surface.set_shader_parameter("rain_band",Vector2(film.height,band))

func sync(rain,lower):
	visible=not lower
	if source!=rain:bind(rain)
	if lower or rain.clock==last_time:return
	last_time=rain.clock
	for label in surfaces:
		var film=rain.films[label]
		if film.revision==revisions[label]:continue
		maps[label].update(film.image())
		revisions[label]=film.revision
	var count=0
	for drop in rain.flights:
		if count>=streaks.instance_count:break
		if drop.age<=0.:continue
		var a=rain.position_at(drop.origin,drop.velocity,maxf(0.,drop.age-.010))
		var b=rain.position_at(drop.origin,drop.velocity,drop.age)
		var axis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		var size=Vector3(.0026,.5*a.distance_to(b),.0026)
		streaks.set_instance_transform(count,Transform3D(axis*Basis.from_scale(size),(a+b)*.5))
		streaks.set_instance_color(count,Color(.73,.84,.98,.57))
		count+=1
	streaks.visible_instance_count=count
	count=0
	for drop in rain.impacts:
		var t=drop.age/.126
		var fabric=drop.surface=="table" or drop.surface=="chair"
		var spread=.009 if fabric else .041
		for j in (1 if fabric else 3):
			if count>=beads.instance_count:break
			var angle=drop.origin.x*19.+TAU*j/3.
			var normal=drop.get("normal",Vector3.UP)
			var arc=Basis(Quaternion(Vector3.UP,normal))*Vector3(sin(angle),0.,cos(angle))
			var at=drop.end+arc*spread*t+normal*(.002+(.002 if fabric else .016)*4.*t*(1.-t))
			at.y-=.013*t*t*(1.-absf(normal.y))
			var width=(.006 if fabric else .008)*(1.-.6*t)
			beads.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(width,width*.47,width)),at))
			beads.set_instance_color(count,Color(.74,.87,.99,.74*(1.-t)))
			count+=1
	beads.visible_instance_count=count
