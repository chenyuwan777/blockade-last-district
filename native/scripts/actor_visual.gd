extends Node3D
class_name ActorVisual

# Quaternius CC0 meshes include a 43-bone rig and authored animation clips.
# Simulation remains authoritative for movement, floor height and combat timing.
const SOLDIER = preload("res://assets/characters/Character_Soldier.gltf")
const INFECTED = preload("res://assets/characters/Zombie.glb")
const INFECTED_MATERIAL = preload("res://assets/characters/infected.gdshader")
const WEAPONS = ["AK", "GrenadeLauncher", "Knife_1", "Knife_2", "Pistol", "Revolver", "Revolver_Small", "RocketLauncher", "ShortCannon", "Shotgun", "Shovel", "SMG", "Sniper", "Sniper_2"]

var model: Node3D
var skeleton: Skeleton3D
var animation: AnimationPlayer
var weapon: MeshInstance3D
var flash: MeshInstance3D
var marker: MeshInstance3D
var is_infected = false
var size_scale = 1.0
var moving = false
var role = "infantry"
var clock = 0.0
var last_shot = 0.0
var current_clip = ""
var _previous = Vector3.ZERO
var _placed = false
var _movement_grace = 0.0
var _motion_speed = 0.0
var _attack_grace = 0.0
var _dying = false
var _death_time = 0.0
var _death_length = 0.8
var _bone_base = {}
var _last_hp = -1.0
var _last_flash = 0.0
var _hit_time = 0.0
var _hit_strength = 0.0
var _hit_side = 1.0
# The apartment's infected actors receive explicit contacts, including the
# lethal one. Only legacy actors have to infer a hit from the health delta.
var contact_driven = false
var _recoil_time = 0.0
var _melee_time = 0.0
var _shot_cooldown = 0.0
var _paused = false
var _brows: Array = []
var _muzzle_light: OmniLight3D
var _particle_display: MultiMeshInstance3D
var _particles: Array = []
var _visual_rng = RandomNumberGenerator.new()
var _wound_marks: Array = []
var _wound_level = 0
var _step_distance = 0.0
var _step_side = -1.0
var _wet_steps = 0
var _weapon_source_transform = Transform3D.IDENTITY
var _armor_plates: Array = []
var _rank_marks: Array = []
const PARTICLE_LIMIT = 16

func _material(color: Color, metal = 0.0, rough = 0.85) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m

func _box(parent: Node3D, p: Vector3, size: Vector3, material) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	n.mesh = mesh
	n.position = p
	n.material_override = material
	parent.add_child(n)
	return n

func setup(infected: bool, color: Color, kind = "infantry", variant = 0):
	is_infected = infected
	role = kind
	_visual_rng.seed = 18631 + variant * 127
	size_scale = 1.3 if infected and kind == "brute" else 0.94 if infected and kind == "runner" else 1.0
	model = (INFECTED if infected else SOLDIER).instantiate()
	model.scale = Vector3.ONE * (1.4 if infected else 0.87) * size_scale
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false)
	animation = model.find_child("AnimationPlayer", true, false)
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in animation.get_animation_list():
		var source = animation.get_animation(clip)
		if clip in ["Idle", "Walk", "Run", "Run_Arms", "Run_Gun", "Run_Shoot", "Walk_Shoot", "Idle_Shoot", "Idle_Attack"]:
			source.loop_mode = Animation.LOOP_LINEAR
	_configure_meshes(model, color, variant)
	if not infected:
		_add_equipment(color, kind)
		_add_face_detail()
	_make_marker(color)
	_play("Idle", 0)
	animation.advance(0.01 + variant * 0.071)
	_apply_proportions()
	_add_wound_detail()
	clock = variant * 0.37
	set_process(false)

