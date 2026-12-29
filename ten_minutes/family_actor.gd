extends Node3D
## A fully skinned family member. The GLBs share joint names and use their own
## authored proportion, clothing fit, facial shape keys and skin weights.
const MODELS = {
	"kid": preload("res://assets/people/kid.glb"),
	"mom": preload("res://assets/people/mom.glb"),
	"dad": preload("res://assets/people/dad.glb"),
}

const CLASSMATE_COLOURS = [
	preload("res://assets/people/school_jade.jpg"),
	preload("res://assets/people/school_ochre.jpg")
]
const CLASSMATE_PONYTAIL = preload("res://assets/people/school_ponytail.glb")
const HOUSE_SLIPPER = preload("res://assets/people/house_slipper.glb")

var _role := "kid"
var _current := ""
var _classmate := -1
var _ponytail: Node3D
var _model: Node3D
var _rig: Skeleton3D
var _face: MeshInstance3D
var _brows: MeshInstance3D
var _footwear: MeshInstance3D
var _slippers: Array[Node3D] = []
var _camera: Node3D
var _camera_mount: BoneAttachment3D
var _camera_body: Node3D
var _wearing_shoes := false
var _carried := false
var _yaw := 0.0
var _reach_point := Vector3.ZERO
var _reach_weight := 0.0
var _height := 1.46
var _joints := {}
var _rests := {}
var _arm_span := {}
var _palm_rest := {}
var _finger_axes := {}
var _camera_reframed := false


func configure(role: String) -> void:
	_role = role if MODELS.has(role) else "kid"
	if is_node_ready() and _role != _current:
		_build()


func _ready() -> void:
	_build()


func _build() -> void:
	if is_instance_valid(_model):
		remove_child(_model)
		_model.queue_free()
	_current = _role
	_model = MODELS[_role].instantiate()
	add_child(_model)
	_rig = _model.find_children("*", "Skeleton3D", true, false)[0]
	_face = _model.find_child("FaceAndHands", true, false)
	_brows = _model.find_child("Brows", true, false)
	_footwear = _model.find_child("Footwear", true, false)
	_joints.clear()
	_rests.clear()
	for i in _rig.get_bone_count():
		var key := String(_rig.get_bone_name(i))
		_joints[key] = i
		_rests[key] = _rig.get_bone_global_rest(i).origin
	_height = {"kid": 1.46, "mom": 1.66, "dad": 1.765}[_role]
	for side in ["L", "R"]:
		_arm_span[side] = _distance("UpperArm" + side, "Forearm" + side) + _distance("Forearm" + side, "Hand" + side)
		var mid: Vector3 = _rests["F31" + side] - _rests["Hand" + side]
		var across: Vector3 = _rests["F21" + side] - _rests["F51" + side]
		var normal := across.cross(mid).normalized() * (-1.0 if side == "L" else 1.0)
		_palm_rest[side] = _hand_frame(mid, normal)
		for finger in range(1, 6):
			var digit: Vector3 = _rests["F%d2%s" % [finger, side]] - _rests["F%d1%s" % [finger, side]]
			_finger_axes[str(finger) + side] = digit.cross(normal).normalized()
	_ponytail = null
	_camera = null
	_camera_mount = null
	_camera_body = null
	_camera_reframed = false
	_slippers.clear()
	if _role == "kid":
		_make_slippers()
		_make_camera()
		_apply_classmate()
	set_camera_carried(_carried)
	set_shoes_worn(_wearing_shoes)
	pose(Vector2(sin(_yaw), cos(_yaw)), 0.0, "idle", 0.0)


func set_classmate(index: int) -> void:
	_classmate = clampi(index, -1, 1)
	if is_instance_valid(_model) and _role == "kid":
		_apply_classmate()


