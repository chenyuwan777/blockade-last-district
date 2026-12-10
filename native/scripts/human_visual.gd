extends "res://scripts/actor_visual.gd"

const ADULTS = [preload("res://assets/characters/adult/Adult_Male.gltf"),preload("res://assets/characters/adult/Adult_Female.gltf")]
const ZOMBIES = [preload("res://assets/characters/adult/zombie_rotten_suit.glb"),preload("res://assets/characters/adult/zombie_cop.glb"),preload("res://assets/characters/adult/zombie_chef.glb"),preload("res://assets/characters/adult/zombie_runner.glb"),preload("res://assets/characters/adult/zombie_brute.glb")]
var civilian = false
var _rifle_ratio = 1.0
var _rifle_center = Vector3.ZERO
var _interaction = ""

func setup(infected: bool, color: Color, kind = "infantry", variant = 0):
	is_infected=infected
	civilian=kind=="civilian"
	role=kind
	_visual_rng.seed=18631+variant*127
	size_scale=1.12 if kind=="brute" else 1.0
	var source=ZOMBIES[4 if kind=="brute" else 3 if kind=="runner" else variant%3] if infected else ADULTS[variant%2 if civilian else 0]
	model=source.instantiate()
	add_child(model)
	skeleton=model.find_child("Skeleton3D",true,false)
	animation=model.find_child("AnimationPlayer",true,false)
	if infected: _normalize_zombie_rig()
	animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var names={"Idle":"Zombie Idle","Walk":"Zombie Shamble","Run_Arms":"Zombie Reach","Idle_Attack":"Zombie Attack","Run_Attack":"Zombie Attack"} if infected else {"Idle":"Idle_Loop","Walk":"Walk_Loop","Run_Gun":"Jog_Fwd_Loop","Run_Shoot":"Jog_Fwd_Loop","Run_Arms":"Sprint_Loop","Idle_Shoot":"Pistol_Aim_Neutral","Duck":"Fixing_Kneeling","HitReact":"Hit_Chest","Death":"Death01","Reload":"Pistol_Reload","Search":"PickUp_Table","Work":"Interact","Sit":"Sitting_Idle_Loop"}
	var library=animation.get_animation_library("")
	for alias in names:
		var source_name=names[alias] if animation.has_animation(names[alias]) else str(names[alias]).trim_suffix("_Loop")
		if animation.has_animation(source_name) and not animation.has_animation(alias):
			var clip=animation.get_animation(source_name).duplicate()
			clip.loop_mode=Animation.LOOP_LINEAR if alias in ["Idle","Walk","Run_Gun","Run_Shoot","Run_Arms","Duck","Sit"] else Animation.LOOP_NONE
			library.add_animation(alias,clip)
	if not animation.has_animation("Death"):
		var death=Animation.new()
		death.length=0.85
		library.add_animation("Death",death)
	model.scale=Vector3.ONE*size_scale
	if infected:
		var boxes: Array[AABB]=[]
		preload("res://scripts/asset_library.gd")._collect_bounds(model,Transform3D.IDENTITY,boxes)
		if not boxes.is_empty():
			var bounds=boxes[0]
			for box in boxes:bounds=bounds.merge(box)
			model.scale*= (1.95 if kind=="brute" else 1.74)/maxf(bounds.size.y,0.1)
	if not infected: _dress(model,color)
	_make_marker(color)
	_play("Idle",0)
	animation.advance(0.01+variant*0.071)
	if not infected and not civilian: _add_tactical_equipment(color)
	_add_wound_detail()
	clock=variant*0.37
	set_process(false)

func _normalize_zombie_rig():
	var mapping={"mixamorig_Hips":"Hips","mixamorig_Spine2":"Torso","mixamorig_Head":"Head_2","mixamorig_LeftArm":"UpperArm.L","mixamorig_RightArm":"UpperArm.R","mixamorig_LeftForeArm":"LowerArm.L","mixamorig_RightForeArm":"LowerArm.R","mixamorig_LeftHand":"Index1.L","mixamorig_RightHand":"Index1.R"}
	var actual={}
	for i in range(skeleton.get_bone_count()):
		var old=skeleton.get_bone_name(i)
		var key=old.replace(":","_")
		if mapping.has(key):
			actual[old]=mapping[key]
			skeleton.set_bone_name(i,mapping[key])
	_rename_skin_binds(model,actual)
	# Imported animation resources are shared; duplicate before rewriting tracks.
	var old_lib=animation.get_animation_library("")
	var lib=AnimationLibrary.new()
	for name in old_lib.get_animation_list():
		var clip=old_lib.get_animation(name).duplicate()
		for i in range(clip.get_track_count()):
			var path=clip.track_get_path(i)
			if path.get_subname_count()>0 and actual.has(str(path.get_subname(0))):
				clip.track_set_path(i,NodePath(str(path.get_concatenated_names())+":"+actual[str(path.get_subname(0))]))
		lib.add_animation(name,clip)
	animation.remove_animation_library("")
	animation.add_animation_library("",lib)