func _configure_meshes(node: Node, color: Color, variant: int):
	if node is MeshInstance3D:
		if str(node.name) in WEAPONS:
			node.visible = not is_infected and str(node.name) == "AK"
			if node.visible:
				weapon = node
				_weapon_source_transform = weapon.transform
				for i in range(node.mesh.get_surface_count()):
					var gun_original = node.mesh.surface_get_material(i)
					if gun_original is StandardMaterial3D:
						var gun_material = gun_original.duplicate()
						gun_material.albedo_color = Color("685743") if "Wood" in gun_original.resource_name else Color("48504e")
						gun_material.roughness = 0.72
						gun_material.metallic = 0.15
						node.set_surface_override_material(i, gun_material)
				var spark = SphereMesh.new()
				spark.radius = 0.15
				spark.height = 0.3
				spark.radial_segments = 8
				spark.rings = 4
				flash = MeshInstance3D.new()
				flash.mesh = spark
				flash.scale = Vector3(2.6, 0.65, 0.65)
				flash.position = Vector3(2.52, -0.01, 0)
				flash.material_override = _material(Color("ffd99a"))
				flash.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flash.visible = false
				node.add_child(flash)
				_muzzle_light = OmniLight3D.new()
				_muzzle_light.position = flash.position
				_muzzle_light.light_color = Color("ffc487")
				_muzzle_light.light_energy = 1.1
				_muzzle_light.omni_range = 2.2
				_muzzle_light.visible = false
				node.add_child(_muzzle_light)
		elif node.mesh:
			for i in range(node.mesh.get_surface_count()):
				var original = node.mesh.surface_get_material(i)
				if original is StandardMaterial3D:
					if is_infected and original.albedo_texture != null:
						var infected_mat = ShaderMaterial.new()
						infected_mat.shader = INFECTED_MATERIAL
						infected_mat.set_shader_parameter("atlas_tex", original.albedo_texture)
						infected_mat.set_shader_parameter("tint", [Color("adb8ac"),Color("b2aca5"),Color("a9b3b0"),Color("aaa1a6")][variant % 4])
						node.set_surface_override_material(i, infected_mat)
						continue
					var mat = original.duplicate()
					var name_key = original.resource_name
					if name_key == "Character_Main": mat.albedo_color = color
					elif name_key == "Pants": mat.albedo_color = color.darkened(0.16)
					elif name_key == "Skin":
						mat.albedo_color = Color("9baba0") if is_infected else [Color("ac8b70"),Color("795a46"),Color("bd9a7e"),Color("cbb09a")][variant % 4]
					elif is_infected and name_key == "Enemy_Red": mat.albedo_color = [Color("584747"),Color("465153"),Color("5d6052"),Color("635747")][variant % 4]
					elif not is_infected and name_key in ["Grey", "Grey2", "LightGrey"]: mat.albedo_color = color.darkened(0.14)
					mat.roughness = 0.88
					node.set_surface_override_material(i, mat)
	for child in node.get_children():
		if child != flash:
			_configure_meshes(child, color, variant)

func _add_equipment(color: Color, kind: String):
	var pack = BoneAttachment3D.new()
	pack.bone_name = "Torso"
	skeleton.add_child(pack)
	var fabric = _material(color.darkened(0.3))
	var strap = _material(Color("333b39"))
	_box(pack, Vector3(0, 0.05, -0.27), Vector3(0.46, 0.46, 0.22), fabric)
	_box(pack, Vector3(0, -0.14, -0.4), Vector3(0.36, 0.16, 0.09), strap)
	for x in [-0.13, 0.13]:
		_box(pack, Vector3(x, 0.04, -0.395), Vector3(0.035, 0.42, 0.025), strap)
	if kind == "medic":
		# Plain aid identifier, attached to the backpack and moving with the torso.
		var white = _material(Color("d5d3c2"))
		_box(pack, Vector3(0, 0.11, -0.395), Vector3(0.23, 0.085, 0.026), white)
	if kind == "engineer":
		_box(pack, Vector3(0.29, -0.03, -0.25), Vector3(0.08, 0.48, 0.08), _material(Color("aaa18a"), 0.35))

func _make_marker(color: Color):
	var ring = TorusMesh.new()
	ring.inner_radius = 0.48
	ring.outer_radius = 0.54
	ring.rings = 24
	ring.ring_segments = 8
	marker = MeshInstance3D.new()
	marker.mesh = ring
	marker.position.y = 0.025
	marker.material_override = _material(color.lightened(0.25))
	marker.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible = false
	add_child(marker)

func _add_face_detail():
	# The source has no facial blendshapes: these small brows follow the head bone.
	var face = BoneAttachment3D.new()
	face.bone_name = "Head_2"
	skeleton.add_child(face)
	for side in [-1.0, 1.0]:
		var brow = _box(face, Vector3(side * 0.155, 0.385, 0.255), Vector3(0.145, 0.027, 0.026), _material(Color("26302b")))
		brow.rotation.z = side * 0.06
		_brows.append(brow)

