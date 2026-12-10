extends Node3D
class_name CityVisuals

const Details=preload("res://scripts/room_details.gd")
const Assets = preload("res://scripts/asset_library.gd")
const City = preload("res://scripts/world_data.gd")
const Batcher = preload("res://scripts/static_batcher.gd")
const Trees=preload("res://scripts/urban_trees.gd")
const Surfaces=preload("res://scripts/surface_library.gd")
var tree_index=0
var geometry = {}
var batched_instances = 0
var floor_shells = {}
var cutaway_groups = {}
var inspected_floor = -1
var door_nodes = {}

var roofs = {}
var floors = {}
var building_roots = {}
var labels = {}
var lights = []
var rng = RandomNumberGenerator.new()
var mats = {}
var font = SystemFont.new()
var selected_ring: MeshInstance3D
var surface_texture: NoiseTexture2D
var roof_materials = {}
var object_nodes = {}
var closed_floors = {}
var roof_tweens = {}
var roof_opacity = {}
var inspected_id = ""
var sun: DirectionalLight3D

func mat(key, color: Color, roughness = 0.8, metallic = 0.0, emission = 0.0):
	if mats.has(key):
		return mats[key]
	var scan=""
	if key in ["asphalt","patch"]:scan="asphalt_02"
	elif key in ["curb","paving","roof","floor"]:scan="concrete_pavement"
	elif key=="interior":scan="plastered_wall_02"
	elif key=="wood":scan="wood_floor_worn"
	if scan!="":
		var surface=Surfaces.get_surface(scan,2.8,Color.WHITE if key!="interior" else Color("b4b7af"))
		mats[key]=surface;return surface
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if key in ["asphalt", "curb", "paving", "roof", "floor", "interior", "patch"] or key.begins_with("room_floor_") or key.begins_with("sky_"):
		# Existing licensed concrete maps add surface response to procedural walls
		# and slabs; the modular brick exteriors retain their authored PBR maps.
		m.normal_enabled=true
		m.normal_texture=preload("res://assets/city/T_Concrete_Normal.png")
		m.normal_scale=0.32 if key=="interior" else 0.65
		m.roughness_texture=preload("res://assets/city/T_Concrete_ORM.png")
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.38
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emission > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	mats[key] = m
	return m

func box(parent, p: Vector3, size: Vector3, material):
	var n = MeshInstance3D.new()
	var key = "box/"+str(size)
	if not geometry.has(key):
		var shape=BoxMesh.new()
		shape.size=size
		geometry[key]=shape
	var mesh = geometry[key]
	n.mesh = mesh
	n.material_override = material
	n.position = p
	parent.add_child(n)
	return n

func cylinder(parent, p: Vector3, radius, height, material, top = -1.0):
	var n = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius if top < 0 else top
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	n.mesh = mesh
	n.material_override = material
	n.position = p
	parent.add_child(n)
	return n

func text3d(parent, text, p, color = Color("dce7e8"), scale_value = 0.02, billboard = false):
	var n = Label3D.new()
	n.text = text
	n.font = font
	n.font_size = 42
	n.pixel_size = scale_value
	n.modulate = color
	n.outline_size = 4
	n.outline_modulate = Color("172629")
	n.position = p
	n.no_depth_test = false
	n.shaded = false
	if billboard:
		n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(n)
	return n

func setup(buildings: Array):
	rng.seed = 13907
	font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "Arial"])
	mat("asphalt", Color("303c40"), 0.61)
	mat("curb", Color("7b8582"))
	mat("paving", Color("657371"))
	mat("line", Color("d6c995"))
	mat("white", Color("b6c5c3"))
	mat("glass", Color("233d49"), 0.24, 0.4)
	mat("glass_lit", Color("9c9780"), 0.3, 0.2, 0.3)
	mat("trim", Color("283a3d"), 0.65, 0.3)
	mat("roof", Color("475657"))
	mat("red", Color("a65445"))
	mat("green", Color("487b70"))
	mat("metal", Color("536362"), 0.42, 0.6)
	mat("floor", Color("a0a69a"))
	mat("interior", Color("b8b5a0"))
	mat("wood", Color("786347"))
	mat("blue", Color("457483"))
	mat("rubber", Color("202a2d"))
	mat("lamp", Color("ffd19a"), 0.5, 0.0, 1.2)
	_make_environment()
	_make_roads()
	for b in buildings:
		_make_building(b)

	_make_props()
	_make_surface_patches()
	preload("res://scripts/clinic_street.gd").build(self)
	_make_skyline()
	var ring_mesh = CylinderMesh.new()
	ring_mesh.top_radius = 1.1
	ring_mesh.bottom_radius = 1.1
	ring_mesh.height = 0.04
	selected_ring = MeshInstance3D.new()
	selected_ring.mesh = ring_mesh
	selected_ring.material_override = mat("target", Color("83d4c0"), 1.0, 0.0, 0.4)
	selected_ring.visible = false
	add_child(selected_ring)

