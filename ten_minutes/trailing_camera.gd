extends Camera3D

const ARM_LENGTH := 1.70
const SHOULDER := 0.32
const PIVOT_HEIGHT := 1.23
const WALL_MARGIN := 0.065
const SENSITIVITY := 0.0032
var yaw := 0.0
var pitch := deg_to_rad(-7.0)
var hand_focus := 0.0
var focus_point := Vector3.ZERO
var reach := ARM_LENGTH
var probe := SphereShape3D.new()

func _ready() -> void:
	probe.radius=0.14
	fov=71.0
	near=0.045
	far=85.0

func rotate_mouse(pixels: Vector2) -> void:
	yaw=wrapf(yaw+pixels.x*SENSITIVITY,-PI,PI)
	pitch=clampf(pitch-pixels.y*SENSITIVITY,deg_to_rad(-49),deg_to_rad(43))

func forward_xz() -> Vector2:
	return Vector2(sin(yaw),-cos(yaw))

func camera_relative(stick: Vector2) -> Vector2:
	var front:=forward_xz()
	return Vector2(-front.y,front.x)*stick.x - front*stick.y

func turn_towards(direction: Vector2, delta: float) -> void:
	if direction.length_squared()>0.001:
		yaw=lerp_angle(yaw,atan2(direction.x,-direction.y),1-exp(-8.5*delta))
		pitch=lerpf(pitch,deg_to_rad(-7.0),1-exp(-3.0*delta))

func follow(feet: Vector3, delta: float, snap: bool) -> void:
	var anchor:=feet+Vector3.UP*lerpf(PIVOT_HEIGHT,1.08,hand_focus)
	var view_pitch:=pitch-deg_to_rad(13.0)*hand_focus
	var front:=Vector3(sin(yaw)*cos(view_pitch),sin(view_pitch),-cos(yaw)*cos(view_pitch))
	var right:=Vector3(cos(yaw),0,sin(yaw))
	var arm:=-front*ARM_LENGTH+right*SHOULDER
	var close_arm:=-Vector3(sin(yaw),0,-cos(yaw))*0.36+right*0.76+Vector3.UP*0.68
	arm=arm.lerp(close_arm,hand_focus)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=probe
	query.transform=Transform3D(Basis.IDENTITY,anchor)
	query.motion=arm
	query.collision_mask=1
	var sweep:=get_world_3d().direct_space_state.cast_motion(query)
	var allowed:=arm.length()
	if sweep.size()==2 and sweep[0]<1.0:
		allowed=maxf(0.0,allowed*sweep[0]-WALL_MARGIN)
	if snap or allowed<reach: reach=allowed
	else: reach=lerpf(reach,allowed,1-exp(-10.0*delta))
	global_position=anchor+arm.normalized()*reach
	var direction:=front
	if hand_focus>0.001 and global_position.distance_to(focus_point)>0.05:
		direction=front.slerp((focus_point-global_position).normalized(),hand_focus)
	look_at(global_position+direction,Vector3.UP)
