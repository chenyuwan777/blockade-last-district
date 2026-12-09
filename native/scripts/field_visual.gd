extends "res://scripts/human_visual.gd"
# Original field uniform and equipment on the licensed adult human rig.
const UNIFORM=preload("res://assets/characters/adult/field_cloth.gdshader")
const Sleeves=preload("res://scripts/field_uniform.gd")
var hands_busy=false
var face_detail
var rifle_pose=preload("res://scripts/rifle_pose.gd").new()
func _dress(node,color):
	if civilian:
		super._dress(node,color);return
	if node is MeshInstance3D:
		if str(node.name) in ["SuperHero_Male","Eyes","Eyebrows","Hair_Buzzed","Male_Peasant_Arms"]:
			node.visible=false;return
		for i in range(node.mesh.get_surface_count()):
			var source=node.mesh.surface_get_material(i)
			if source is StandardMaterial3D and "Peasant" in source.resource_name:
				var mat=ShaderMaterial.new();mat.shader=UNIFORM
				mat.set_shader_parameter("cloth_texture",source.albedo_texture)
				mat.set_shader_parameter("normal_texture",source.normal_texture)
				mat.set_shader_parameter("boots","Feet" in str(node.name))
				node.set_surface_override_material(i,mat)
			elif source is StandardMaterial3D:
				var mat=source.duplicate();mat.roughness=0.87
				if "Hair" in source.resource_name:mat.albedo_color=Color("38332b")
				node.set_surface_override_material(i,mat)
	for child in node.get_children():_dress(child,color)
func _add_tactical_equipment(color):
	Sleeves.build(self,UNIFORM)
	face_detail=preload("res://scripts/field_face.gd").new();face_detail.build(self)
	super._add_tactical_equipment(color)
	weapon.mesh=preload("res://scripts/field_rifle.gd").make_mesh();weapon.material_override=null
	var bounds=weapon.mesh.get_aabb();_rifle_ratio=.85/bounds.size.x;_rifle_center=bounds.get_center()
func _two_hand_aim():
	if civilian or hands_busy or _interaction!="" or not is_instance_valid(weapon):return
	rifle_pose.solve(self)

func _anchor(bone_name:String) -> Node3D:
	# Equipment is authored in bind space. Using the sampled idle pose here
	# double-transforms it and makes a helmet drift behind a turning head.
	var attachment=BoneAttachment3D.new();attachment.bone_name=bone_name;skeleton.add_child(attachment)
	var reference=Node3D.new();attachment.add_child(reference)
	reference.transform=(skeleton.global_transform*skeleton.get_bone_global_rest(skeleton.find_bone(bone_name))).affine_inverse()*global_transform
	return reference

func pose(data:Dictionary,dt:float,selected=false,paused=false):
	var task=str(data.get("task",""))
	hands_busy=data.get("interacting",false) or data.get("reload",0)>0 or "治疗" in task or "救治" in task or "修理" in task
	if not paused:rifle_pose.update(self,dt)
	super.pose(data,dt,selected,paused)
	if face_detail!=null:face_detail.update(dt,paused)
	if not is_infected and not civilian and hands_busy and not _dying:weapon.visible=false