func _make_environment():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("536a80")
	sky_material.sky_horizon_color = Color("a6b0b1")
	sky_material.ground_bottom_color = Color("343e42")
	sky_material.ground_horizon_color = Color("8d989a")
	sky.sky_material = sky_material
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("9daebd")
	e.ambient_light_energy = 0.36
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		e.ssao_enabled=true
		e.ssao_radius=0.8
		e.ssao_intensity=1.15
		e.ssao_light_affect=0.18
	e.fog_enabled = true
	e.fog_light_color = Color("3f5662")
	e.fog_density = 0.00055
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_color = Color("ffe4c5")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	sun.shadow_bias = 0.10
	sun.shadow_normal_bias = 1.35
	sun.light_angular_distance = 0.55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.23
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_fade_start = 0.88
	add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 135, 0)
	fill.light_color = Color("9abfd2")
	fill.light_energy = 0.11
	add_child(fill)

func update_view_lighting(close_view: bool):
	# Spend the same shadow atlas on nearby soldiers when the camera is low.
	# Overview needs the full district. No duplicate sun or shadow render pass.
	sun.directional_shadow_max_distance=55.0 if close_view else 180.0

func _make_roads():
	var ground = Node3D.new()
	ground.name="RoadSurface"
	add_child(ground)
	# Real asphalt texture and normal maps, on 6m modules with a coherent road grid.
	for x in range(-18, 121, 6):
		for z in range(-24, 115, 6):
			Assets.spawn(ground, "Street_Asphalt_6x6", Vector3(x, 0.14, z))
	for cx in [16.0, 48.0, 80.0]:
		for cz in [23.0, 65.0]:
			box(ground, Vector3(cx, -0.01, cz), Vector3(26, 0.24, 28), mats.curb)
			for xx in range(-12, 13, 3):
				for zz in range(-12, 13, 3):
					Assets.spawn(ground, "Sidewalk_NoCurb_3m", Vector3(cx + xx, 0.16, cz + zz))
	# Two traffic lanes, broken centre markings and clear gaps through intersections.
	var paint=ShaderMaterial.new();paint.shader=preload("res://assets/city/worn_road_paint.gdshader")
	var yellow = mat("road_yellow", Color("b8a360"), 1.0)
	for x in range(-12, 112, 4):
		if absf(x - 32) < 7 or absf(x - 64) < 7: continue
		for z in [43.85, 44.15]:
			box(ground, Vector3(x, -0.004, z), Vector3(2.2, 0.003, 0.075), yellow).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [32.0, 64.0]:
		for z in range(-8, 100, 4):
			if absf(z - 44) > 7:
				box(ground, Vector3(x, -0.004, z), Vector3(0.085, 0.003, 2.1), yellow).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for z in [36.5, 51.5]:
			for j in range(7):
				box(ground, Vector3(x - 2.7 + j * 0.9, -0.004, z), Vector3(0.48, 0.003, 2.0), paint).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sign_z = z - 1.7 if z < 44 else z + 1.7
			box(ground, Vector3(x + (1.6 if z < 44 else -1.6), -0.004, sign_z), Vector3(2.7, 0.003, 0.18), paint).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for xx in [x - 7.5, x + 7.5]:
			for j in range(9):
				box(ground, Vector3(xx, -0.004, 40.4 + j * 0.9), Vector3(2.0, 0.003, 0.48), paint).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in [Vector3(20,-0.004,46.5),Vector3(45,-0.004,41.5),Vector3(79,-0.004,46.5)]:
		Assets.fitted(ground, "Decal_ArrowStraight", p, Vector2(1.3,2.5), PI/2, false)
	# Parking bays stay at the curb; drainage and street hardware share the asphalt scale.
	for x in [27.5, 36.5, 59.5, 68.5]:
		for z in [18.0, 24.0, 65.0, 71.0]:
			for edge in [-2.5, 2.5]:
				box(ground, Vector3(x, 0.026, z + edge), Vector3(1.7,0.01,0.07), paint)
	for x in [32.0, 64.0]:
		for z in [12.0, 29.0, 60.0, 78.0]:
			Assets.fitted(ground,"Prop_ManholeCover",Vector3(x+1.2,0.03,z),Vector2(0.8,0.8),0,false)
			Assets.fitted(ground,"Prop_Drain",Vector3(x+3.0,0.04,z),Vector2(0.5,0.8),0,false)
	batched_instances+=Batcher.batch(ground)