func _apply_classmate() -> void:
	var clothes := _model.find_child("Clothing", true, false) as MeshInstance3D
	var hair := _model.find_child("Hair", true, false) as MeshInstance3D
	var head: int = _joints["Head"]
	clothes.set_surface_override_material(0, null)
	hair.visible = _classmate != 1
	if is_instance_valid(_ponytail):
		_ponytail.visible = _classmate == 1
	if _classmate < 0:
		_rig.set_bone_pose_scale(head, Vector3.ONE)
		return
	var fabric := clothes.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	fabric.albedo_texture = CLASSMATE_COLOURS[_classmate]
	clothes.set_surface_override_material(0, fabric)
	if _classmate == 0:
		_rig.set_bone_pose_scale(head, Vector3(1.043,0.982,1.015))
	else:
		_rig.set_bone_pose_scale(head, Vector3(0.963,1.023,0.987))
		if not is_instance_valid(_ponytail):
			var attachment := BoneAttachment3D.new()
			_rig.add_child(attachment)
			attachment.bone_name = "Head"
			_ponytail = CLASSMATE_PONYTAIL.instantiate()
			attachment.add_child(_ponytail)


func set_camera_carried(enabled: bool) -> void:
	_carried = enabled
	if is_instance_valid(_camera):
		_camera.visible = enabled


func set_shoes_worn(enabled: bool) -> void:
	_wearing_shoes = enabled
	if is_instance_valid(_footwear):
		_footwear.visible = enabled or _role != "kid"
	for slipper in _slippers:
		slipper.visible = not enabled


func _make_slippers() -> void:
	for side in ["L", "R"]:
		var foot := BoneAttachment3D.new()
		foot.name = "Slipper" + side
		_rig.add_child(foot)
		foot.bone_name = "Foot" + side
		var slipper: Node3D = HOUSE_SLIPPER.instantiate()
		foot.add_child(slipper)
		if side == "R":
			slipper.scale.x = -1.0
		_slippers.append(slipper)


func set_reach_target(world_target: Vector3, amount: float) -> void:
	_reach_point = world_target
	_reach_weight = clampf(amount, 0.0, 1.0)
	if _reach_weight > 0.001 and is_instance_valid(_rig) and is_inside_tree():
		_reach_right()


func get_hand_position() -> Vector3:
	if not is_instance_valid(_rig):
		return global_position
	var wrist := _pos("HandR")
	var knuckle := _pos("F31R")
	return _rig.to_global(wrist.lerp(knuckle, 0.72))


func _distance(a: String, b: String) -> float:
	return (_rests[a] as Vector3).distance_to(_rests[b])


func _pos(joint: String) -> Vector3:
	return _rig.get_bone_global_pose(_joints[joint]).origin


func _rot(joint: String, rotation_angles: Vector3) -> void:
	_rig.set_bone_pose_rotation(_joints[joint], Quaternion.from_euler(rotation_angles))


func _aim(joint: String, child: String, direction: Vector3) -> void:
	if direction.length_squared() < 0.000001:
		return
	var i: int = _joints[joint]
	var parent := _rig.get_bone_parent(i)
	var axes := _rig.get_bone_global_pose(parent).basis.orthonormalized()
	var rest: Vector3 = _rests[child] - _rests[joint]
	var q := Quaternion(rest.normalized(), (axes.inverse() * direction).normalized())
	_rig.set_bone_pose_rotation(i, q.normalized())


func _solve(upper: String, lower: String, tip: String, target: Vector3, pole: Vector3) -> void:
	var origin := _pos(upper)
	var diff := target - origin
	var a := _distance(upper, lower)
	var b := _distance(lower, tip)
	var d := clampf(diff.length(), absf(a - b) + 0.001, a + b - 0.0002)
	var axis := diff.normalized()
	var normal := pole - axis * pole.dot(axis)
	if normal.length_squared() < 0.0001:
		normal = Vector3.RIGHT - axis * axis.x
	normal = normal.normalized()
	var along := (a*a + d*d - b*b) / (2.0*d)
	var far := sqrt(maxf(0.0, a*a - along*along))
	var elbow := origin + axis*along + normal*far
	_aim(upper, lower, elbow - origin)
	_aim(lower, tip, origin + axis*d - _pos(lower))


func _hand_frame(fingers: Vector3, normal: Vector3) -> Basis:
	var z := fingers.normalized()
	var x := normal.cross(z).normalized()
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT
	return Basis(x, z.cross(x).normalized(), z).orthonormalized()


