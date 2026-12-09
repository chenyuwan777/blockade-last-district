extends RefCounted
static var cache={}
static func get_surface(id:String,meters=2.0,tint=Color.WHITE,world=true):
	var key=id+str(meters)+str(tint)+str(world)
	if cache.has(key):return cache[key]
	var m=StandardMaterial3D.new();m.resource_name="Scan_"+id
	var path="res://assets/surfaces/"+id
	m.albedo_texture=load(path+"_Diffuse.jpg");m.albedo_color=tint
	m.normal_enabled=true;m.normal_texture=load(path+"_nor_gl.jpg");m.normal_scale=.72
	m.roughness_texture=load(path+"_Rough.jpg");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.roughness=1.0
	m.metallic_specular=.25
	if id=="asphalt_02":m.normal_scale=.32;m.albedo_color=Color("858989");m.metallic_specular=.12
	if ResourceLoader.exists(path+"_AO.jpg"):
		m.ao_enabled=true;m.ao_texture=load(path+"_AO.jpg");m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.ao_light_affect=.15
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar=world;m.uv1_world_triplanar=world
	m.uv1_scale=Vector3.ONE/meters if world else Vector3.ONE
	cache[key]=m
	return m