func _wall_run(parent, length: float, side: float, axis: int, depth: float, level: int, style: String, entrance: bool, window_offsets: Array=[]):
	# Window centres line up with the actual firing positions at -6,-2,2,6 metres.
	var cursor = -length / 2
	var span=length/2-1.5
	var centers=window_offsets if not window_offsets.is_empty() else [-span,-span/3,span/3,span]
	var doorway=maxf(1.1,centers[2]-centers[1]-2.0)
	for window_index in range(centers.size()):
		var center=centers[window_index]
		var start = center - 1.0
		if start > cursor:
			_wall_piece(parent, "Brick_Plain_3" if style == "brick" else "Metal_Plain_3" if style == "metal" else "Trim_Plain_3", (cursor+start)/2, start-cursor, side, axis, depth)
		_wall_piece(parent, "Brick_Window_CurvedDouble" if style == "brick" else "Metal_FirstFloor_Window" if style == "metal" else "Trim_Window", center, 2.0, side, axis, depth)
		cursor = center + 1.0
		# Leave the middle bay open for the real front entrance on the ground floor.
		if entrance and level == 0 and window_index==1:
			cursor = centers[2]-1.0
	if cursor < length/2:
		_wall_piece(parent, "Brick_Plain_3" if style == "brick" else "Metal_Plain_3" if style == "metal" else "Trim_Plain_3", (cursor+length/2)/2, length/2-cursor, side, axis, depth)
	if entrance and level == 0:
		var position = Vector3(0, 0, side*depth/2) if axis == 0 else Vector3(side*depth/2,0,0)
		var angle = (0.0 if side > 0 else PI) if axis == 0 else (PI/2 if side > 0 else -PI/2)
		Assets.spawn(parent,"DoorFrame_Metal_Single",position,Vector3(doorway/2,1.13,1),angle)
		# Open leaves make the entrance readable and do not visually block the path.
		var leaf = Assets.spawn(parent,"Door_1",position+Vector3(-0.9,0,0),Vector3(0.6,1.05,1),angle+PI*0.42)
		return leaf
	return null

func _wall_piece(parent, model: String, offset: float, width: float, side: float, axis: int, depth: float):
	var pos = Vector3(offset,0,side*depth/2) if axis == 0 else Vector3(side*depth/2,0,offset)
	var angle = (0.0 if side > 0 else PI) if axis == 0 else (PI/2 if side > 0 else -PI/2)
	var original_width=4.0 if model in ["Brick_Window_CurvedDouble","Metal_Window"] else 2.0
	Assets.spawn(parent, model, pos, Vector3(width/original_width, 3.4/3, 1), angle)

func _make_building(b):
	var root = Node3D.new()
	root.position = Vector3(b.pos.x, 0.12, b.pos.y)
	add_child(root)
	building_roots[b.id] = root
	floor_shells[b.id] = []
	floors[b.id] = []
	var w: float = b.size.x
	var d: float = b.size.y
	var front: float = 1.0 if b.pos.y < 44 else -1.0
	var style = "brick" if b.id in ["apartments", "market"] else "metal" if b.id in ["warehouse", "power"] else "stone"
	for level in range(b.floors):
		var shell = Node3D.new()
		root.add_child(shell)
		shell.position.y = level * 3.4 + 0.35
		floor_shells[b.id].append(shell)
		var offsets=[]
		for i in range(4): offsets.append(b.slots[i].x-b.pos.x)
		for side in [-1.0,1.0]:
			var leaf = _wall_run(shell,w,side,0,d,level,style,side==front,offsets)
			if leaf != null:
				door_nodes[b.id] = leaf
				leaf.set_meta("closed_angle",leaf.rotation.y-PI*0.42)
			_wall_run(shell,d,side,1,w,level,style,false)
		var room = Node3D.new()
		root.add_child(room)
		room.position.y = level * 3.4 + 0.35
		floors[b.id].append(room)
		_make_room(room,b,level)
		batched_instances+=Batcher.batch(room)

	var roof = Node3D.new()
	root.add_child(roof)
	roof.position.y = b.floors*3.4+0.35
	roofs[b.id] = roof
	Assets.spawn(roof,"Roof_4x4",Vector3.ZERO,Vector3(w/4,1,d/4))
	for side in [-1.0,1.0]:
		box(roof,Vector3(0,0.38,side*d/2),Vector3(w+0.3,0.75,0.24),mats.trim)
		box(roof,Vector3(side*w/2,0.38,0),Vector3(0.24,0.75,d),mats.trim)
	for x in [-w*0.25,w*0.25]:
		Assets.fitted(roof,"Prop_ACUnit",Vector3(x,0.1,-d*0.2),Vector2(2.6,1.5),0,false)
		for j in range(3):
			box(roof,Vector3(x+j*0.25,0.14,d*0.18),Vector3(0.12,0.16,3.5),mats.metal)
	Details.storefront(self,b,floor_shells[b.id][0])
	# Opaque facades hide the furnished rooms. Keep only a cheap ground slab
	# for the doorway until inspection reveals the real interior visibility group.
	closed_floors[b.id]=box(root,Vector3(0,0.30,0),Vector3(w-0.2,0.10,d-0.2),mats.floor)
	for room in floors[b.id]:room.visible=false
	for level in range(1,b.floors):_prepare_group(b.id+"/"+str(level),floor_shells[b.id][level])
	_prepare_group(b.id+"/0",floor_shells[b.id][0])
	_prepare_group(b.id+"/roof",roof)