func _rename_skin_binds(node, mapping):
	if node is MeshInstance3D and node.skin!=null:
		var skin=node.skin.duplicate()
		for i in range(skin.get_bind_count()):
			var name=str(skin.get_bind_name(i))
			if mapping.has(name):skin.set_bind_name(i,mapping[name])
		node.skin=skin
	for child in node.get_children():_rename_skin_binds(child,mapping)

func _dress(node,color):
	if node is MeshInstance3D:
		for i in range(node.mesh.get_surface_count()):
			var original=node.mesh.surface_get_material(i)
			if original is StandardMaterial3D and ("Hair" in original.resource_name or "Eyebrow" in str(node.name)):
				var hair=original.duplicate()
				hair.albedo_color=Color("42342b")
				node.set_surface_override_material(i,hair)
			if original is StandardMaterial3D and "Peasant" in original.resource_name:
				var mat=ShaderMaterial.new()
				mat.shader=preload("res://assets/characters/adult/cloth.gdshader")
				mat.set_shader_parameter("cloth_texture",original.albedo_texture)
				mat.set_shader_parameter("normal_texture",original.normal_texture)
				var fabric=color if civilian else Color("5a6754")
				if "Legs" in str(node.name):fabric=Color("48505a") if civilian else Color("4a5547")
				if "Feet" in str(node.name):fabric=Color("33352e")
				mat.set_shader_parameter("fabric_color",fabric)
				node.set_surface_override_material(i,mat)
	for child in node.get_children(): _dress(child,color)

func _anchor(bone_name: String) -> Node3D:
	var attach=BoneAttachment3D.new()
	attach.bone_name=bone_name
	skeleton.add_child(attach)
	var reference=Node3D.new()
	attach.add_child(reference)
	var bone=skeleton.find_bone(bone_name)
	reference.transform=(skeleton.global_transform*skeleton.get_bone_global_pose(bone)).affine_inverse()*global_transform
	return reference

func _add_tactical_equipment(color):
	preload("res://scripts/equipment_visual.gd").new().build(self,color)
	# Reuse the licensed rifle mesh, fit it to a human-sized 85 cm weapon.
	var reference=SOLDIER.instantiate()
	var original=reference.find_child("AK",true,false)
	weapon=MeshInstance3D.new()
	weapon.mesh=original.mesh
	var bounds=weapon.mesh.get_aabb()
	_rifle_ratio=0.85/bounds.size.x
	_rifle_center=bounds.get_center()
	weapon.material_override=_material(Color("333a36"),0.35,0.66)
	add_child(weapon)
	reference.free()
	flash=MeshInstance3D.new()
	var spark=SphereMesh.new()
	spark.radius=0.035
	spark.height=0.13
	flash.mesh=spark
	flash.rotation.x=PI/2
	flash.material_override=_material(Color("f1c782"))
	flash.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.visible=false
	add_child(flash)

func _apply_proportions():
	if is_infected:
		var head=skeleton.find_bone("Head_2")
		if head>=0:skeleton.set_bone_pose_scale(head,Vector3.ONE*(0.88 if role=="brute" else 0.80))

func _play(clip: String, blend=0.16):
	if not is_infected:
		if civilian and clip in ["Run_Gun","Run_Shoot"]: clip="Run_Arms"
		if _interaction!="" and not moving and clip not in ["Death","HitReact"]: clip=_interaction
	super._play(clip,blend)

func _two_hand_aim():
	if civilian or not is_instance_valid(weapon):return
	_aim_arm("R",global_transform*Vector3(0.10,1.28,0.25),global_transform*Vector3(0.45,1.02,0.0))
	_aim_arm("L",global_transform*Vector3(0.10,1.29,0.56),global_transform*Vector3(-0.40,1.02,0.18))
	var aim=Basis(Vector3.UP,-PI/2).scaled(Vector3(_rifle_ratio,_rifle_ratio*0.68,_rifle_ratio))
	weapon.transform=Transform3D(aim,Vector3(0.10,1.32,0.40)-aim*_rifle_center)
	flash.position=Vector3(0.10,1.32,0.84)

func pose(data: Dictionary,dt: float,selected=false,paused=false):
	var aid=str(data.get("medical_pose",""))
	_interaction="Duck" if aid in ["kneel","wounded"] else "Search" if aid=="pack" or data.get("interacting",false) else "Reload" if data.get("reload",0)>0 else ""
	super.pose(data,dt,selected,paused)
	if not is_infected and not civilian and not _dying:
		weapon.visible=not data.get("interacting",false)
		if weapon.visible:_two_hand_aim()
	if civilian: marker.visible=false

func _ground_height(data: Dictionary) -> float:
	# Adult meshes have their foot soles at Y=0; the former characters did not.
	if data.get("building_id","")!="":return 0.40
	return 0.17 if data.get("surface","")=="sidewalk" else 0.0

func _process(delta):
	super._process(delta)
	if is_infected and _dying:
		model.rotation.x=lerpf(0,PI*0.49,smoothstep(0,0.85,_death_time))