func _turn_palm(side: String, fingers: Vector3, normal: Vector3) -> void:
	var hand: int = _joints["Hand" + side]
	var forearm := _rig.get_bone_global_pose(_rig.get_bone_parent(hand)).basis.orthonormalized()
	var rest: Basis = _palm_rest[side]
	var orientation := forearm.inverse() * _hand_frame(fingers, normal) * rest.inverse()
	_rig.set_bone_pose_rotation(hand, orientation.orthonormalized().get_rotation_quaternion())


func _reach_right() -> void:
	var target := _rig.to_local(_reach_point)
	var shoulder := _pos("UpperArmR")
	var axis := (target - shoulder).normalized()
	var hand_length := _distance("HandR", "F31R") * 0.72
	var wrist := _pos("HandR").lerp(target - axis*hand_length, _reach_weight)
	_solve("UpperArmR", "ForearmR", "HandR", wrist, Vector3(-0.84, -0.56, -0.22))
	_turn_palm("R", (_pos("F31R") - _pos("HandR")).normalized().lerp(axis, _reach_weight), Vector3(0.13,-1.0,-0.03))


func pose(facing: Vector2, motion: float, mood: String, t: float) -> void:
	if not is_instance_valid(_rig):
		return
	if facing.length_squared() > 0.001:
		_yaw = atan2(facing.x, facing.y)
	_model.rotation.y = _yaw
	var pace := clampf(motion, 0.0, 1.0)
	var phase := t * (9.2 if _role == "kid" else 7.7)
	var step := sin(phase) * pace
	var breath := sin(t * 2.1 + (1.8 if _role == "mom" else 0.0))
	var scold := mood in ["scold", "scold_dad", "scold_mom"]
	var speaks := scold or mood in ["talk", "call"]
	var gesture := sin(t * (3.7 if _role == "dad" else 4.4))
	var crouch := 0.0
	var lean := 0.025
	var turn := 0.0
	match mood:
		"shoes":
			crouch = 0.19
			lean = 0.79
		"crouch":
			crouch = 0.115
			lean = 0.30
		"flinch":
			crouch = 0.058
			lean = -0.14
			turn = -0.12
		"listen":
			lean = 0.075
			turn = 0.05
	if scold:
		lean = 0.12 + 0.028 * gesture
		turn = -0.08 if _role == "dad" else 0.08
	if _reach_weight > 0.001:
		var local_target := _rig.to_local(_reach_point)
		var shoulder_height: float = (_rests["UpperArmR"] as Vector3).y
		var low := clampf((shoulder_height - local_target.y - 0.12) / _height, 0, 0.4)
		lean = lerpf(lean, 0.28 + low*0.96, _reach_weight)
		crouch = lerpf(crouch, low*0.42, _reach_weight)
	var hips: int = _joints["Hips"]
	var home := _rig.get_bone_rest(hips).origin
	_rig.set_bone_pose_position(hips, home + Vector3(step*.009, -_height*crouch + absf(step)*.012, 0.0))
	_rot("Hips", Vector3(0.06 * lean, step*0.037, step*0.021))
	_rot("Spine", Vector3(lean*0.54 + breath*.009, turn*0.47, -step*.018))
	_rot("Chest", Vector3(lean*0.46 + pace*.041, turn*0.53 - step*.042, breath*.004))
	var head_tilt := -0.10 if mood == "listen" else (0.07 if _role == "mom" and speaks else 0.0)
	var nod := 0.05*gesture if speaks else 0.0
	_rot("Neck", Vector3(-lean*.27 + nod, sin(t*.82)*.035, head_tilt*.55))
	_rot("Head", Vector3(-lean*.12 + nod*.75 + (0.12 if scold else 0.0), sin(t*.70)*(.17 if mood=="watch" else .027), head_tilt*.45))
	for side in ["L", "R"]:
		var sign_x := 1.0 if side == "L" else -1.0
		_legs(side, sign_x, step, phase, pace)
		_arms(side, sign_x, step, mood, speaks, scold, gesture, t)
	if _reach_weight > 0.001:
		_reach_right()
	_expression(t, mood, speaks, scold)
	_position_camera(mood)