func _make_room(room, b, level: int):
	var w: float = b.size.x
	var d: float = b.size.y
	var layout = City.floor_layout(b,level)
	# Slabs have a genuine stair opening, including the intermediate floors.
	var floor_mat = mat("room_floor_"+b.id,Color("aaa89a") if b.id=="clinic" else Color("857c68") if b.id=="apartments" else Color("787f7e"))
	if level == 0:
		box(room,Vector3(0,-0.05,0),Vector3(w-0.2,0.1,d-0.2),floor_mat)
	else:
		var hole: Rect2 = layout.stair_void
		hole.position-=b.pos
		box(room,Vector3((-w/2+hole.position.x)/2,-0.05,0),Vector3(w/2+hole.position.x,0.1,d-0.2),floor_mat)
		box(room,Vector3((hole.end.x+w/2)/2,-0.05,0),Vector3(w/2-hole.end.x,0.1,d-0.2),floor_mat)
		for side in [-1.0,1.0]:
			box(room,Vector3(hole.get_center().x,-0.05,side*(d/4+1.35)),Vector3(hole.size.x,0.1,d/2-2.7),floor_mat)
	for xx in range(-int(w/2)+1,int(w/2)):
		if level==0 or xx<2.5 or xx>4.3:
			box(room,Vector3(xx,0.008,0),Vector3(0.012,0.008,d-0.3),mats.curb)
	for zz in range(-int(d/2)+1,int(d/2)):
		if level==0 or absf(zz)>2.7:
			box(room,Vector3(0,0.009,zz),Vector3(w-0.3,0.008,0.012),mats.curb)
	for side in [-1.0,1.0]:
		box(room,Vector3(side*(w/2-0.15),0.4,0),Vector3(0.26,0.8,d),mats.interior)
		for sx in [-1.0,1.0]:
			box(room,Vector3(sx*(w/4+0.5),0.4,side*(d/2-0.15)),Vector3(w/2-1.0,0.8,0.26),mats.interior)
	for wall in layout.walls:
		var center = wall.get_center()-b.pos
		box(room,Vector3(center.x,0.52,center.y),Vector3(wall.size.x,1.04,wall.size.y),mats.interior)
		box(room,Vector3(center.x,1.06,center.y),Vector3(wall.size.x+0.04,0.06,wall.size.y+0.04),mats.white)
	Details.floor_finish(self,room,b,layout)
	for item in layout.furniture:
		_furnish(room,b,item)
		Details.clutter(self,room,b,item)
		if item.action!="":
			var drawer=Node3D.new()
			room.add_child(drawer)
			drawer.position=Vector3(item.pos.x-b.pos.x,minf(item.height,0.85),item.pos.y-b.pos.y+item.size.y*0.45)
			drawer.set_meta("rest",drawer.position)
			# Keep the moving drawer outside static geometry batching.
			var face=box(drawer,Vector3.ZERO,Vector3(minf(item.size.x*0.65,0.75),0.13,0.05),mats.wood)
			box(face,Vector3(0,0,0.035),Vector3(0.18,0.028,0.03),mats.metal)
			object_nodes[item.id]=drawer
	if level < b.floors-1:
		for i in range(20):
			var step_y = (i+1)*3.4/20
			box(room,Vector3(3.4,step_y-0.09,-3+(i+0.5)*6.0/20),Vector3(1.8,0.18,0.31),mats.curb)
			if i%3==0:
				for side in [-1.0,1.0]:
					cylinder(room,Vector3(3.4+side*0.86,step_y+0.45,-3+(i+0.5)*0.3),0.025,0.9,mats.metal)
		for side in [-1.0,1.0]:
			var rail=box(room,Vector3(3.4+side*0.86,2.2,0),Vector3(0.06,0.06,6.9),mats.metal)
			rail.rotation.x=-atan2(3.4,6.0)
		text3d(room,"↑ %dF"%(level+2),Vector3(3.4,0.02,-4),Color("c5b888"),0.011).rotation.x=-PI/2

