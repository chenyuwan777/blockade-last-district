extends Node3D

const Actor = preload("res://family_actor.gd")
const YARD_PHOTO = preload("res://assets/keepsakes/yard.jpg")
var friends: Array[Node3D] = []

func _ready() -> void:
	# The child has raised a compact camera. Only this fixed view uses a backdrop.
	var backdrop := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(23.8,13.39)
	backdrop.mesh = plane
	backdrop.position = Vector3(0.0,0.20,-9.2)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var photographic_print := StandardMaterial3D.new()
	photographic_print.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	photographic_print.albedo_texture = YARD_PHOTO
	backdrop.material_override = photographic_print
	add_child(backdrop)
	for index in 2:
		var actor = Actor.new()
		actor.configure("kid")
		actor.set_shoes_worn(true)
		if actor.has_method("set_classmate"):
			actor.set_classmate(index)
		add_child(actor)
		actor.position = Vector3(-0.56 + index*1.03,0,-0.67 + index*0.15)
		actor.scale = Vector3.ONE*(0.95 + index*0.07)
		friends.append(actor)
		add_contact_shadow(actor.position)
	var skylight := DirectionalLight3D.new()
	skylight.rotation_degrees = Vector3(-49,17,0)
	skylight.light_color = Color("#c7d8ef")
	skylight.light_energy = 0.70
	add_child(skylight)
	var doorway := OmniLight3D.new()
	doorway.position = Vector3(2.6,2.6,-1.5)
	doorway.omni_range = 7
	doorway.light_color = Color("#ffc18b")
	doorway.light_energy = 1.25
	add_child(doorway)

func add_contact_shadow(feet: Vector3) -> void:
	var mask := Gradient.new()
	mask.offsets = PackedFloat32Array([0.0,0.28,0.72,1.0])
	mask.colors = PackedColorArray([Color(0.09,0.12,0.13,0.66),Color(0.13,0.16,0.17,0.51),Color(0.14,0.17,0.18,0.15),Color(0.15,0.18,0.19,0.0)])
	var footprint := GradientTexture2D.new()
	footprint.gradient = mask
	footprint.fill = GradientTexture2D.FILL_RADIAL
	footprint.fill_from = Vector2(0.5,0.5)
	footprint.fill_to = Vector2(1.0,0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = footprint
	var shadow := MeshInstance3D.new()
	var floor_patch := PlaneMesh.new()
	floor_patch.size = Vector2(0.82,0.92)
	shadow.mesh = floor_patch
	shadow.material_override = mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position = feet + Vector3(0,0.003,-0.07)
	add_child(shadow)

func animate(t: float) -> void:
	for index in friends.size():
		friends[index].pose(Vector2(-0.10 + index*0.18,1),0.0,"victory",t + index*1.8)
