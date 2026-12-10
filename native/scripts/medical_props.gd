extends RefCounted
# Small actual treatment kit, visible in the medic's physical work space.
static func build(actor) -> Node3D:
	var kit=Node3D.new();kit.name="DeployedMedicalKit";actor.add_child(kit)
	var cloth=actor._material(Color("555c45"),0,0.94)
	var canvas=actor._material(Color("b3ac91"),0,0.98)
	var strap=actor._material(Color("303a30"),0,0.9)
	var steel=actor._material(Color("777e7a"),0.6,0.42)
	actor._box(kit,Vector3(0,0.07,0),Vector3(0.34,0.14,0.23),cloth)
	actor._box(kit,Vector3(0,0.015,0.18),Vector3(0.32,0.025,0.16),canvas)
	for x in [-0.11,0.11]:
		actor._box(kit,Vector3(x,0.145,0),Vector3(0.02,0.008,0.25),strap)
		actor._box(kit,Vector3(x,0.10,0.12),Vector3(0.032,0.04,0.012),steel)
	for i in range(3):
		var roll=MeshInstance3D.new();var cylinder=CylinderMesh.new()
		cylinder.top_radius=0.023;cylinder.bottom_radius=0.023;cylinder.height=0.07;cylinder.radial_segments=14
		roll.mesh=cylinder;roll.material_override=canvas;roll.position=Vector3(-0.09+i*0.065,0.04,0.18)
		roll.rotation.z=PI/2;kit.add_child(roll)
	actor._box(kit,Vector3(0.105,0.036,0.18),Vector3(0.015,0.01,0.09),steel)
	kit.position=Vector3(0.35,0,0.28);kit.visible=false
	return kit