func _furnish(room,b,item):
	if Details.furniture(self,room,b,item):return
	var p: Vector2 = item.pos-b.pos
	var at = Vector3(p.x,0,p.y)
	var size: Vector2 = item.size
	match item.kind:
		"bed":
			Assets.fitted(room,"Bed_Single",at+Vector3(-size.x*0.1,0,0),Vector2(size.x*0.72,size.y*0.95),0,true,0.85)
			# Bedside equipment stays inside the navigation obstacle footprint.
			Assets.fitted(room,"NightStand_1",at+Vector3(size.x*0.36,0,size.y*0.28),Vector2(size.x*0.2,minf(0.5,size.y*0.25)))
			if b.id == "clinic":
				cylinder(room,at+Vector3(-size.x*0.42,0.95,-size.y*0.3),0.025,1.9,mats.metal)
				box(room,at+Vector3(-size.x*0.42+0.08,1.6,-size.y*0.3),Vector3(0.13,0.3,0.08),mats.white)
		"sofa":
			box(room,at+Vector3(0,0.015,0),Vector3(size.x*1.05,0.02,size.y*1.2),mat("carpet",Color("535e65")))
			Assets.fitted(room,"Couch_Medium1",at,size*0.94,0,true,0.95)
		"kitchen":
			# Tall cabinets sit on a physical service partition, so the cutaway
			# leaves a supported kitchen unit rather than cabinets floating in air.
			box(room,at+Vector3(size.x*0.16,1.65,-size.y*0.43),Vector3(size.x*0.54,1.45,0.10),mats.interior)
			Assets.fitted(room,"Kitchen_Fridge",at+Vector3(-size.x*0.3,0,0),Vector2(size.x*0.35,size.y*0.8),0,true,1.9)
			Assets.fitted(room,"Kitchen_Sink",at+Vector3(size.x*0.16,0,-size.y*0.15),Vector2(size.x*0.5,size.y*0.55),0,true,0.95)
			Assets.fitted(room,"Kitchen_Cabinet1",at+Vector3(size.x*0.16,1.7,-size.y*0.28),Vector2(size.x*0.5,size.y*0.3),0,true,0.65)
		"bathroom":
			Assets.fitted(room,"Bathroom_Toilet",at+Vector3(-size.x*0.25,0,0),Vector2(size.x*0.4,size.y*0.8),0,true,0.8)
			Assets.fitted(room,"Bathroom_Sink",at+Vector3(size.x*0.26,0,-size.y*0.2),Vector2(size.x*0.4,size.y*0.6),0,true,0.95)
		"cabinet":
			Assets.fitted(room,"Bookshelf" if b.id in ["police","apartments"] else "Shelf_Large",at,Vector2(size.y,size.x)*0.95,PI/2,true,2.1)
		"counter":
			Assets.fitted(room,"Kitchen_2Drawers",at,size*0.94,0,true,0.92)
			for i in range(4):
				box(room,at+Vector3((-0.3+i*0.2)*size.x,minf(1.12,size.x*0.4),0),Vector3(size.x*0.13,0.18,minf(0.4,size.y*0.4)),mats.wood if i%2 else mats.green)
		"shelf":
			Assets.fitted(room,"Shelf_Large",at,size*0.95,0,true,1.9)
			for i in range(5):
				box(room,at+Vector3((-0.38+i*0.19)*size.x,0.4,0),Vector3(size.x*0.16,0.32,minf(0.58,size.y*0.7)),mats.wood)
		"generator":
			Assets.fitted(room,"Prop_ACUnit",at,size*0.95,0,false)
			box(room,at+Vector3(0,1.5,0.78),Vector3(0.65,0.35,0.1),mats.trim)
			for i in range(3): box(room,at+Vector3(-0.2+i*0.2,1.5,0.85),Vector3(0.06,0.06,0.025),mats.lamp)
		_:
			# A desk, chair, monitor, files and lamp form one blocked furniture cluster.
			box(room,at+Vector3(0,0.78,-size.y*0.12),Vector3(size.x*0.9,0.12,size.y*0.58),mats.wood)
			for side in [-1,1]: box(room,at+Vector3(side*size.x*0.39,0.37,-size.y*0.12),Vector3(0.08,0.74,size.y*0.5),mats.metal)
			Assets.fitted(room,"Chair_2",at+Vector3(0,0,size.y*0.3),Vector2(minf(0.7,size.x*0.6),size.y*0.35))
			var monitor=minf(0.85,size.x*0.42)
			box(room,at+Vector3(0,1.18,-size.y*0.15),Vector3(monitor,0.58,0.06),mats.trim)
			box(room,at+Vector3(0,1.18,-size.y*0.15+0.04),Vector3(monitor*0.88,0.48,0.02),mats.glass)
			Assets.fitted(room,"Light_Desk",at+Vector3(size.x*0.32,0.84,-size.y*0.17),Vector2(size.x*0.14,minf(0.32,size.y*0.25)))
			box(room,at+Vector3(-size.x*0.3,0.87,-size.y*0.09),Vector3(size.x*0.15,0.05,size.y*0.28),mats.white)


