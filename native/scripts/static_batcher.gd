extends RefCounted
class_name StaticBatcher

## Batch only a caller-owned STATIC visibility group (one road group, room,
## exterior storey or roof). Never pass the whole game or an animated actor.
## Run after per-floor fade materials have been duplicated: their references
## are retained, so later changes to those materials still affect the batch.
## Returns the reduction in render instances, not a measured GPU draw count.
static func batch(root: Node3D) -> int:
	if not is_instance_valid(root):
		return 0
	var groups: Dictionary = {}
	for child in root.get_children():
		_collect(child, Transform3D.IDENTITY, groups)
	var saved_instances = 0
	for records: Array in groups.values():
		if records.size() < 3:
			continue
		var source: MeshInstance3D = records[0].node
		var mesh: Mesh = source.mesh.duplicate(false)
		for surface in range(mesh.get_surface_count()):
			# Do not duplicate materials. The cutaway animation owns these objects.
			mesh.surface_set_material(surface, source.get_active_material(surface))
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = records.size()
		var bounds: AABB
		for i in range(records.size()):
			var transform: Transform3D = records[i].transform
			multi.set_instance_transform(i, transform)
			var instance_bounds: AABB = transform * mesh.get_aabb()
			bounds = instance_bounds if i == 0 else bounds.merge(instance_bounds)
		multi.custom_aabb = bounds
		var combined = MultiMeshInstance3D.new()
		combined.name = "StaticBatch_%d" % root.get_child_count()
		combined.multimesh = multi
		combined.cast_shadow = source.cast_shadow
		combined.layers = source.layers
		combined.gi_mode = source.gi_mode
		combined.extra_cull_margin = source.extra_cull_margin
		combined.ignore_occlusion_culling = source.ignore_occlusion_culling
		combined.lod_bias = source.lod_bias
		combined.transparency = source.transparency
		combined.visibility_range_begin = source.visibility_range_begin
		combined.visibility_range_end = source.visibility_range_end
		combined.visibility_range_begin_margin = source.visibility_range_begin_margin
		combined.visibility_range_end_margin = source.visibility_range_end_margin
		combined.visibility_range_fade_mode = source.visibility_range_fade_mode
		combined.sorting_offset = source.sorting_offset
		combined.sorting_use_aabb_center = source.sorting_use_aabb_center
		combined.set_meta("source_instances", records.size())
		root.add_child(combined)
		for record in records:
			# Candidates have no children; labels, transforms and gameplay nodes stay.
			record.node.free()
		saved_instances += records.size() - 1
	return saved_instances

static func _collect(node: Node, parent_transform: Transform3D, groups: Dictionary):
	var transform = parent_transform
	if node is Node3D:
		# Local hidden branches and top-level transforms cannot be flattened into
		# this visibility group without changing their independent behaviour.
		if not node.visible or node.top_level:
			return
		transform = parent_transform * node.transform
	if node is MultiMeshInstance3D:
		return
	if node is MeshInstance3D and _eligible(node, transform):
		var key = _key(node)
		if not groups.has(key):
			groups[key] = []
		groups[key].append({"node": node, "transform": transform})
	for child in node.get_children():
		_collect(child, transform, groups)

static func _eligible(node: MeshInstance3D, transform: Transform3D) -> bool:
	if node.mesh == null or node.mesh.get_surface_count() == 0 or node.skin != null:
		return false
	if (node.mesh is ArrayMesh and node.mesh.get_blend_shape_count() > 0) or node.get_child_count() > 0:
		return false
	if node.get_script() != null or node.has_meta("no_static_batch") or node.material_overlay != null:
		return false
	# Mirrored winding, per-instance uniforms and blend-sorted transparency need
	# individual render objects. Opaque cutaway surfaces may fade later together.
	if transform.basis.determinant() <= 0.000001 or node.transparency > 0:
		return false
	for surface in range(node.mesh.get_surface_count()):
		var material = node.get_active_material(surface)
		if material is ShaderMaterial:
			return false
		if material is BaseMaterial3D and material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			return false
	return true

static func _key(node: MeshInstance3D) -> String:
	var fields = PackedStringArray([str(node.mesh.get_instance_id()), str(node.cast_shadow), str(node.layers), str(node.gi_mode),
		str(node.extra_cull_margin), str(node.ignore_occlusion_culling), str(node.lod_bias), str(node.transparency),
		str(node.visibility_range_begin), str(node.visibility_range_end), str(node.visibility_range_begin_margin),
		str(node.visibility_range_end_margin), str(node.visibility_range_fade_mode), str(node.sorting_offset), str(node.sorting_use_aabb_center)])
	for surface in range(node.mesh.get_surface_count()):
		var material = node.get_active_material(surface)
		fields.append(str(material.get_instance_id()) if material != null else "null")
	return "|".join(fields)