func _add_wound_detail():
	var attachment = BoneAttachment3D.new()
	attachment.bone_name = "Torso"
	skeleton.add_child(attachment)
	var bone = skeleton.find_bone("Torso")
	var bone_world = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var desired_points = [Vector3(-0.13,1.06,0.28), Vector3(0.12,0.97,0.28), Vector3(0.04,1.18,0.25)]
	for i in range(desired_points.size()):
		var stain = MeshInstance3D.new()
		var shape = SphereMesh.new()
		shape.radius = 0.5
		shape.height = 1.0
		shape.radial_segments = 8
		shape.rings = 4
		stain.mesh = shape
		stain.material_override = _material(Color("5b3032"))
		attachment.add_child(stain)
		var offset = desired_points[i] * (0.85 if is_infected else 1.0)
		stain.transform = bone_world.affine_inverse() * global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3(0.09,0.13,0.016)), offset)
		stain.visible = false
		_wound_marks.append(stain)

func _status_attachment() -> Dictionary:
	var attachment = BoneAttachment3D.new()
	attachment.bone_name = "Torso"
	skeleton.add_child(attachment)
	var bone = skeleton.find_bone("Torso")
	return {"node":attachment, "inverse":(skeleton.global_transform * skeleton.get_bone_global_pose(bone)).affine_inverse() * global_transform}

func _update_status_detail(data: Dictionary):
	if is_infected:
		var armor = float(data.get("armor", 0.0))
		if armor > 0 and _armor_plates.is_empty():
			var anchor = _status_attachment()
			var locations = [Vector3(0,1.02,0.22),Vector3(-0.31,1.14,0.06),Vector3(0.31,1.14,0.06)]
			var sizes = [Vector3(0.30,0.25,0.075),Vector3(0.22,0.10,0.21),Vector3(0.22,0.10,0.21)]
			for i in range(locations.size()):
				var plate = MeshInstance3D.new()
				var shape = PrismMesh.new()
				shape.size = Vector3.ONE
				plate.mesh = shape
				plate.material_override = _material(Color("555c52"), 0.0, 0.97)
				anchor.node.add_child(plate)
				var tilt = -0.12 if i == 1 else 0.12 if i == 2 else 0.0
				plate.transform = anchor.inverse * Transform3D(Basis(Vector3.FORWARD,tilt).scaled(sizes[i]*size_scale), locations[i]*size_scale)
				_armor_plates.append(plate)
		for i in range(_armor_plates.size()):
			_armor_plates[i].visible = armor > 0 and (i == 0 or armor >= 0.18)
	else:
		var rank = int(data.get("rank", 0))
		if rank >= 2 and _rank_marks.is_empty():
			var anchor = _status_attachment()
			for i in range(3):
				var stripe = MeshInstance3D.new()
				stripe.mesh = BoxMesh.new()
				stripe.material_override = _material(Color("baa675"))
				anchor.node.add_child(stripe)
				stripe.transform = anchor.inverse * Transform3D(Basis.IDENTITY.scaled(Vector3(0.16,0.025,0.018)),Vector3(0,1.07-i*0.045,-0.32))
				_rank_marks.append(stripe)
		for i in range(_rank_marks.size()):
			_rank_marks[i].visible = rank >= 2 and i < clampi(rank-1,1,3)

func _play(clip: String, blend = 0.16):
	if clip == current_clip or not animation.has_animation(clip):
		return
	current_clip = clip
	animation.play(clip, blend)

func _offset_bone(name_key: String, offset: Quaternion):
	var bone = skeleton.find_bone(name_key)
	if bone < 0: return
	var base = skeleton.get_bone_pose_rotation(bone)
	if not _bone_base.has(bone):
		_bone_base[bone] = base
	skeleton.set_bone_pose_rotation(bone, base * offset)

func _apply_proportions():
	# Scale the whole head joint, including skin and helmet attachments together.
	if not is_infected:
		var head_bone = skeleton.find_bone("Head_2")
		if head_bone >= 0:
			skeleton.set_bone_pose_scale(head_bone, Vector3.ONE * 0.84)