func _car(p: Vector3, color: Color, angle = 0.0, ambulance = false):
	if not ambulance:
		return Assets.fitted(self,"Debris_BrokenCar",p,Vector2(1.9,4.2),angle,false)
	var car = Node3D.new()
	add_child(car)
	car.position = p
	car.rotation.y = angle
	var paint = mat("car_" + color.to_html(), color, 0.35, 0.4)
	box(car, Vector3(0, 0.72, 0), Vector3(1.9, 0.6, 4.2 if not ambulance else 5), paint)
	box(car, Vector3(0, 1.25, -0.3), Vector3(1.75, 0.75, 2.2 if not ambulance else 3.8), paint)
	box(car, Vector3(0, 1.34, 0.83), Vector3(1.58, 0.54, 0.04), mats.glass)
	for s in [-1, 1]:
		box(car, Vector3(s * 0.89, 1.31, -0.3), Vector3(0.03, 0.55, 1.85), mats.glass)
		box(car, Vector3(s * 0.57, 0.83, 2.12), Vector3(0.45, 0.17, 0.06), mats.lamp)
		box(car, Vector3(s * 0.57, 0.83, -2.12), Vector3(0.45, 0.17, 0.06), mats.red)
		for z in [-1.3, 1.3]:
			var wheel = cylinder(car, Vector3(s * 0.94, 0.43, z), 0.42, 0.22, mats.rubber)
			wheel.rotation_degrees.z = 90
	box(car, Vector3(0, 0.5, 2.15), Vector3(1.9, 0.17, 0.13), mats.metal)
	if ambulance:
		box(car, Vector3(0, 1.74, 0.8), Vector3(1.3, 0.2, 0.32), mats.red)
		box(car, Vector3(0, 1.66, -0.6), Vector3(0.36, 0.06, 1.2), mats.red)
		box(car, Vector3(0, 1.68, -0.6), Vector3(1.2, 0.06, 0.36), mats.red)
	return car

func _tree(p):
	Trees.spawn(self,p,tree_index)
	tree_index+=1
	box(self,p+Vector3(0,0.02,0),Vector3(2.4,0.025,2.4),Surfaces.get_surface("bark_brown_02",1.1,Color("79715c")))
	for side in [-1,1]:
		box(self,p+Vector3(side*1.23,.09,0),Vector3(.10,.18,2.55),mats.curb)
		box(self,p+Vector3(0,.09,side*1.23),Vector3(2.55,.18,.10),mats.curb)

