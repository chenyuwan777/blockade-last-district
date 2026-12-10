extends MultiMeshInstance3D
## Planned footsteps share the battlefield depth buffer: walls, cars and floor
## slabs occlude them, unlike screen-space route lines. No navigation is inferred.
const CAPACITY=192
var controller
var footprint_count=0

func _ready():
	name="GroundRouteFootprints"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=_sole_mesh()
	multimesh.instance_count=CAPACITY
	multimesh.visible_instance_count=0

func _sole_mesh()->ArrayMesh:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Separate heel and forefoot plus a narrowed waist read as a boot sole.
	var shapes=[PackedVector2Array([Vector2(-.066,-.025),Vector2(-.072,.10),Vector2(-.045,.20),Vector2(.038,.205),Vector2(.068,.14),Vector2(.055,-.025)]),PackedVector2Array([Vector2(-.050,-.16),Vector2(-.056,-.055),Vector2(.048,-.055),Vector2(.052,-.15)])]
	for shape in shapes:
		for i in range(1,shape.size()-1):
			for point in [shape[0],shape[i],shape[i+1]]:
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3(point.x,0,point.y))
	var material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo=true
	material.albedo_color=Color(.6,.6,.6,1)
	material.roughness=1.0
	material.no_depth_test=false
	surface.set_material(material)
	return surface.commit()

func update_paths(paths: Array, enabled: bool):
	visible=enabled
	footprint_count=0
	if not enabled:
		multimesh.visible_instance_count=0
		return
	for points in paths:
		for stamp in sample_steps(points):
			if footprint_count>=CAPACITY:break
			if not _floor_is_visible(stamp.origin):continue
			multimesh.set_instance_transform(footprint_count,stamp)
			# Dust-coloured planning traces stay subdued against road markings.
			multimesh.set_instance_color(footprint_count,Color(.68,.62,.50,.65))
			footprint_count+=1
	multimesh.visible_instance_count=footprint_count

static func sample_steps(points: Array)->Array[Transform3D]:
	var stamps:Array[Transform3D]=[]
	var next_step=0.32
	var left=true
	for i in range(points.size()-1):
		var a:Vector3=points[i]
		var b:Vector3=points[i+1]
		var length=a.distance_to(b)
		if length<0.001:continue
		var forward=(b-a)/length
		if absf(forward.y)>0.96:continue
		var right=Vector3.UP.cross(forward).normalized()
		var up=forward.cross(right).normalized()
		while next_step<length:
			var position=a+forward*next_step+right*(-.16 if left else .16)
			stamps.append(Transform3D(Basis(right,up,forward),position))
			if stamps.size()>=CAPACITY:return stamps
			left=not left
			next_step+=0.58
		next_step-=length
	return stamps

func _floor_is_visible(point:Vector3)->bool:
	if controller==null:return true
	for building in controller.sim.buildings:
		if not Rect2(building.pos-building.size/2,building.size).has_point(Vector2(point.x,point.z)):continue
		if not controller.inspect_interior or controller.selected_building!=building.id:return false
		# Keep footprints on the viewed floor and its visible stair approach.
		return point.y>=controller.inspection_floor*3.4+0.45 and point.y<controller.inspection_floor*3.4+3.9
	return point.y<0.8