func pose(data: Dictionary, dt: float, selected = false, paused = false):
	_paused = paused
	var p = data.get("pos", Vector2.ZERO)
	var ground = _ground_height(data)
	var height = float(data.get("elevation", float(data.get("floor", 0)) * 3.4))
	var target = Vector3(p.x, height + ground, p.y)
	var displacement = target - _previous if _placed else Vector3.ZERO
	var horizontal_speed = Vector2(displacement.x, displacement.z).length() / maxf(dt, 0.001)
	if displacement.length() > 0.005 and _placed:
		_movement_grace = 0.13
	_movement_grace = maxf(0, _movement_grace - dt)
	_motion_speed = lerpf(_motion_speed, horizontal_speed, minf(dt * 7, 1))
	moving = _movement_grace > 0
	_previous = target
	_placed = true
	position = target
	var facing_goal = lerp_angle(rotation.y, float(data.get("heading", rotation.y)), minf(dt * 14, 1))
	# During a handover the outgoing guard loses the post one tick before
	# the walk course starts. Keep the same body turn budget through the gap.
	var departing = data.has("course") or data.has("relieving")
	rotation.y = data.get("visual_yaw", rotate_toward(rotation.y, facing_goal, dt * 6.4) if departing else facing_goal)
	_update_status_detail(data)
	var hp = float(data.get("hp", 1))
	var max_hp = maxf(float(data.get("max_hp", 100)), 1)
	var hurt = not contact_driven and not data.has("reaction") and _last_hp >= 0 and hp < _last_hp - 0.01
	if hurt:
		_hit_time = 0.4
		_hit_strength = clampf((_last_hp - hp) / max_hp * 3.5, 0.35, 1.0)
		_hit_side *= -1
		_spawn_hit_spray()
		_wound_level = mini(3, _wound_level + 1)
		for i in range(_wound_marks.size()):
			_wound_marks[i].visible = i < _wound_level
	_last_hp = hp
	if not paused and _placed and moving:
		_step_distance += Vector2(displacement.x, displacement.z).length()
		if _step_distance >= 0.85:
			_step_distance = fmod(_step_distance, 0.85)
			_surface_step(str(data.get("surface", "asphalt")))
	marker.visible = selected and not is_infected and data.get("hp", 0) > 0
	if data.get("hp", 1) <= 0 and not _dying:
		die()
	if _dying:
		return
	var task = str(data.get("task", ""))
	var reloading = float(data.get("reload", 0)) > 0
	var tending = "治疗" in task or "救治" in task or "修理" in task
	var attack_flash = float(data.get("attack_flash", 0))
	if is_infected and attack_flash > 0.10 and attack_flash > _last_flash + 0.015 and not hurt:
		_melee_time = 0.84
	elif not is_infected and attack_flash > 0:
		_attack_grace = 0.35
	_last_flash = attack_flash
	if not paused:
		clock += dt
		_attack_grace = maxf(0, _attack_grace - dt)
		last_shot = maxf(0, last_shot - dt)
		_shot_cooldown = maxf(0, _shot_cooldown - dt)
		_recoil_time = maxf(0, _recoil_time - dt)
		_hit_time = maxf(0, _hit_time - dt)
		_melee_time = maxf(0, _melee_time - dt)
	var firing = _attack_grace > 0 and not reloading
	var clip = "Idle"
	if is_infected:
		clip = "Run_Attack" if _melee_time > 0 and moving else "Idle_Attack" if _melee_time > 0 else "Run_Arms" if moving and role == "runner" else "Walk" if moving else "Idle"
	elif reloading:
		clip = "Idle"
	elif tending and not moving:
		clip = "Duck"
	elif moving:
		clip = "Run_Shoot" if firing else "Run_Gun" if _motion_speed > 2.8 else "Walk"
	elif firing:
		clip = "Idle_Shoot"
	if _hit_time > 0.12 and not moving and animation.has_animation("HitReact"):
		clip = "HitReact"
	_play(clip)
	for bone in _bone_base:
		skeleton.set_bone_pose_rotation(bone, _bone_base[bone])
	_bone_base.clear()
	if is_instance_valid(weapon):
		weapon.transform = _weapon_source_transform
	if not paused:
		var rate = clampf(_motion_speed / (3.8 if clip.begins_with("Run") else 2.0), 0.65, 1.45) if moving else 1.0
		if clip in ["Idle_Attack", "Run_Attack"]: rate = 1.9
		animation.advance(dt * rate)
	_apply_proportions()
	if reloading:
		# This pack has no reload clip. Layer a magazine-hand gesture on its real rig.
		_offset_bone("LowerArm.L", Quaternion(Vector3.RIGHT, -0.45 + sin(clock * 6) * 0.13))
		_offset_bone("UpperArm.R", Quaternion(Vector3.FORWARD, -0.18))
	if tending:
		_offset_bone("LowerArm.L", Quaternion(Vector3.RIGHT, sin(clock * 5) * 0.2))
	_apply_combat_gestures(hp / max_hp, firing)
	if not is_infected and firing and not reloading and not tending:
		_two_hand_aim()
	if is_instance_valid(flash): flash.visible = last_shot > 0 and not paused and not reloading
	if is_instance_valid(_muzzle_light): _muzzle_light.visible = last_shot > 0.015 and not paused and not reloading