func _make_props():
	for x in [4.0, 28.0, 36.0, 60.0, 68.0, 92.0]:
		for z in [38.0, 50.0]:
			cylinder(self, Vector3(x, 3.3, z), 0.075, 6.6, mats.metal)
			box(self, Vector3(x, 6.5, z + (-0.65 if z < 44 else 0.65)), Vector3(0.11, 0.11, 1.4), mats.metal)
			box(self, Vector3(x, 6.46, z + (-1.3 if z < 44 else 1.3)), Vector3(0.5, 0.14, 0.7), mats.lamp)
	for p in [Vector3(4, 0, 10),Vector3(27, 0, 12),Vector3(36, 0, 9),Vector3(59, 0, 9),Vector3(70, 0, 10),Vector3(91, 0, 11),Vector3(4, 0, 79),Vector3(28, 0, 79),Vector3(37, 0, 79),Vector3(59, 0, 79),Vector3(69, 0, 79),Vector3(92, 0, 79)]:
		_tree(p)
	var cars=City.street_obstacles()
	for i in range(cars.size()-1):
		var car=cars[i]
		_car(Vector3(car.pos.x,0.14 if i==6 else 0,car.pos.y),Color("a8a99b"),PI/2 if car.size.x>car.size.y else 0,i==6)
	Details.food_cart(self)
	# Barricades and supply pallets are readable street props outside navigation lanes.
	for x in [8, 12, 20, 24, 72, 76, 84, 88]:
		box(self, Vector3(x, 0.55, 37.4), Vector3(2.5, 1.0, 0.65), mats.curb)
		for k in range(4):
			var stripe = box(self, Vector3(x - 1 + k * 0.65, 0.56, 37.75), Vector3(0.3, 0.9, 0.025), mats.line)
			stripe.rotation_degrees.z = -20
	for p in [Vector3(58,0,56),Vector3(39,0,55),Vector3(40,0,35),Vector3(71,0,35)]:
		box(self, p + Vector3(0, 0.15, 0), Vector3(2.5, 0.3, 1.8), mats.wood)
		for i in range(3):
			box(self, p + Vector3((i % 2) * 1.0 - 0.5, 0.65 + (i / 2) * 0.8, 0), Vector3(0.95, 0.8, 1.4), mats.green)
	# Bus stop: steel frame, glass panels and illuminated route board.
	for x in [6, 12]:
		box(self, Vector3(x, 1.7, 51), Vector3(0.1, 3.4, 0.1), mats.metal)
	box(self, Vector3(9, 3.4, 51), Vector3(6.3, 0.18, 2.3), mats.metal)
	box(self, Vector3(9, 1.9, 52), Vector3(6, 2.6, 0.08), mats.glass)
	box(self, Vector3(9, 0.8, 51.6), Vector3(4.5, 0.15, 0.7), mats.wood)
	text3d(self, "RIVERPORT  07", Vector3(9, 3.0, 49.8), Color("b3d3cd"), 0.012).rotation_degrees.y = 180
	# Exterior cargo generators use the same machinery as the power building.
	box(self, Vector3(87, 1, 51), Vector3(4, 1.8, 2.3), mats.green)
	for x in range(85, 89):
		box(self, Vector3(x, 1.2, 52.17), Vector3(0.08, 1.2, 0.05), mats.trim)
	for p in [Vector3(31, 0, 3), Vector3(63, 0, 85)]:
		text3d(self, "感染区 / RESTRICTED", p + Vector3(0, 0.08, 0), Color("bd8065"), 0.024).rotation_degrees.x = -90

	for p in [Vector3(5,0.16,36),Vector3(25,0.16,36),Vector3(71,0.16,51),Vector3(90,0.16,51)]:
		Assets.fitted(self,"TrashContainer",p,Vector2(1.5,0.9),PI/2,false)
		Assets.fitted(self,"Debris_Papers_1",p+Vector3(0.6,0.01,1.2),Vector2(1.6,1.4),0,false)
	for p in [Vector3(7,0.04,39),Vector3(23,0.04,39),Vector3(73,0.04,49)]:
		Assets.fitted(self,"TrafficCone",p,Vector2(0.38,0.38),0,false)

func _make_skyline():
	# Authored buildings make the playable district feel part of a larger city.
	var skyline=Node3D.new()
	skyline.name="DistantCity"
	add_child(skyline)
	for i in range(14):
		var x = -15+(i%7)*22
		var z = -17.0 if i<7 else 109.0
		var name = ["Building_Small_1","Building_Medium_2_001","Building_Large_2"][i%3]
		Assets.fitted(skyline,name,Vector3(x,0.1,z),Vector2(18,21),0 if i<7 else PI,false)
	batched_instances+=Batcher.batch(skyline)