func _legs(side: String, sign_x: float, step: float, phase: float, pace: float) -> void:
	var key := "Foot" + side
	var ankle: Vector3 = _rests[key]
	var thigh: Vector3 = _rests["Thigh" + side]
	ankle.x = thigh.x + sign_x * _height * 0.017
	ankle.z += step * sign_x * _height * 0.14
	ankle.y += maxf(0.0, cos(phase) * sign_x) * pace * _height * 0.049
	_solve("Thigh" + side, "Shin" + side, key, ankle, Vector3(sign_x*.065,0,1))
	var idx: int = _joints[key]
	var leg_basis := _rig.get_bone_global_pose(_rig.get_bone_parent(idx)).basis
	var tilt := Quaternion(Vector3.RIGHT, -step * sign_x * 0.12)
	_rig.set_bone_pose_rotation(idx, leg_basis.get_rotation_quaternion().inverse() * tilt)


func _arms(side: String, sign_x: float, step: float, mood: String, speaks: bool, scold: bool, gesture: float, t: float) -> void:
	var upper := "UpperArm" + side
	var lower := "Forearm" + side
	var hand := "Hand" + side
	var shoulder := _pos(upper)
	var span: float = _arm_span[side]
	var wrist_offset := Vector3(sign_x*0.12, -0.94, 0.11 - sign_x*step*0.45)
	var palm := Vector3(sign_x*0.13,-0.88,0.35)
	var pole := Vector3(sign_x*0.68, -0.56, -0.63)
	var curl := 0.17
	if mood == "shoes":
		wrist_offset = Vector3(-sign_x*.08,-0.78,0.59+0.045*sin(t*4.4+sign_x))
		palm=Vector3(0,-0.54,0.79)
	elif mood == "photo":
		wrist_offset=Vector3(-sign_x*.32,0.32,0.61)
		palm=Vector3(-sign_x*.86,0.36,0.25)
		curl=.57
	elif mood == "flinch":
		wrist_offset=Vector3(-sign_x*.39,-0.23,0.42+sign_x*.08)
		palm=Vector3(-sign_x,.19,.07)
		curl=.48
	elif scold and _role=="dad":
		if side=="R":
			wrist_offset=Vector3(-sign_x*.13,-.10+gesture*.10,.75)
			palm=Vector3(.13,-.15+gesture*.16,.96)
			curl=.40
		else:
			wrist_offset=Vector3(sign_x*.01,-.66,.19)
			palm=Vector3(-sign_x*.49,-.72,.17)
	elif scold and _role=="mom":
		if side=="L":
			wrist_offset=Vector3(-sign_x*.42,-.36,.43)
			palm=Vector3(-sign_x*.91,.06,.26)
		else:
			wrist_offset=Vector3(sign_x*.27,-.21+gesture*.15,.62)
			palm=Vector3(-sign_x*.34,.28+gesture*.08,.76)
	elif mood=="call" or mood=="victory":
		if side=="R":
			wrist_offset=Vector3(sign_x*.34,.52+gesture*.12,.47)
			palm=Vector3(sign_x*.11,.94,.2)
			curl=.03
	elif speaks and side=="R":
		wrist_offset=Vector3(-sign_x*.25,-.58+gesture*.09,.46)
		palm=Vector3(-sign_x*.35,.12,.92)
	elif mood=="watch" and side=="L":
		wrist_offset=Vector3(-sign_x*.16,-.69,.41)
		palm=Vector3(-sign_x*.27,-.14,.88)
	elif mood=="listen" and side=="R":
		wrist_offset=Vector3(-sign_x*.24,-.50,.42)
		palm=Vector3(-sign_x*.71,.17,.62)
	_solve(upper, lower, hand, shoulder + wrist_offset * span, pole)
	var palm_normal := Vector3(-sign_x*0.95,-0.21,0.04)
	if mood == "photo":
		palm_normal = Vector3(-sign_x,0.02,-0.3)
	elif scold and _role == "dad" and side == "R":
		palm_normal = Vector3(0.12,-0.98,-0.08)
	elif scold and _role == "mom":
		palm_normal = Vector3(-sign_x*0.24,0.82,0.24)
	elif mood in ["victory","call"] and side == "R":
		palm_normal = Vector3(0.08,0.05,0.99)
	_turn_palm(side, palm, palm_normal)
	for finger in range(1,6):
		var bent := curl
		if scold and _role=="dad" and side=="R":
			bent = 0.02 if finger==2 else .80
		if finger==1:
			bent *= .38
		for joint_no in range(1,4):
			var axis: Vector3 = _finger_axes[str(finger)+side]
			var angle := bent * (0.68 if joint_no == 1 else (0.96 if joint_no == 2 else 0.57))
			_rig.set_bone_pose_rotation(_joints["F%d%d%s" % [finger,joint_no,side]], Quaternion(axis,angle))


