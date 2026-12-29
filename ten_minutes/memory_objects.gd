extends Node3D

const PHONE := Vector3(2.15,0.857,-0.76)
var device := Node3D.new()
var display := StandardMaterial3D.new()
var resting := PHONE
var drop_height := 0.0
var drop_velocity := 0.0
var broken_screen := false
var dimmed := false
var key_ring := Node3D.new()
var cracks := Node3D.new()

func metal(color: Color, gloss: float, metallic := 0.0) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=gloss
	m.metallic=metallic
	return m

func box(bounds: Vector3, at: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=bounds
	var obj:=MeshInstance3D.new()
	obj.mesh=mesh
	obj.material_override=material
	parent.add_child(obj)
	obj.position=at
	return obj

func _ready() -> void:
	add_child(device)
	device.position=PHONE
	device.rotation.y=-0.16
	var shell:=metal(Color("#252d2f"),0.33,0.25)
	box(Vector3(0.076,0.012,0.143),Vector3(0,0.005,0),metal(Color("#717276"),0.26,0.77),device)
	box(Vector3(0.073,0.006,0.140),Vector3(0,0.011,0),shell,device)
	var screen:=MeshInstance3D.new()
	var glass:=PlaneMesh.new()
	glass.size=Vector2(0.063,0.109)
	screen.mesh=glass
	display.albedo_texture=preload("res://assets/keepsakes/message.png")
	display.emission_enabled=true
	display.emission_texture=display.albedo_texture
	display.emission=Color.WHITE
	display.emission_energy_multiplier=0.45
	display.roughness=0.20
	display.metallic=0.09
	screen.material_override=display
	screen.position=Vector3(0,0.0142,0)
	device.add_child(screen)
	box(Vector3(0.014,0.0009,0.0022),Vector3(0,0.0144,-0.061),metal(Color("#8b8d83"),0.58),device)
	box(Vector3(0.014,0.0014,0.004),Vector3(0,0.0144,0.06),shell,device)
	device.add_child(cracks)
	var crack_mat:=metal(Color("#96a19f"),0.4)
	for i in 4:
		var scratch:=box(Vector3(0.0006,0.0003,0.039),Vector3(0.008*i-0.014,0.015,0.011*i),crack_mat,cracks)
		scratch.rotation.y=0.46-0.45*(i%2)
	cracks.hide()
	add_child(key_ring)
	key_ring.position=Vector3(5.87,0.837,0.43)
	var keymat:=metal(Color("#b5a073"),0.37,0.76)
	var ring:=TorusMesh.new()
	ring.inner_radius=0.019
	ring.outer_radius=0.023
	ring.rings=24
	ring.ring_segments=5
	var o:=MeshInstance3D.new()
	o.mesh=ring
	o.material_override=keymat
	key_ring.add_child(o)
	for i in 2:
		var key:=Node3D.new()
		key_ring.add_child(key)
		key.rotation.y=-0.37+i*0.79
		box(Vector3(0.013,0.003,0.047),Vector3(0,0.001+i*0.002,0.034),keymat,key)
		box(Vector3(0.021,0.003,0.016),Vector3(0.003,0.001,0.06),keymat,key)

func set_phone(carried: bool, broken: bool) -> void:
	device.visible=not carried
	broken_screen=broken
	if not broken:
		resting=PHONE
		drop_height=0.0
		dimmed=false
		device.rotation=Vector3(0,-0.16,0)
	device.position=resting
	display.albedo_texture=null if broken else preload("res://assets/keepsakes/message.png")
	display.albedo_color=Color("#14181a") if broken else Color.WHITE
	display.emission_enabled=not broken
	cracks.visible=broken

func drop_phone(floor_point: Vector3) -> void:
	resting=floor_point
	set_phone(false,true)
	drop_height=0.85
	drop_velocity=0.4
	device.position=resting+Vector3.UP*drop_height
	device.rotation.y=-0.72

func tick(t: float, buzzing: bool, delta: float) -> void:
	if broken_screen:
		if drop_height<=0.0: return
		drop_velocity+=9.81*delta
		drop_height=maxf(0.0,drop_height-drop_velocity*delta)
		device.position=resting+Vector3.UP*drop_height
		device.rotation.z=drop_height*1.9
		return
	var lit:=not dimmed or buzzing
	display.albedo_color=Color.WHITE if lit else Color(0.12,0.13,0.13)
	display.emission_energy_multiplier=0.63 if lit else 0.025
	device.position=resting+Vector3(0.0018*sin(t*119.0) if buzzing else 0.0,0,0)