func _ground_height(data: Dictionary) -> float:
	return 0.48 if data.get("building_id", "") != "" else 0.13

func _apply_combat_gestures(health_ratio: float, firing: bool):
	var recoil = sin(clampf(_recoil_time / 0.14, 0, 1) * PI)
	var impact = sin(clampf(_hit_time / 0.4, 0, 1) * PI) * _hit_strength
	var lunge = sin(clampf(_melee_time / 0.84, 0, 1) * PI)
	var wounded = clampf((0.6 - health_ratio) / 0.6, 0, 1)
	# Cosmetic movement stays inside the actor; simulation coordinates never change.
	model.position = Vector3(_hit_side * impact * 0.075, -impact * 0.035, lunge * 0.18 - recoil * 0.045 - impact * 0.08)
	model.rotation.z = _hit_side * impact * 0.13 + sin(clock * 7) * wounded * (0.028 if moving else 0.008)
	model.rotation.x = lunge * 0.18 + wounded * 0.035
	_offset_bone("Torso", Quaternion(Vector3.RIGHT, recoil * -0.075 + impact * -0.1 + wounded * 0.07))
	_offset_bone("LowerArm.L", Quaternion(Vector3.RIGHT, -impact * 0.38))
	_offset_bone("UpperArm.R", Quaternion(Vector3.RIGHT, recoil * -0.09))
	var head_name = "Head" if is_infected else "Head_2"
	_offset_bone(head_name, Quaternion(Vector3.RIGHT, recoil * 0.09 - (0.045 if firing else 0.0)) * Quaternion(Vector3.FORWARD, _hit_side * impact * 0.12))
	if wounded > 0 and moving:
		_offset_bone("Hips", Quaternion(Vector3.FORWARD, sin(clock * 7) * wounded * 0.04))
	for i in range(_brows.size()):
		var side = -1.0 if i == 0 else 1.0
		_brows[i].rotation.z = side * (0.06 + (0.22 if firing else 0.0) + impact * 0.16)
		_brows[i].position.y = 0.385 - (0.018 if firing else 0.0) - impact * 0.012

func _set_global_bone_rotation(bone: int, desired: Quaternion):
	if not _bone_base.has(bone):
		_bone_base[bone] = skeleton.get_bone_pose_rotation(bone)
	var parent = skeleton.get_bone_parent(bone)
	var parent_rotation = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	skeleton.set_bone_pose_rotation(bone, parent_rotation.inverse() * desired)

