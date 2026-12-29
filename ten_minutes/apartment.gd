extends Node3D

# A continuous, human-scale apartment. Built meshes and camera/visibility colliders share dimensions.
const INK := "#323d3a"
const WALNUT := "#694232"
const WOOD := "#a76843"
const OAK := "#d4955a"
const PAPER := "#ffe4b4"
const GREEN := "#386b60"
const JADE := "#689688"
const RED := "#ad4138"
const BRASS := "#dca75a"
const CREAM := "#d9d5c0"
const WALL_Z := -4.52
const PERSON_RADIUS := 0.21
const ROOM_HEIGHT := 2.94
const DOOR_HEIGHT := 2.18

var _materials: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _footprints: Array[Rect2] = []
var _camera_prop: Node3D
var _shoe_pair: Node3D
var _extra_bowls: Node3D
var _font: Font
var _solid: StaticBody3D
var _textures: Dictionary = {}
const ART := "res://assets/home/"

func _ready() -> void:
	var heiti := FontFile.new()
	var path := "/System/Library/Fonts/STHeiti Medium.ttc"
	if FileAccess.file_exists(path) and heiti.load_dynamic_font(path) == OK:
		_font = heiti
	else:
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["Noto Sans CJK SC","PingFang SC","Microsoft YaHei"])
		_font = system
	_solid = StaticBody3D.new()
	_solid.name = "ArchitectureAndFurniture"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	_lighting()
	_floor_and_shell()
	_bedroom()
	_living()
	_kitchen()
	_entry()

func walk_allowed(pos: Vector2) -> bool:
	if pos.x < -6.27 or pos.x > 6.30 or pos.y < -4.23 or pos.y > 4.25:
		return false
	for obstacle in _footprints:
		if obstacle.has_point(pos):
			return false
	return true

func set_camera_taken(value: bool) -> void:
	if is_instance_valid(_camera_prop):
		_camera_prop.visible = not value

func set_shoes_on(value: bool) -> void:
	if is_instance_valid(_shoe_pair):
		_shoe_pair.visible = not value

func set_table_ready(value: bool) -> void:
	if is_instance_valid(_extra_bowls):
		_extra_bowls.visible = value