func _expression(t: float, mood: String, speaks: bool, scold: bool) -> void:
	var offset: float = {"kid": .13, "mom": 1.28, "dad": 2.45}[_role]
	var eye_phase := fmod(t + offset, 3.65 + offset*.24)
	var blink := cos(minf(eye_phase/.16,1.0)*PI*.5)
	if mood=="flinch":
		blink=maxf(blink,.19)
	var speech := 0.0
	if speaks:
		var beat := maxf(0.0,sin(t*5.3 + offset)*.63 + sin(t*12.1+offset)*.23 + .20)
		speech=beat*(.77 if scold else .47)
	var brow_down := .76 if scold else (.18 if mood=="watch" else 0.0)
	var worry := .65 if mood=="flinch" else (.27 if mood=="listen" else .06)
	_face.set_blend_shape_value(0,blink)
	_face.set_blend_shape_value(1,speech)
	_face.set_blend_shape_value(2,brow_down)
	_face.set_blend_shape_value(3,worry)
	if _brows.mesh.get_blend_shape_count() >= 2:
		_brows.set_blend_shape_value(0,brow_down)
		_brows.set_blend_shape_value(1,worry)


func _make_camera() -> void:
	_camera_mount = BoneAttachment3D.new()
	_rig.add_child(_camera_mount)
	_camera_mount.bone_name = "Chest"
	_camera = Node3D.new()
	_camera_mount.add_child(_camera)
	_camera.position.z = 0.028
	_camera_body = Node3D.new()
	_camera.add_child(_camera_body)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#25272a")
	dark.roughness = .66
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color("#939695")
	silver.metallic = .7
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#223d45")
	glass.roughness = .16
	for i in [0,1]:
		var strap := MeshInstance3D.new()
		var tape := BoxMesh.new()
		tape.size=Vector3(.008,.147,.007)
		strap.mesh=tape
		strap.material_override=dark
		_camera.add_child(strap)
		strap.position=Vector3((i*2-1)*.043,.138,.104)
		strap.rotation.x=-.39
	var body:=_camera_part(_camera_body,Vector3(0,.066,.125),Vector3(.115,.072,.04),dark)
	_camera_part(body,Vector3(0,.024,.002),Vector3(.117,.018,.043),silver)
	_camera_part(body,Vector3(-.037,.036,.001),Vector3(.018,.007,.018),dark)
	for i in 2:
		var lens:=MeshInstance3D.new()
		var tube:=CylinderMesh.new()
		tube.top_radius=.017 if i==1 else .022
		tube.bottom_radius=tube.top_radius
		tube.height=.008 if i==1 else .018
		tube.radial_segments=24
		lens.mesh=tube
		lens.material_override=glass if i==1 else silver
		body.add_child(lens)
		lens.position=Vector3(.012,0,.039 if i==1 else .028)
		lens.rotation.x=PI/2


func _camera_part(parent:Node3D,at:Vector3,size:Vector3,mat:Material) -> Node3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=mat
	parent.add_child(item)
	item.position=at
	return item


func _position_camera(mood:String) -> void:
	if not is_instance_valid(_camera_body):
		return
	if mood=="photo":
		var eye := _pos("Head") + Vector3(0,.04,.15)
		_camera_body.global_position = _rig.to_global(eye) - _camera_body.global_basis * Vector3(0,.066,.125)
		_camera_reframed=true
	elif _camera_reframed:
		_camera_body.position=Vector3.ZERO
		_camera_reframed=false