func _make_surface_patches():
	var wet=mat("puddle",Color(0.17,0.23,0.26,0.78),0.13,0.3)
	wet.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.cull_mode=BaseMaterial3D.CULL_DISABLED
	var gravel=mat("rubble",Color("706b60"),0.97)
	for patch in City.surface_patches():
		var center=Vector3(patch.pos.x,0.042,patch.pos.y)
		if patch.kind=="puddle":
			var surface=SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(24):
				var a=TAU*i/24.0
				var b=TAU*(i+1)/24.0
				for point in [Vector3.ZERO,Vector3(sin(a)*patch.size.x*0.48,0,cos(a)*patch.size.y*0.48)*(0.88+0.1*sin(a*7)),Vector3(sin(b)*patch.size.x*0.48,0,cos(b)*patch.size.y*0.48)*(0.88+0.1*sin(b*7))]:
					surface.set_normal(Vector3.UP)
					surface.add_vertex(point)
			var mesh=MeshInstance3D.new()
			mesh.mesh=surface.commit()
			mesh.material_override=wet
			mesh.position=center
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)
		else:
			for i in range(34):
				var stone=box(self,center+Vector3(rng.randf_range(-patch.size.x/2,patch.size.x/2),0.04,rng.randf_range(-patch.size.y/2,patch.size.y/2)),Vector3(rng.randf_range(0.07,0.3),rng.randf_range(0.04,0.18),rng.randf_range(0.08,0.26)),gravel)
				stone.rotation=Vector3(rng.randf_range(-0.2,0.2),rng.randf_range(0,TAU),rng.randf_range(-0.3,0.3))

func _prepare_group(key: String,node: Node3D):
	cutaway_groups[key] = node
	roof_opacity[key] = 1.0
	var copies = {}
	var records = []
	_duplicate_materials(node,copies,records)
	roof_materials[key] = records
	batched_instances+=Batcher.batch(node)

func _duplicate_materials(node: Node,copies: Dictionary,records: Array):
	if node is MeshInstance3D:
		for i in range(node.mesh.get_surface_count()):
			var original = node.get_active_material(i)
			if original is StandardMaterial3D:
				if not copies.has(original):
					var copy = original.duplicate()
					copies[original] = copy
					records.append({"material":copy,"alpha":copy.albedo_color.a,"mode":copy.transparency})
				node.set_surface_override_material(i,copies[original])
		node.material_override = null
	for child in node.get_children(): _duplicate_materials(child,copies,records)

func _set_roof_opacity(value: float,key: String):
	roof_opacity[key] = value
	cutaway_groups[key].visible = value>0.002
	for record in roof_materials[key]:
		record.material.transparency = record.mode if value>=0.999 else BaseMaterial3D.TRANSPARENCY_ALPHA
		record.material.albedo_color.a = record.alpha*value

func inspect(building_id: String,enabled: bool,floor_index: int=0):
	var next_id = building_id if enabled else ""
	if next_id==inspected_id and inspected_floor==floor_index: return
	inspected_id=next_id
	inspected_floor=floor_index
	for key in cutaway_groups:
		var fields=key.split("/")
		var hide = fields[0]==next_id and (fields[1]=="roof" or int(fields[1])>=floor_index)
		var target=0.0 if hide else 1.0
		if roof_tweens.has(key) and roof_tweens[key].is_valid():roof_tweens[key].kill()
		if not is_equal_approx(roof_opacity[key],target):
			var tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			roof_tweens[key]=tween
			tween.tween_method(_set_roof_opacity.bind(key),roof_opacity[key],target,0.3)
	for id in floors:
		closed_floors[id].visible=id!=next_id
		for level in range(floors[id].size()):
			floors[id][level].visible = id==next_id and level<=floor_index

func mark_target(p: Vector2,height: float=0.17):
	selected_ring.position = Vector3(p.x, height, p.y)
	selected_ring.visible = true
	selected_ring.scale = Vector3.ONE
	var tween = create_tween()
	tween.tween_property(selected_ring, "scale", Vector3.ONE * 0.3, 0.65)
	tween.tween_callback(func(): selected_ring.visible = false)

func update_activity(sim,dt):
	for b in sim.buildings:
		if not door_nodes.has(b.id) or not is_instance_valid(door_nodes[b.id]):continue
		var leaf=door_nodes[b.id]
		var open=false
		for squad in sim.squads:
			for member in squad.members:
				if member.hp>0 and member.elevation<0.7 and member.pos.distance_to(b.door)<4.0:open=true
		var desired=float(leaf.get_meta("closed_angle"))+(PI*0.44 if open else 0.0)
		leaf.rotation.y=lerp_angle(leaf.rotation.y,desired,minf(1,dt*6))
		leaf.rotation.z=lerpf(leaf.rotation.z,PI*0.48 if b.breached else 0.0,minf(1,dt*4))
	for id in object_nodes:
		var drawer=object_nodes[id]
		if not is_instance_valid(drawer):continue
		var working=false
		for squad in sim.squads:
			if squad.get("object_id","")==id and squad.action_timer>0:working=true
		var rest:Vector3=drawer.get_meta("rest")
		drawer.position=drawer.position.lerp(rest+Vector3(0,0,0.22 if working or sim.searched.get(id,false) else 0),minf(1,dt*5))