func _collider(pos: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	_solid.add_child(collision)
	collision.position = pos

func _block(x: float, z: float, width: float, depth: float, height: float) -> void:
	_footprints.append(Rect2(x-width/2.0, z-depth/2.0, width, depth).grow(PERSON_RADIUS))
	_collider(Vector3(x, height*0.5, z), Vector3(width, height, depth))

func _mat(tint: String, glow := false) -> StandardMaterial3D:
	var key := tint + ("lit" if glow else "")
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.roughness = 0.88
		if glow:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = m
	return _materials[key]

func _shape(mesh: Mesh, pos: Vector3, tint: String, parent: Node3D, glow := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _mat(tint, glow)
	if glow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(n)
	n.position = pos
	return n

func _box(pos: Vector3, size: Vector3, tint: String, parent: Node3D = null, glow := false) -> MeshInstance3D:
	if not _mesh_cache.has(size):
		var m := BoxMesh.new()
		m.size = size
		_mesh_cache[size] = m
	var inst := _shape(_mesh_cache[size], pos, tint, parent, glow)
	if not glow and tint in [WOOD,OAK,WALNUT,"#9e6348","#ae7352","#aa7050"]:
		var grain := "#ffe7c4" if tint==OAK else ("#c4ad97" if tint==WALNUT else "#e7d3b8")
		inst.material_override = _pbr("wood",grain,Vector3(0.62,1.9,1.25))
	return inst

func _cyl(pos: Vector3, rt: float, rb: float, h: float, tint: String, parent: Node3D = null, sides := 12, glow := false) -> MeshInstance3D:
	var key := Vector4(rt, rb, h, sides)
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = rt
		m.bottom_radius = rb
		m.height = h
		m.radial_segments = sides
		m.rings = 1
		_mesh_cache[key] = m
	return _shape(_mesh_cache[key], pos, tint, parent, glow)

func _oval(pos: Vector3, size: Vector3, tint: String, parent: Node3D = null) -> MeshInstance3D:
	if not _mesh_cache.has("oval"):
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 12
		m.rings = 6
		_mesh_cache["oval"] = m
	var n := _shape(_mesh_cache["oval"], pos, tint, parent)
	n.scale = size
	return n

func _group(pos: Vector3, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	(parent if parent != null else self).add_child(n)
	n.position = pos
	return n

func _word(value: String, pos: Vector3, height: float, color: String, parent: Node3D = null) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font = _font
	label.font_size = 72
	label.pixel_size = height / 72.0
	label.modulate = Color(color)
	label.outline_size = 0
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	(parent if parent != null else self).add_child(label)
	label.position = pos
	return label

func _lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#454f5a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c3cbd5")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.65
		env.ssao_intensity = 1.45
		env.ssao_power = 1.3
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	# Blue hour reaches the bed; the warmer pools are attached to the lights that create them.
	_spot(Vector3(-4.52,2.0,-4.18),Vector3(-5.17,0.64,0.7),"#bddfff",4.8,7.5,60.0,true)
	_spot(Vector3(2.75,1.98,-4.18),Vector3(3.05,0.75,-1.65),"#bedbff",2.4,4.1,50.0,false)
	_spot(Vector3(-4.39,1.50,-3.04),Vector3(-5.05,0.85,-2.73),"#ffd8a3",1.15,2.8,47.0,true)
	_light(Vector3(-4.65,2.25,0.65),"#cedaeb",0.62,5.0,false)
	_light(Vector3(-0.05,2.69,0.02),"#ffdaaa",2.05,6.25,true)
	_light(Vector3(4.11,2.63,-3.00),"#ffe3b7",1.85,4.3,true)
	_light(Vector3(5.31,2.60,2.84),"#f8d5ab",1.10,4.2,false)
	_light(Vector3(-0.56,1.26,-3.27),"#a3c5e3",0.48,2.4,false)

func _light(p: Vector3,tint: String,energy: float,reach: float,shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(tint)
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.38
	light.shadow_enabled = shadows
	light.light_size = 0.10
	light.shadow_bias = 0.035
	add_child(light)
	light.position = p

func _spot(pos: Vector3, aim: Vector3, tint: String, energy: float, reach: float, spread: float, shadows: bool) -> void:
	var light := SpotLight3D.new()
	light.light_color = Color(tint)
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = spread
	light.spot_angle_attenuation = 0.45
	light.spot_attenuation = 0.9
	light.shadow_enabled = shadows
	light.light_size = 0.18
	light.shadow_bias = 0.035
	add_child(light)
	light.position = pos
	light.look_at(aim)

func _floor_and_shell() -> void:
	_collider(Vector3(0,-0.09,0),Vector3(13.14,0.18,9.14))
	var floorboards := _box(Vector3(0,-0.026,0),Vector3(13.06,0.056,9.06),"#ffffff")
	floorboards.material_override = _pbr("floor","#ffffff",Vector3(3.9,2.7,1),false)
	_wall(Vector3(0,ROOM_HEIGHT/2,WALL_Z),Vector3(13.14,ROOM_HEIGHT,0.15),"#e8c99f")
	_box(Vector3(0,2.95,WALL_Z), Vector3(13.23,0.14,0.23), WALNUT)
	_box(Vector3(-4.51,0.52,WALL_Z+0.09), Vector3(3.96,1.01,0.06), "#77968d")
	_box(Vector3(-0.28,0.52,WALL_Z+0.09), Vector3(4.5,1.01,0.06), "#87a397")
	_box(Vector3(-2.2,1.05,WALL_Z+0.12), Vector3(8.6,0.07,0.10), "#526f62")
	_box(Vector3(0,0.12,WALL_Z+0.14), Vector3(13.0,0.16,0.09), WALNUT)
	# The three exterior walls and ceiling keep every player camera angle inside the home.
	_wall(Vector3(-6.51,ROOM_HEIGHT/2,0),Vector3(0.14,ROOM_HEIGHT,9.12),"#d9c8aa")
	_wall(Vector3(6.51,ROOM_HEIGHT/2,0),Vector3(0.14,ROOM_HEIGHT,9.12),"#ddc8a7")
	_wall(Vector3(0,ROOM_HEIGHT/2,4.52),Vector3(13.14,ROOM_HEIGHT,0.15),"#e6d1af")
	var ceiling := _box(Vector3(0,ROOM_HEIGHT+0.075,0),Vector3(13.18,0.15,9.18),"#e8dec6")
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_collider(ceiling.position,Vector3(13.18,0.15,9.18))
	_trim(Vector3(-6.424,0.47,0),Vector3(0.022,0.94,9.04),"#8a9d8b")
	_trim(Vector3(6.424,0.47,0),Vector3(0.022,0.94,9.04),"#a8ac91")
	_trim(Vector3(0,0.47,4.431),Vector3(13.0,0.94,0.025),"#a7af98")
	for side in [-1,1]:
		_trim(Vector3(side*6.398,0.96,0),Vector3(0.06,0.065,9.04),"#647b68")
		_trim(Vector3(side*6.397,0.09,0),Vector3(0.08,0.17,9.04),WALNUT)
		_trim(Vector3(side*6.406,2.83,0),Vector3(0.072,0.10,9.04),"#c2b697")
	for z_edge in [-4.407,4.411]:
		_trim(Vector3(0,2.83,z_edge),Vector3(13.0,0.10,0.075),"#c2b697")
	_trim(Vector3(0,0.96,4.407),Vector3(13.0,0.065,0.053),"#758474")
	_trim(Vector3(0,0.09,4.395),Vector3(13.0,0.17,0.08),WALNUT)
	_interior_walls()
	_wall_details()
	_rug(Vector3(-0.28,0.018,0.11), Vector2(3.27,1.58), "#8b5050", "#d5a274")
	_rug(Vector3(-4.66,0.018,2.84), Vector2(2.02,1.14), "#6c8e7c", "#cbbe91")

func _texture(filename: String) -> Texture2D:
	if not _textures.has(filename):
		_textures[filename] = load(filename if filename.begins_with("res://") else ART+filename)
	return _textures[filename]

func _pbr(kind: String, tint: String, tiling: Vector3, world_uv: bool = true) -> StandardMaterial3D:
	var key := "%s:%s:%s:%s" % [kind,tint,tiling,world_uv]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.albedo_texture = _texture(kind+"_color.jpg")
		m.normal_enabled = true
		m.normal_texture = _texture(kind+"_normal.jpg")
		m.normal_scale = 0.19 if kind == "plaster" else 0.54
		m.roughness_texture = _texture(kind+"_rough.jpg")
		m.roughness = 0.97
		m.metallic_specular = 0.30 if kind == "floor" else 0.40
		m.uv1_triplanar = world_uv
		m.uv1_world_triplanar = world_uv
		m.uv1_scale = tiling
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = m
	return _materials[key]

func _finish(tint: String, _kind: String) -> StandardMaterial3D:
	var neutral := Color(tint).lerp(Color("#ffffff"),0.68)
	return _pbr("plaster","#"+neutral.to_html(false),Vector3.ONE*0.63)

func _model(asset: String, position_in_room: Vector3, extent: Vector3, yaw := 0.0, only: String = "") -> Node3D:
	var anchor := _group(position_in_room)
	var packed := load(ART+asset+".glb") as PackedScene
	var item := packed.instantiate() as Node3D
	anchor.add_child(item)
	var bounds := AABB()
	var initialized := false
	for mesh: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		if not only.is_empty() and not str(mesh.name).contains(only):
			mesh.visible = false
			continue
		var local := anchor.global_transform.affine_inverse()*mesh.global_transform
		var part := local*mesh.get_aabb()
		bounds = bounds.merge(part) if initialized else part
		initialized = true
	if initialized:
		var fit := extent / bounds.size
		item.scale = fit
		item.position = Vector3(-bounds.get_center().x,-bounds.position.y,-bounds.get_center().z)*fit
	anchor.rotation.y = yaw
	return anchor

func _print(filename: String, p: Vector3, dims: Vector2, parent: Node3D = null, glow := false) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = dims
	var mesh := _shape(quad,p,PAPER,parent,glow)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _texture(filename)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.85
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	return mesh

func _trim(pos: Vector3, size: Vector3, tint: String) -> void:
	var band := _box(pos,size,tint)
	if size.y > 0.4 and size.x+size.z > 2.0:
		band.material_override = _pbr("plaster","#"+Color(tint).lerp(Color("#bdc1b4"),0.40).to_html(false),Vector3.ONE*0.67)

func _wall(pos: Vector3, size: Vector3, tint: String) -> void:
	var mesh := _box(pos,size,tint)
	mesh.material_override = _finish(tint,"plaster")
	_collider(pos,size)
	if pos.y-size.y/2.0 < 0.35:
		_footprints.append(Rect2(pos.x-size.x/2,pos.z-size.z/2,size.x,size.z).grow(PERSON_RADIUS))

func _interior_walls() -> void:
	# Bedroom door and frame have an actual unobstructed 1.7 m opening.
	for section in [Vector2(-4.50,0.05),Vector2(1.75,4.50)]:
		var center: float = (section.x+section.y)/2.0
		var length: float = section.y-section.x
		_wall(Vector3(-2.5,ROOM_HEIGHT/2,center),Vector3(0.17,ROOM_HEIGHT,length),"#e4d4b7")
		_trim(Vector3(-2.5,0.47,center),Vector3(0.19,0.94,length),"#96a48d")
		_trim(Vector3(-2.5,0.96,center),Vector3(0.21,0.062,length),"#657d69")
		_trim(Vector3(-2.5,0.085,center),Vector3(0.22,0.16,length),WALNUT)
	_wall(Vector3(-2.5,(ROOM_HEIGHT+DOOR_HEIGHT)/2,0.9),Vector3(0.17,ROOM_HEIGHT-DOOR_HEIGHT,1.70),"#e0cfae")
	for jamb_z in [0.05,1.75]:
		_wall(Vector3(-2.5,1.10,jamb_z),Vector3(0.235,2.20,0.077),WOOD)
	_wall(Vector3(-2.5,DOOR_HEIGHT,0.9),Vector3(0.235,0.082,1.78),WOOD)
	_trim(Vector3(-2.5,0.019,0.9),Vector3(0.22,0.018,1.63),OAK)
	# Kitchen is enclosed on its west and south sides. A serving hatch overlooks the dining table.
	const DIVIDER_Z := -1.67
	_wall(Vector3(1.78,ROOM_HEIGHT/2,-3.085),Vector3(0.14,ROOM_HEIGHT,2.83),"#e5d7b6")
	_wall(Vector3(1.98,ROOM_HEIGHT/2,DIVIDER_Z),Vector3(0.53,ROOM_HEIGHT,0.15),"#ddd0ad")
	_wall(Vector3(3.25,ROOM_HEIGHT/2,DIVIDER_Z),Vector3(0.36,ROOM_HEIGHT,0.15),"#ddd0ad")
	_wall(Vector3(2.66,0.60,DIVIDER_Z),Vector3(0.83,1.20,0.15),"#ddd0ad")
	_wall(Vector3(2.66,2.57,DIVIDER_Z),Vector3(0.83,0.74,0.15),"#ddd0ad")
	_trim(Vector3(2.66,1.205,DIVIDER_Z),Vector3(0.94,0.075,0.28),OAK)
	_trim(Vector3(2.66,2.18,DIVIDER_Z),Vector3(0.91,0.066,0.21),WOOD)
	_wall(Vector3(5.91,ROOM_HEIGHT/2,DIVIDER_Z),Vector3(1.20,ROOM_HEIGHT,0.15),"#ddd0ad")
	_wall(Vector3(4.37,(ROOM_HEIGHT+DOOR_HEIGHT)/2,DIVIDER_Z),Vector3(1.88,ROOM_HEIGHT-DOOR_HEIGHT,0.15),"#ddd0ad")
	for jamb_x in [3.43,5.31]:
		_wall(Vector3(jamb_x,1.10,DIVIDER_Z),Vector3(0.072,2.20,0.225),GREEN)
	_wall(Vector3(4.37,DOOR_HEIGHT,DIVIDER_Z),Vector3(1.95,0.08,0.225),GREEN)
	_trim(Vector3(4.37,0.023,DIVIDER_Z),Vector3(1.79,0.026,0.21),"#ab9274")

func _wall_details() -> void:
	for lamp in [Vector2(-4.55,0.25),Vector2(-0.05,0.0),Vector2(4.15,-2.83),Vector2(5.38,2.8)]:
		_cyl(Vector3(lamp.x,2.90,lamp.y),0.21,0.21,0.065,"#847763",null,24)
		_cyl(Vector3(lamp.x,2.855,lamp.y),0.186,0.135,0.070,"#ffe9b9",null,24,true)
	# Backpack and a spare jersey on pegs, visible when turning around in the bedroom.
	var pegs := _group(Vector3(-4.83,1.64,4.40))
	pegs.rotation.y = PI
	_box(Vector3.ZERO,Vector3(1.1,0.105,0.064),WOOD,pegs)
	for i in 3:
		_cyl(Vector3(-0.37+i*0.37,0.02,0.07),0.038,0.043,0.10,BRASS,pegs).rotation.x = PI/2
	_oval(Vector3(-0.37,-0.35,0.12),Vector3(0.35,0.56,0.20),GREEN,pegs)
	_box(Vector3(-0.37,-0.42,0.205),Vector3(0.265,0.195,0.036),"#8fa98f",pegs)
	_box(Vector3(-0.37,-0.09,0.08),Vector3(0.04,0.15,0.035),WALNUT,pegs)
	_box(Vector3(0.36,-0.23,0.065),Vector3(0.22,0.42,0.045),"#c28b69",pegs)
	# Family photos on the living room wall; a small switch is easy to recognise at eye level.
	var frames := _group(Vector3(0.55,1.77,4.41))
	frames.rotation.y = PI
	for i in 3:
		var frame := _group(Vector3((i-1)*0.60,0.06*(i%2),0),frames)
		_box(Vector3.ZERO,Vector3(0.48,0.39,0.050),WALNUT,frame)
		_box(Vector3(0,0,0.032),Vector3(0.425,0.334,0.023),CREAM,frame)
		_box(Vector3(0,0,0.050),Vector3(0.355,0.267,0.010),["#829b93","#9e9081","#8c9ba1"][i],frame)
		for figure in 2:
			var x := -0.06+figure*0.13
			_oval(Vector3(x,-0.063,0.063),Vector3(0.112,0.105,0.008),[RED,GREEN][(figure+i)%2],frame)
			_oval(Vector3(x,0.011,0.061),Vector3(0.073,0.09,0.010),"#dcac80",frame)
	for side in [-1,1]:
		_trim(Vector3(-2.50+0.10*side,1.12,2.07),Vector3(0.035,0.135,0.097),CREAM)
		_trim(Vector3(-2.50+0.126*side,1.12,2.07),Vector3(0.018,0.080,0.051),"#e7d8b8")
	# The timetable and a hand-painted badminton poster give opposite bedroom walls distinct landmarks.
	var schedule := _group(Vector3(-2.597,1.67,-2.09))
	schedule.rotation.y = -PI/2
	_box(Vector3.ZERO,Vector3(0.74,0.54,0.026),WALNUT,schedule)
	_box(Vector3(0,0,0.02),Vector3(0.69,0.49,0.018),PAPER,schedule)
	_print("schedule.jpg",Vector3(0,0,0.037),Vector2(0.68,0.482),schedule)
	var poster := _group(Vector3(-6.425,1.79,-0.42))
	poster.rotation.y = PI/2
	_box(Vector3.ZERO,Vector3(0.69,0.91,0.027),"#d4ba88",poster)
	_print("sport.jpg",Vector3(0,0,0.023),Vector2(0.65,0.87),poster)
	var hooks := _group(Vector3(6.421,1.74,0.43))
	hooks.rotation.y = -PI/2
	_box(Vector3.ZERO,Vector3(0.90,0.085,0.055),WOOD,hooks)
	for i in 3:
		_cyl(Vector3(i*0.27-0.27,-0.01,0.061),0.037,0.037,0.09,BRASS,hooks).rotation.x = PI/2
	for side in [-1,1]:
		_box(Vector3(0.26+side*0.055,-0.143,0.061),Vector3(0.019,0.24,0.018),WALNUT,hooks).rotation.z = side*0.15
	_box(Vector3(0.26,-0.41,0.064),Vector3(0.258,0.34,0.069),"#dfc28a",hooks)
	_box(Vector3(0.26,-0.36,0.105),Vector3(0.19,0.027,0.01),RED,hooks)
	# Thin cable conduit and an old intercom by the entrance.
	_trim(Vector3(6.389,1.31,2.45),Vector3(0.10,0.34,0.20),"#e5d9b8")
	_trim(Vector3(6.326,1.32,2.42),Vector3(0.065,0.26,0.065),"#bcbca5")
	_trim(Vector3(6.425,0.72,2.48),Vector3(0.024,0.84,0.021),"#c2b598")

func _rug(p: Vector3, size: Vector2, base: String, _trim_color: String) -> void:
	var rug := _print("rug.jpg" if base == "#8b5050" else "mat.jpg",p+Vector3.UP*0.015,size)
	rug.rotation.x = -PI/2
	var pile := rug.material_override as StandardMaterial3D
	pile.normal_enabled = true
	pile.normal_texture = _texture("weave_normal.jpg")
	pile.normal_scale = 0.45

func _window(x: float,y: float,width: float,height: float) -> void:
	var g := _group(Vector3(x,y,WALL_Z+0.13))
	_box(Vector3.ZERO,Vector3(width+0.16,height+0.16,0.10),WALNUT,g)
	_print("res://assets/keepsakes/courtyard_dusk.jpg" if x < 0 else "window1.jpg",Vector3(0,0,0.057),Vector2(width,height),g,true)
	for side in [-1,1]:
		_box(Vector3(side*(width*0.5-0.016),0,0.094),Vector3(0.045,height,0.055),"#505954",g)
		_box(Vector3(0,side*height*0.48,0.094),Vector3(width,0.044,0.055),"#505954",g)
	_box(Vector3(-0.06,0,0.108),Vector3(0.035,height,0.064),"#525d58",g)
	_box(Vector3(0,height*0.22,0.102),Vector3(width,0.028,0.048),"#545e5a",g)
	_box(Vector3(-0.015,-height*0.14,0.148),Vector3(0.025,0.17,0.032),"#767b6f",g)
	_box(Vector3(0,-height/2-0.065,0.10),Vector3(width+0.28,0.078,0.29),OAK,g)

func _cloth_surface(points: PackedVector3Array, uvs: PackedVector2Array, columns: int, rows: int, material: StandardMaterial3D) -> MeshInstance3D:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows-1:
		for i in columns-1:
			var a := j*columns+i
			for idx: int in [a,a+1,a+columns,a+1,a+columns+1,a+columns]:
				builder.set_uv(uvs[idx])
				builder.add_vertex(points[idx])
	builder.index()
	builder.generate_normals()
	builder.generate_tangents()
	var node := MeshInstance3D.new()
	node.mesh = builder.commit()
	node.material_override = material
	add_child(node)
	return node

func _curtain(side: int) -> void:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	var columns := 35
	var rows := 12
	for j in rows:
		var v := float(j)/(rows-1)
		var width := 0.47 + 0.23*pow(absf(v-0.6),0.72)
		for i in columns:
			var u := float(i)/(columns-1)
			var folds := sin(TAU*(4.3*u+0.022*sin(v*6+u*3)))
			var xx := -4.57+side*(1.31-width*u)
			var yy := 2.61-v*(1.48+0.028*(1.0+folds)+0.043*u)
			var zz := WALL_Z+0.31+0.057*folds+0.070*sin(PI*v)*u
			pts.append(Vector3(xx,yy,zz));uv.append(Vector2(u,v))
	var textile := _pbr("weave","#acb3a4",Vector3(1.4,3.4,1),false).duplicate() as StandardMaterial3D
	textile.cull_mode = BaseMaterial3D.CULL_DISABLED
	textile.normal_scale = 0.36
	_cloth_surface(pts,uv,columns,rows,textile)

func _quilt() -> void:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	var columns := 37
	var rows := 41
	for j in rows:
		var v := float(j)/(rows-1)
		for i in columns:
			var u := float(i)/(columns-1)
			var cross := (u-0.5)*2.0
			var xx := clampf(cross,-0.82,0.82)*0.73
			var drop := maxf(absf(cross)-0.82,0.0)*1.45
			var fold := 0.014*sin(v*22+u*8)+0.019*sin(u*9-v*5)*sin(PI*v)
			var z := -0.24+v*1.9+0.034*sin(u*9)
			var y := 0.615+fold-drop-maxf(v-0.91,0.0)*1.94+0.07*pow(1.0-v,12)
			pts.append(Vector3(-5.83+xx,y,z));uv.append(Vector2(u*1.4,v*2.1))
	var textile := _pbr("weave","#dce0d5",Vector3.ONE,false).duplicate() as StandardMaterial3D
	textile.albedo_texture = _texture("quilt.jpg")
	textile.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloth_surface(pts,uv,columns,rows,textile)

func _legs(cx: float, cz: float, width: float, depth: float, h: float, tint: String) -> void:
	for i in [-1,1]:
		for j in [-1,1]:
			_box(Vector3(cx+i*width/2.0,h/2.0,cz+j*depth/2.0),Vector3(0.085,h,0.085),tint)

func _book(pos: Vector3, size: Vector3, tint: String, angle := 0.0) -> void:
	var g := _group(pos)
	g.rotation.y = angle
	_box(Vector3.ZERO,size,tint,g)
	_box(Vector3(0.012,0,0.009),Vector3(size.x-0.027,size.y*0.48,size.z-0.009),"#e7cda0",g)

func _bedroom() -> void:
	_window(-4.57,1.88,2.15,1.04)
	for side in [-1,1]:
		_curtain(side)
	_box(Vector3(-4.57,2.61,WALL_Z+0.29),Vector3(2.85,0.043,0.06),WALNUT)
	# Desk with a schoolbook, pencil pot, articulated lamp and silver compact camera.
	var dx := -5.1
	var dz := -2.95
	_box(Vector3(dx,0.79,dz),Vector3(2.10,0.12,0.96),OAK)
	_box(Vector3(dx+0.61,0.61,dz),Vector3(0.67,0.26,0.85),WOOD)
	_box(Vector3(dx+0.62,0.63,dz+0.435),Vector3(0.23,0.034,0.045),BRASS)
	_legs(dx,dz,1.85,0.74,0.75,WALNUT)
	_block(dx,dz,2.10,0.96,0.85)
	_model("binder_notebook",Vector3(-5.59,0.855,-2.81),Vector3(0.47,0.047,0.33),-0.12,"closed")
	_book(Vector3(-5.58,0.93,-2.8),Vector3(0.41,0.042,0.30),"#d09164",0.06)
	_model("desk_lamp_arm_01",Vector3(-4.42,0.855,-3.08),Vector3(0.41,0.70,0.33),-0.58)
	var paper := _print("homework.jpg",Vector3(-5.12,0.858,-2.96),Vector2(0.50,0.36))
	paper.rotation_degrees = Vector3(-90, 0, -9)
	_cyl(Vector3(-5.93,0.96,-3.12),0.07,0.07,0.19,"#a65243")
	for i in 3:
		_box(Vector3(-5.96+0.027*i,1.075,-3.12),Vector3(0.014,0.18+0.04*i,0.013),[PAPER,INK,BRASS][i]).rotation.z = (i-1)*0.12
	_camera_prop = _group(Vector3(-5.05,0.96,-2.66))
	_box(Vector3.ZERO,Vector3(0.34,0.22,0.13),"#c9c9b5",_camera_prop)
	_box(Vector3(0,-0.025,0.069),Vector3(0.34,0.11,0.017),INK,_camera_prop)
	var lens := _cyl(Vector3(0.045,0.0,0.092),0.078,0.078,0.075,"#43494b",_camera_prop,16)
	lens.rotation.x = PI/2
	var glass := _cyl(Vector3(0.045,0.0,0.136),0.052,0.052,0.018,"#91beb8",_camera_prop,16)
	glass.rotation.x = PI/2
	_box(Vector3(-0.105,0.057,0.071),Vector3(0.072,0.045,0.01),PAPER,_camera_prop)
	# The desk chair is pushed aside, leaving the camera reachable.
	_model("painted_wooden_chair_01",Vector3(-3.89,0.01,-3.18),Vector3(0.46,0.87,0.48),-0.5)
	_block(-3.89,-3.18,0.47,0.47,0.86)
	# A shallow shelf at the end of the room holds worn paperbacks and a tin.
	var shelf := _group(Vector3(-3.55,0,4.14))
	shelf.rotation.y = PI
	for side in [-1,1]:
		_box(Vector3(side*0.53,0.64,0),Vector3(0.07,1.27,0.39),WOOD,shelf)
	for y in [0.09,0.51,0.90,1.29]:
		_box(Vector3(0,y,0),Vector3(1.12,0.064,0.42),OAK,shelf)
	for row in 3:
		for i in 6:
			var h := 0.205+0.024*((i*7+row)%5)
			var base_y: float = [0.122,0.542,0.932][row]
			var bx := -0.42+0.107*i
			_box(Vector3(bx,base_y+h/2.0,0.035),Vector3(0.091,h,0.23),[RED,GREEN,"#d6b26e","#66777d"][i%4],shelf)
			_box(Vector3(bx,base_y+0.07,0.157),Vector3(0.074,0.011,0.008),PAPER,shelf)
	_block(-3.55,4.14,1.12,0.42,1.33)
	# Bedside passage stays wide enough to turn around at shoulder height.
	_block(-5.83,0.35,1.20,2.56,0.63)
	_collider(Vector3(-5.83,0.71,-0.97),Vector3(1.24,0.52,0.10))
	_box(Vector3(-5.83,0.24,0.35),Vector3(1.20,0.34,2.56),WALNUT)
	_box(Vector3(-5.83,0.42,0.35),Vector3(1.13,0.21,2.39),"#d5cdbc")
	_quilt()
	_model("throw_pillows_01",Vector3(-5.83,0.53,-0.595),Vector3(0.82,0.19,0.49),-0.05,"pillow02")
	_box(Vector3(-5.83,0.54,-0.97),Vector3(1.24,0.86,0.085),WOOD)
	# A little blanket chest sits at the bed's foot.
	_box(Vector3(-5.91,0.265,3.78),Vector3(0.87,0.49,0.85),"#82978a")
	_box(Vector3(-5.91,0.53,3.78),Vector3(0.92,0.10,0.88),GREEN)
	_box(Vector3(-5.91,0.39,4.211),Vector3(0.15,0.105,0.027),BRASS)
	_block(-5.91,3.78,0.92,0.88,0.58)
	# A corkboard with family snapshots.
	_box(Vector3(-3.01,1.88,WALL_Z+0.13),Vector3(0.68,0.78,0.06),WALNUT)
	_box(Vector3(-3.01,1.88,WALL_Z+0.18),Vector3(0.61,0.71,0.04),"#b98d5f")
	for i in 3:
		var p := Vector3(-3.2+0.17*i,1.83+0.095*(i%2),WALL_Z+0.22+i*0.016)
		var note := _group(p)
		note.rotation.z = (i-1)*0.1
		_box(Vector3.ZERO,Vector3(0.16,0.22,0.018),PAPER,note)
		_box(Vector3(0,0.015,0.012),Vector3(0.118,0.12,0.008),["#8e9e94","#ad7966","#74969c"][i],note)
		_oval(Vector3(0,0.115,0.02),Vector3(0.025,0.025,0.025),RED,note)

func _living() -> void:
	# Timber sideboard, CRT and a little football match on its convex green screen.
	_box(Vector3(-0.52,0.37,-3.80),Vector3(2.12,0.62,0.63),WALNUT)
	_box(Vector3(-0.52,0.69,-3.80),Vector3(2.20,0.08,0.68),OAK)
	for i in 3:
		_box(Vector3(-1.22+0.70*i,0.39,-3.47),Vector3(0.63,0.42,0.045),WOOD)
		_box(Vector3(-1.22+0.70*i,0.53,-3.433),Vector3(0.15,0.028,0.029),BRASS)
	_block(-0.52,-3.80,2.20,0.68,0.73)
	_collider(Vector3(-0.56,1.23,-3.73),Vector3(1.36,1.0,0.64))
	_model("television_02",Vector3(-0.56,0.734,-3.79),Vector3(0.87,0.78,0.64))
	_screen()
	_model("chinese_sofa",Vector3(-1.70,0.018,-1.00),Vector3(1.82,0.89,0.72),PI/2)
	_block(-1.72,-1.00,0.75,1.80,0.88)
	# Wall clock: a recognisable face that tells the story's actual time.
	var clock_face := _group(Vector3(0.57,2.03,WALL_Z+0.18))
	_cyl(Vector3.ZERO,0.27,0.27,0.090,WALNUT,clock_face,24).rotation.x = PI/2
	_cyl(Vector3(0,0,0.057),0.237,0.237,0.022,CREAM,clock_face,24).rotation.x = PI/2
	for i in 12:
		var angle := i*TAU/12
		var tick := _box(Vector3(sin(angle)*0.202,cos(angle)*0.202,0.075),Vector3(0.012,0.041,0.01),WALNUT,clock_face)
		tick.rotation.z = -angle
	_box(Vector3(0.066,0.040,0.084),Vector3(0.018,0.157,0.01),INK,clock_face).rotation.z = -1.04
	_box(Vector3(0,-0.058,0.088),Vector3(0.022,0.123,0.01),INK,clock_face)
	_plant(Vector3(1.14,0.01,-3.84),0.82)
	# A low tea table anchors the far end of the living-room rug.
	var tea := _group(Vector3(-0.68,0,2.76))
	_model("chinese_tea_table",Vector3(-0.68,0.012,2.76),Vector3(1.34,0.42,0.76))
	_block(-0.68,2.76,1.34,0.76,0.43)
	_book(Vector3(-0.96,0.442,2.77),Vector3(0.51,0.036,0.34),PAPER,0.12)
	var print_page := _group(Vector3(-0.96,0.464,2.77))
	print_page.rotation.y = 0.12
	for i in 4:
		_box(Vector3(0,0,i*0.043-0.08),Vector3(0.39-0.035*(i%2),0.007,0.015),"#947a66",print_page)
	_cyl(Vector3(0.29,0.54,-0.03),0.08,0.079,0.224,CREAM,tea)
	_cyl(Vector3(0.29,0.66,-0.03),0.079,0.079,0.018,GREEN,tea)
	_box(Vector3(0.386,0.53,-0.03),Vector3(0.039,0.112,0.035),GREEN,tea)
	var cal := _group(Vector3(-1.97,1.85,WALL_Z+0.146))
	_box(Vector3(0,0,0),Vector3(0.44,0.56,0.04),PAPER,cal)
	_box(Vector3(0,0.20,0.024),Vector3(0.44,0.15,0.02),RED,cal)
	_word("十 月",Vector3(0,0.20,0.040),0.075,"#fff2d0",cal)
	_word("17",Vector3(0,-0.026,0.032),0.21,INK,cal)
	_word("星期六",Vector3(0,-0.206,0.032),0.064,WALNUT,cal)

func _plant(p: Vector3, height: float) -> void:
	_model("potted_plant_01",p,Vector3(0.66,height,0.61),0.4)

func _pottery(parent: Node3D, origin: Vector3, profile: PackedVector2Array) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(profile.size()-1):
		var slope:=profile[ring+1]-profile[ring]
		for section in 48:
			for corner in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var arc:float=TAU*(section+corner.x)/48.0
				var point:=profile[ring+corner.y]
				tool.set_normal(Vector3(cos(arc)*slope.y,-slope.x,sin(arc)*slope.y).normalized())
				tool.add_vertex(Vector3(cos(arc)*point.x,point.y,sin(arc)*point.x))
	var glaze:=StandardMaterial3D.new()
	glaze.albedo_color=Color("#e5e5d7")
	glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
	glaze.roughness=0.25
	var vessel:=MeshInstance3D.new()
	vessel.mesh=tool.commit()
	vessel.material_override=glaze
	parent.add_child(vessel)
	vessel.position=origin

func _blue_line(parent: Node3D, pos: Vector3, radius: float) -> void:
	var line:=TorusMesh.new()
	line.inner_radius=radius-0.0013
	line.outer_radius=radius+0.0013
	line.rings=48
	line.ring_segments=6
	_shape(line,pos,"#365673",parent)

func _bowl(g: Node3D, p: Vector3) -> void:
	var section:=PackedVector2Array([Vector2(0,0),Vector2(0.031,0),Vector2(0.034,0.008),Vector2(0.059,0.027),Vector2(0.077,0.060),Vector2(0.078,0.070),Vector2(0.074,0.070),Vector2(0.070,0.059),Vector2(0.052,0.032),Vector2(0.028,0.018),Vector2(0,0.017)])
	_pottery(g,p,section)
	_blue_line(g,p+Vector3.UP*0.064,0.0775)
	for n in 2:
		var stick:=_cyl(p+Vector3(0.118+n*0.014,0.006,0),0.003,0.0044,0.246,WALNUT,g,8)
		stick.rotation=Vector3(PI/2,-0.09,0)

func _supper(table: Node3D) -> void:
	var center:=Vector3(0,0.866,-0.03)
	var rim:=PackedVector2Array([Vector2(0,0),Vector2(0.063,0),Vector2(0.068,0.004),Vector2(0.154,0.016),Vector2(0.168,0.022),Vector2(0.168,0.025),Vector2(0.149,0.021),Vector2(0.110,0.009),Vector2(0,0.007)])
	_pottery(table,center,rim)
	_blue_line(table,center+Vector3.UP*0.022,0.156)
	var mound:=PlaneMesh.new()
	mound.size=Vector2(0.271,0.262)
	mound.subdivide_width=24
	mound.subdivide_depth=24
	var arrays:=mound.get_mesh_arrays()
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var radius:=Vector2(vertices[i].x/0.1355,vertices[i].z/0.131).length()
		vertices[i].y=0.002+0.035*maxf(1.0-radius*radius,0.0)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var model:=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var food:=_shape(model,center+Vector3.UP*0.010,CREAM,table)
	var surface:=StandardMaterial3D.new()
	surface.albedo_texture=preload("res://assets/home/tomato_eggs.png")
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	surface.alpha_scissor_threshold=0.44
	surface.roughness=0.61
	food.material_override=surface

func _kitchen() -> void:
	# Tessellated cream/green work tiles mark the kitchen without a closed wall.
	for x in 8:
		for z in 5:
			_box(Vector3(2.29+x*0.55,0.021,-4.23+z*0.55),Vector3(0.54,0.018,0.54),["#d1c9a7","#c9c8a5"][(x+z)%2])
	_box(Vector3(4.26,1.15,WALL_Z+0.09),Vector3(4.45,1.01,0.062),"#b2bbaa")
	for i in 11:
		_box(Vector3(2.09+i*0.427,1.13,WALL_Z+0.132),Vector3(0.013,1.01,0.018),"#839b8e")
	for i in 3:
		_box(Vector3(4.27,0.77+i*0.37,WALL_Z+0.135),Vector3(4.45,0.012,0.021),"#839b8e")
	_window(2.73,1.97,1.23,0.68)
	# Cabinets, one dark wok, sputtering kettle and enamel mugs.
	_box(Vector3(4.20,0.52,-3.91),Vector3(3.46,1.0,0.88),GREEN)
	_box(Vector3(4.20,1.036,-3.91),Vector3(3.55,0.10,0.95),CREAM)
	_block(4.20,-3.91,3.55,0.95,1.09)
	for i in 5:
		var px := 2.84+i*0.68
		_box(Vector3(px,0.54,-3.45),Vector3(0.625,0.76,0.047),JADE)
		_box(Vector3(px+0.16,0.82,-3.42),Vector3(0.146,0.032,0.03),BRASS)
	var stove := _group(Vector3(4.23,1.11,-3.85))
	_box(Vector3.ZERO,Vector3(0.92,0.065,0.55),INK,stove)
	_model("pot_enamel_01",Vector3(4.13,1.143,-3.83),Vector3(0.49,0.27,0.36),0.2)
	_box(Vector3(4.18,1.94,-4.10),Vector3(1.04,0.12,0.59),"#687871")
	_box(Vector3(4.18,2.20,-4.25),Vector3(0.51,0.47,0.34),GREEN)
	_box(Vector3(4.18,1.865,-4.02),Vector3(0.70,0.018,0.17),"#ffe9ad",null,true)
	_box(Vector3(2.97,1.10,-3.95),Vector3(0.60,0.045,0.36),"#699491")
	_box(Vector3(2.97,1.124,-3.95),Vector3(0.49,0.009,0.266),"#47635e")
	_box(Vector3(3.06,1.28,-4.18),Vector3(0.046,0.41,0.045),"#b3b5a3")
	_box(Vector3(3.06,1.465,-4.11),Vector3(0.045,0.046,0.18),"#b3b5a3")
	_model("wooden_cutting_board",Vector3(3.53,1.091,-3.86),Vector3(0.48,0.035,0.26),-0.08)
	# Fridge with magnets, paper shopping list and a red thermos.
	_box(Vector3(5.83,1.03,-3.47),Vector3(0.99,2.04,0.90),"#cfccae")
	_box(Vector3(5.83,1.55,-2.99),Vector3(0.94,0.93,0.073),"#cfdbbd")
	_box(Vector3(5.83,0.54,-2.99),Vector3(0.94,0.93,0.073),"#b4c9b2")
	_box(Vector3(5.50,1.20,-2.928),Vector3(0.047,0.29,0.061),WALNUT)
	_box(Vector3(5.50,0.80,-2.928),Vector3(0.047,0.24,0.061),WALNUT)
	_box(Vector3(5.94,1.60,-2.935),Vector3(0.23,0.31,0.012),PAPER).rotation.z = -0.07
	_oval(Vector3(5.91,1.74,-2.92),Vector3(0.055,0.055,0.027),RED)
	_block(5.83,-3.47,1.0,1.00,2.06)
	_model("vintage_electric_kettle",Vector3(5.03,1.090,-4.0),Vector3(0.36,0.32,0.25),-0.31)
	# The clear south edge is the table-setting interaction point.
	var table := _group(Vector3(2.55,0,-1.02))
	_model("wooden_table_02",Vector3(2.55,0,-1.02),Vector3(1.53,0.85,0.88))
	_block(2.55,-1.02,1.53,0.88,0.85)
	var runner := _box(Vector3(0,0.858,0),Vector3(0.37,0.014,0.86),"#a8907f",table)
	runner.material_override = _pbr("weave","#a78c78",Vector3(1.0,2.0,1.0),false)
	_supper(table)
	_bowl(table,Vector3(-0.50,0.86,-0.14))
	_extra_bowls = _group(Vector3.ZERO,table)
	_bowl(_extra_bowls,Vector3(0.48,0.86,-0.13))
	_bowl(_extra_bowls,Vector3(0.10,0.86,0.23))
	_extra_bowls.visible = false
	for side in [-1,1]:
		_model("folding_wooden_stool",Vector3(2.55+side*1.0,0.01,-1.02),Vector3(0.40,0.47,0.40),0.10*side)
		_block(2.55+side*1.0,-1.02,0.39,0.40,0.48)

func _entry() -> void:
	# The closed apartment door sits in the right wall, over its structural backing.
	var door := _group(Vector3(6.37,0.0,3.40))
	door.rotation.y = -PI/2
	_box(Vector3(0,1.17,0),Vector3(1.14,2.33,0.11),"#9e6348",door)
	for side in [-1,1]:
		_box(Vector3(side*0.59,1.19,0),Vector3(0.092,2.39,0.17),WALNUT,door)
	_box(Vector3(0,2.36,0),Vector3(1.28,0.10,0.18),WALNUT,door)
	for face in [-1,1]:
		for side in [-1,1]:
			_box(Vector3(side*0.24,0.76,0.063*face),Vector3(0.40,0.93,0.035),"#ae7352",door)
		_box(Vector3(0,1.70,0.064*face),Vector3(0.82,0.56,0.027),"#aa7050",door)
		var diamond := _box(Vector3(0,1.76,0.089*face),Vector3(0.34,0.34,0.018),RED,door)
		diamond.rotation.z = PI/4
		var blessing := _word("福",Vector3(0,1.76,0.105*face),0.254,"#efc76d",door)
		if face == -1:
			blessing.rotation.y = PI
		_box(Vector3(-0.36,1.11,0.106*face),Vector3(0.153,0.037,0.085),BRASS,door)
	_rug(Vector3(5.63,0.019,3.40),Vector2(1.19,1.22),"#547970","#d2b583")
	# Shoe cabinet, hooks with a canvas bag and the waiting sneakers.
	var rack := _group(Vector3(5.91,0,0.27))
	_box(Vector3(0,0.76,0),Vector3(0.74,0.10,1.35),OAK,rack)
	for end in [-1,1]:
		_box(Vector3(0,0.38,end*0.636),Vector3(0.71,0.74,0.057),WOOD,rack)
	_box(Vector3(0.33,0.38,0),Vector3(0.042,0.70,1.26),WALNUT,rack)
	for i in 4:
		var slipper := _oval(Vector3(-0.075,0.207,(i-1.5)*0.20),Vector3(0.32,0.105,0.14),["#514c48","#514c48","#817c6d","#817c6d"][i],rack)
		slipper.rotation.y = (i%2)*0.11
	for y in [0.12,0.42]:
		_box(Vector3(0,y,0),Vector3(0.70,0.06,1.26),OAK,rack)
	_block(5.91,0.27,0.74,1.35,0.81)
	_model("wicker_basket_01",Vector3(5.92,0.811,-0.02),Vector3(0.32,0.19,0.25),0.12)
	var dish := _cyl(Vector3(0,0.837,0.17),0.15,0.125,0.045,"#75928a",rack,16)
	dish.scale.x = 1.28
	_oval(Vector3(-0.015,0.872,0.16),Vector3(0.066,0.015,0.065),BRASS,rack)
	_box(Vector3(0.05,0.87,0.14),Vector3(0.11,0.016,0.029),BRASS,rack)
	_shoe_pair = _group(Vector3(5.19,0.013,1.78))
	_shoe_pair.rotation.y = -0.26
	for i in 2:
		var shoe := _group(Vector3(-0.12+0.24*i,0,0.03*i),_shoe_pair)
		_oval(Vector3(0,0.046,0),Vector3(0.178,0.088,0.39),CREAM,shoe)
		_oval(Vector3(0,0.092,-0.025),Vector3(0.166,0.135,0.32),"#a14f42",shoe)
		_oval(Vector3(0,0.088,0.125),Vector3(0.161,0.08,0.121),CREAM,shoe)
		for j in 3:
			_box(Vector3(0,0.148,0.06-j*0.041),Vector3(0.089,0.012,0.012),PAPER,shoe)
	_model("wooden_broom",Vector3(6.13,0,1.31),Vector3(0.28,1.18,0.10),-0.35)
	_model("chinese_cabinet",Vector3(-0.93,0,4.11),Vector3(0.74,1.53,0.46),PI)
	_block(-0.93,4.11,0.74,0.46,1.53)

func _screen() -> void:
	# The live pitch is confined to the curved picture tube of the scanned television.
	var quad := QuadMesh.new()
	quad.size = Vector2(0.66,0.46)
	var glass := _shape(quad,Vector3(-0.57,1.185,-3.457),INK,null,true)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment(){
	vec2 p=UV;
	vec2 c=abs(p*2.0-1.0);
	if (pow(c.x,5.0)+pow(c.y,5.0)>1.0){discard;}
	float pan=0.045*sin(TIME*0.35);
	float turf=mix(0.78,1.0,smoothstep(-0.2,0.2,sin((p.x+pan)*40.0)));
	vec3 col=vec3(0.115,0.225,0.169)*turf;
	float line=1.0-smoothstep(0.003,0.010,abs(p.x-0.48+pan));
	float circle=1.0-smoothstep(0.004,0.012,abs(length((p-vec2(0.48-pan,0.5))*vec2(1.45,1.0))-0.195));
	col=mix(col,vec3(0.61,0.62,0.53),(line+circle)*0.5);
	for (int k=0;k<12;k++){float i=float(k);vec2 player=vec2(0.09+fract(i*0.392)*0.82+0.033*sin(TIME*.58+i),0.22+fract(i*0.623)*0.6+0.019*sin(TIME*.5+i));float d=length((p-player)*vec2(1.4,0.61));col=mix(col,mix(vec3(0.63,0.55,0.38),vec3(0.56,0.58,0.65),step(5.0,i)),1.0-smoothstep(0.004,0.010,d));}
	col*=0.86+0.14*sin(p.y*640.0);
	ALBEDO=col*(1.0-0.24*dot(c,c));
}"""
	var broadcast := ShaderMaterial.new()
	broadcast.shader = shader
	glass.material_override = broadcast