func _aim_arm(side: String, target_world: Vector3, pole_world: Vector3):
	var upper = skeleton.find_bone("UpperArm." + side)
	var lower = skeleton.find_bone("LowerArm." + side)
	var hand = skeleton.find_bone("Index1." + side)
	if upper < 0 or lower < 0 or hand < 0: return
	var inverse = skeleton.global_transform.affine_inverse()
	var target = inverse * target_world
	var pole = inverse * pole_world
	var shoulder_pose = skeleton.get_bone_global_pose(upper)
	var elbow_pose = skeleton.get_bone_global_pose(lower)
	var hand_pose = skeleton.get_bone_global_pose(hand)
	var shoulder = shoulder_pose.origin
	var upper_length = shoulder.distance_to(elbow_pose.origin)
	var lower_length = elbow_pose.origin.distance_to(hand_pose.origin)
	var direction = (target - shoulder).normalized()
	var distance = clampf(shoulder.distance_to(target), absf(upper_length-lower_length)+0.01, upper_length+lower_length-0.01)
	var bend = pole - shoulder
	bend = (bend - direction * bend.dot(direction)).normalized()
	var cosine = clampf((upper_length*upper_length + distance*distance - lower_length*lower_length) / (2*upper_length*distance), -1, 1)
	var wanted_elbow = shoulder + direction * upper_length * cosine + bend * upper_length * sqrt(maxf(0,1-cosine*cosine))
	var upper_turn = Quaternion((elbow_pose.origin-shoulder).normalized(), (wanted_elbow-shoulder).normalized())
	_set_global_bone_rotation(upper, upper_turn * shoulder_pose.basis.get_rotation_quaternion())
	elbow_pose = skeleton.get_bone_global_pose(lower)
	hand_pose = skeleton.get_bone_global_pose(hand)
	var lower_turn = Quaternion((hand_pose.origin-elbow_pose.origin).normalized(), (target-elbow_pose.origin).normalized())
	_set_global_bone_rotation(lower, lower_turn * elbow_pose.basis.get_rotation_quaternion())

func _two_hand_aim():
	# Constrain both arm chains to the rifle instead of the source pack's one-hand pose.
	var chest_motion = model.position
	_aim_arm("R", global_transform * (Vector3(0.18,1.14,0.32)+chest_motion), global_transform * Vector3(0.55,0.87,0.1))
	var hand = skeleton.find_bone("Index1.R")
	var hand_world = skeleton.global_transform * skeleton.get_bone_global_pose(hand)
	var wanted_basis = (global_basis * Basis(Vector3.UP,-PI/2)).scaled(_weapon_source_transform.basis.get_scale()*model.scale.x)
	weapon.basis = hand_world.basis.inverse() * wanted_basis
	var origin = hand_world * weapon.position
	var grip = origin + wanted_basis * Vector3(0.68,-0.14,0.04)
	_aim_arm("L", grip, global_transform * Vector3(-0.5,0.9,0.25))

func shoot():
	if _dying or is_infected or _shot_cooldown > 0 or _paused: return
	last_shot = 0.055
	_shot_cooldown = 0.14
	_recoil_time = 0.14
	_attack_grace = 0.35
	_spawn_casing()

func die():
	if _dying: return
	if is_infected and not contact_driven and _last_hp > 0:
		# Fatal enemies are removed from simulation before another pose update.
		_spawn_hit_spray()
		_last_hp = 0
	_dying = true
	marker.visible = false
	if is_instance_valid(flash): flash.visible = false
	if is_instance_valid(_muzzle_light): _muzzle_light.visible = false
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	for bone in _bone_base:
		skeleton.set_bone_pose_rotation(bone, _bone_base[bone])
	_bone_base.clear()
	_play("Death", 0.08)
	_death_time = 0
	_death_length = animation.get_animation("Death").length
	set_process(true)

func _process(delta):
	if _paused: return
	_tick_particles(minf(delta, 0.08))
	if _dying and _death_time < _death_length:
		animation.advance(minf(delta, 0.08))
		_apply_proportions()
		_death_time += minf(delta, 0.08)
	elif _particles.is_empty():
		set_process(false)

func _ensure_particles():
	if is_instance_valid(_particle_display): return
	_particle_display = MultiMeshInstance3D.new()
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var speck = SphereMesh.new()
	speck.radius = 0.5
	speck.height = 1.0
	speck.radial_segments = 8
	speck.rings = 4
	batch.mesh = speck
	batch.instance_count = PARTICLE_LIMIT
	batch.visible_instance_count = 0
	_particle_display.multimesh = batch
	var mat = _material(Color.WHITE, 0.1, 0.75)
	mat.vertex_color_use_as_albedo = true
	_particle_display.material_override = mat
	_particle_display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_particle_display)
	_particle_display.top_level = true
	_particle_display.global_transform = Transform3D.IDENTITY

