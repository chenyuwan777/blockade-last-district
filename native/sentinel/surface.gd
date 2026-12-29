extends RefCounted
## Exact typed buffers from scripts/sentinel. Godot uses clockwise winding.
static func vectors(f:FileAccess,n:int)->PackedVector3Array:
	return f.get_buffer(n*12).to_vector3_array()

# Share immutable buffers, never a MeshInstance's pose or material.
static var buffers={}
static func mesh(key:String)->ArrayMesh:
	if buffers.has(key):
		var cached=buffers[key].get_ref()
		if cached!=null:return cached
	var file=FileAccess.open("res://sentinel/"+key+".bin",FileAccess.READ)
	var count=file.get_32()
	var indices=file.get_32()
	var targets=file.get_32()
	var skinned=file.get_32()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vectors(file,count)
	a[Mesh.ARRAY_NORMAL]=vectors(file,count)
	a[Mesh.ARRAY_TEX_UV]=file.get_buffer(8*count).to_vector2_array()
	a[Mesh.ARRAY_COLOR]=file.get_buffer(16*count).to_color_array()
	a[Mesh.ARRAY_INDEX]=file.get_buffer(indices*4).to_int32_array()
	if skinned:
		a[Mesh.ARRAY_BONES]=file.get_buffer(count*16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS]=file.get_buffer(count*16).to_float32_array()
	var result=ArrayMesh.new()
	result.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes:Array[Array]=[]
	for k in targets:
		result.add_blend_shape(["Blink","Brow","Jaw","Breath"][k])
		var b=[]
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX]=vectors(file,count)
		b[Mesh.ARRAY_NORMAL]=vectors(file,count)
		shapes.append(b)
	assert(file.get_position()==file.get_length())
	var flags=0
	if key in ["helmet","uniform"]:
		# Preserve the authored position through skinning. The left and
		# right sleeves reuse UVs but are distinct in this coordinate space.
		a[Mesh.ARRAY_CUSTOM0]=a[Mesh.ARRAY_VERTEX].to_byte_array().to_float32_array()
		flags=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,{},flags)
	buffers[key]=weakref(result)
	return result

static func put(parent:Node3D,label:String,part:Mesh,finish:Material)->MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=label
	node.mesh=part
	node.material_override=finish
	parent.add_child(node)
	return node
