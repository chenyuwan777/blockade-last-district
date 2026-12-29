extends RefCounted
## Pixel height only changes drawing. All pose, hit, boot and rain samples
## continue to use the original rig even if a smaller face is being drawn.
const Surface=preload("res://sentinel/surface.gd")
var tier=-1
var heads=[]
var eyes=[]
var iris_sizes=[]
var actor

func _init(guard):
	actor=guard
	var face=guard.outfit.face
	heads.append(face)
	if guard.identity==0:
		for level in ["mid","far"]:
			var node=Surface.put(face.get_parent(),"Scan_"+level,Surface.mesh("head_"+level),face.material_override)
			node.transform=face.transform
			node.hide()
			heads.append(node)
	for eye in guard.outfit.eyes:
		eyes.append(eye)
		iris_sizes.append(eye.mesh)
	for segments in [32,16]:
		var globe=SphereMesh.new()
		globe.radius=iris_sizes[0].radius
		globe.height=iris_sizes[0].height
		globe.radial_segments=segments
		globe.rings=segments/2
		iris_sizes.append(globe)

static func level(current,pixels):
	if current<0:return 0 if pixels>420. else 1 if pixels>140. else 2
	if pixels>483. or current==0 and pixels>=357.:return 0
	if pixels<119. or current==2 and pixels<=161.:return 2
	return 1

static func height_in_view(camera,p):
	var depth=maxf(.05,(p-camera.global_position).dot(-camera.global_basis.z))
	return 1.8*camera.get_viewport().get_visible_rect().size.y/(2.*depth*tan(deg_to_rad(camera.fov*.5)))

func sync(camera):
	var next=level(tier,height_in_view(camera,actor.global_position+Vector3.UP*.95))
	if next!=tier:
		tier=next
		if heads.size()==3:
			for j in 3:heads[j].visible=tier==j
		for j in eyes.size():
			eyes[j].mesh=iris_sizes[j] if tier==0 else iris_sizes[1+tier]
		actor.outfit.stubble.visible=tier<2
	if heads.size()==3 and tier!=0:
		for j in 4:heads[tier].set_blend_shape_value(j,heads[0].get_blend_shape_value(j))