func _add_particle(point: Vector3, velocity: Vector3, color: Color, dimensions: Vector3, life: float, bounce: bool, kind = "debris"):
	_ensure_particles()
	if _particles.size() >= PARTICLE_LIMIT:
		_particles.pop_front()
	_particles.append({"position":point, "velocity":velocity, "color":color, "size":dimensions, "life":life, "max_life":life,
		"rotation":Vector3(_visual_rng.randf()*TAU, _visual_rng.randf()*TAU, 0), "spin":Vector3(8, 13, 7), "floor":global_position.y + 0.015, "bounce":bounce, "kind":kind})
	set_process(true)

func _spawn_casing():
	if not is_instance_valid(weapon): return
	var source = weapon.global_transform * Vector3(0.4, 0.05, 0.2)
	var velocity = global_basis * Vector3(_visual_rng.randf_range(0.9,1.5), _visual_rng.randf_range(1.0,1.8), -0.3)
	_add_particle(source, velocity, Color("ac8952"), Vector3(0.028,0.075,0.028), 1.8, true)

func _spawn_hit_spray(contact = null):
	for i in range(4):
		var direction = global_basis * Vector3(_visual_rng.randf_range(-0.7,0.7), _visual_rng.randf_range(0.25,0.9), -_visual_rng.randf_range(0.4,1.2))
		var point = global_position + Vector3(0,1.05 * size_scale,0)
		if contact != null:
			point = contact.to
			direction = direction * .31 + contact.normal * .54 + Vector3.UP * .22
		_add_particle(point, direction, Color("63343a"), Vector3.ONE * _visual_rng.randf_range(0.017,0.032), 0.85, false, "blood")

func _surface_step(surface: String):
	_step_side *= -1
	var foot = global_position + global_basis * Vector3(_step_side * 0.16,0.025,0.04)
	if surface == "puddle":
		_wet_steps = 4
		for i in range(3):
			_add_particle(foot, Vector3(_visual_rng.randf_range(-0.3,0.3),_visual_rng.randf_range(0.3,0.65),_visual_rng.randf_range(-0.25,0.25)), Color("82999d"), Vector3(0.025,0.055,0.025), 0.33, false, "water")
	elif surface == "rubble":
		for i in range(2):
			_add_particle(foot, Vector3(_visual_rng.randf_range(-0.22,0.22),0.35,_visual_rng.randf_range(-0.2,0.2)), Color("82766a"), Vector3.ONE * 0.025, 0.45, false)
	if _wet_steps > 0 and surface != "puddle":
		_wet_steps -= 1
		_add_particle(foot, Vector3.ZERO, Color("344344"), Vector3(0.12,0.005,0.23), 3.5, false, "footprint")
		var mark = _particles.back()
		mark.position.y = mark.floor
		mark.rotation = Vector3(0,rotation.y,0)
		mark.spin = Vector3.ZERO

func _tick_particles(dt: float):
	if not is_instance_valid(_particle_display): return
	for i in range(_particles.size()-1,-1,-1):
		var p = _particles[i]
		p.life -= dt
		if p.life <= 0:
			_particles.remove_at(i)
			continue
		p.velocity.y -= 9.8 * dt
		p.position += p.velocity * dt
		p.rotation += p.spin * dt
		if p.position.y <= p.floor:
			p.position.y = p.floor
			if p.kind == "blood":
				p.kind = "stain"
				p.size = Vector3(_visual_rng.randf_range(0.065,0.11),0.005,_visual_rng.randf_range(0.06,0.13))
				p.rotation = Vector3(0,_visual_rng.randf()*TAU,0)
				p.spin = Vector3.ZERO
				p.velocity = Vector3.ZERO
				p.life = 7.0
			elif p.bounce:
				p.velocity = Vector3(p.velocity.x * 0.32, absf(p.velocity.y) * 0.2, p.velocity.z * 0.32)
				p.spin *= 0.4
				p.bounce = false
			else:
				p.velocity = Vector3.ZERO
				p.spin = Vector3.ZERO
	var batch = _particle_display.multimesh
	batch.visible_instance_count = _particles.size()
	for i in range(_particles.size()):
		var p = _particles[i]
		var fade = minf(1, p.life / 0.2)
		batch.set_instance_transform(i, Transform3D(Basis.from_euler(p.rotation).scaled(p.size * fade), p.position))
		batch.set_instance_color(i, p.color)
