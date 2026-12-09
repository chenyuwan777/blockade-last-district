extends RefCounted
class_name DistrictAssets

const Surfaces=preload("res://scripts/surface_library.gd")
static var scenes = {}
static var bounds = {}
static var window_material: StandardMaterial3D
static var invisible_material: StandardMaterial3D

static func spawn(parent: Node3D, name: String, position: Vector3, size = Vector3.ONE, angle = 0.0, interior = false) -> Node3D:
	var path = "res://assets/" + ("interiors/" if interior else "city/") + name + (".glb" if interior else ".gltf")
	if not scenes.has(path):
		scenes[path] = load(path)
	var node = scenes[path].instantiate()
	parent.add_child(node)
	node.position = position
	node.scale = size
	node.rotation.y = angle
	_prepare(node,name.begins_with("DoorFrame"),name.begins_with("Tree"),name)
	return node

static func fitted(parent: Node3D, name: String, position: Vector3, footprint: Vector2, angle = 0.0, interior = true, maximum_height = 0.0) -> Node3D:
	var holder = Node3D.new()
	parent.add_child(holder)
	holder.position = position
	holder.rotation.y = angle
	var node = spawn(holder, name, Vector3.ZERO, Vector3.ONE, 0, interior)
	var key = ("inside/" if interior else "city/") + name
	if not bounds.has(key):
		var boxes: Array[AABB] = []
		_collect_bounds(node, Transform3D.IDENTITY, boxes)
		var total = boxes[0] if not boxes.is_empty() else AABB(Vector3.ZERO, Vector3.ONE)
		for b in boxes: total = total.merge(b)
		bounds[key] = total
	var box: AABB = bounds[key]
	var ratio = minf(footprint.x / maxf(box.size.x, 0.01), footprint.y / maxf(box.size.z, 0.01))
	if maximum_height > 0: ratio = minf(ratio,maximum_height/maxf(box.size.y,0.01))
	node.scale = Vector3.ONE * ratio
	node.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * ratio
	return holder

static func _collect_bounds(node: Node3D, previous: Transform3D, result: Array[AABB]):
	var current = previous * node.transform
	if node is MeshInstance3D:
		result.append(current * node.get_aabb())
	for child in node.get_children():
		if child is Node3D: _collect_bounds(child, current, result)

static func _prepare(node: Node,open_door=false,tree=false,asset_name=""):
	if node is MeshInstance3D:
		for i in range(node.mesh.get_surface_count()):
			var material = node.mesh.surface_get_material(i)
			if material is StandardMaterial3D:
				material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if material.resource_name=="MI_Asphalt":node.set_surface_override_material(i,Surfaces.get_surface("asphalt_02",3.))
				elif material.resource_name=="MI_RedBrick":node.set_surface_override_material(i,Surfaces.get_surface("brick_wall_001",3.6))
				elif material.resource_name=="MI_InteriorWall":node.set_surface_override_material(i,Surfaces.get_surface("plastered_wall_02",2.))
				elif asset_name.begins_with("Sidewalk"):node.set_surface_override_material(i,Surfaces.get_surface("concrete_pavement",2.8))
				if tree and not material.has_meta("district_tree"):
					material.set_meta("district_tree",true)
					material.roughness=0.95
					material.metallic=0.0
					if material.albedo_color.g>material.albedo_color.r*1.1:
						material.albedo_color=Color("4c6140")
				if open_door and "Glass" in material.resource_name:
					if invisible_material==null:
						invisible_material=StandardMaterial3D.new()
						invisible_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
						invisible_material.albedo_color=Color(0,0,0,0)
					node.set_surface_override_material(i,invisible_material)
				# The free source assets intentionally omit the paid fake-interior shader.
				# These opaque backing planes provide dark windows; inspected rooms are real geometry.
				if "FakeInterior" in material.resource_name:
					if window_material == null:
						window_material = StandardMaterial3D.new()
						window_material.albedo_color = Color("26323a")
						window_material.roughness = 0.76
					node.set_surface_override_material(i, window_material)
	for child in node.get_children(): _prepare(child,open_door,tree,asset_name)
