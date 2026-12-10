extends RefCounted
const SKIN=preload("res://assets/characters/realistic/skin.gdshader")
var faces=[]
var variant=0
var focus=0.0
var pain=0.0
var owner_actor

func build(actor):
	owner_actor=actor;variant=int(actor._visual_rng.seed)%11
	var skin=Skin.new()
	for i in range(actor.skeleton.get_bone_count()):skin.add_bind(i,actor.skeleton.get_bone_global_rest(i).affine_inverse())
	var material=ShaderMaterial.new();material.shader=SKIN
	material.set_shader_parameter("skin_color",preload("res://assets/characters/realistic/Aksel_Skin_diffuse.png"))
	material.set_shader_parameter("skin_normal",preload("res://assets/characters/realistic/Aksel_Skin_NRM.png"))
	material.set_shader_parameter("skin_specular",preload("res://assets/characters/realistic/Aksel_Skin_SPEC.png"))
	material.set_shader_parameter("complexion",[Color("ede4d9"),Color("e2d2bd"),Color("f5e8dc")][variant%3])
	for part in ["field_head","field_hand_L","field_hand_R"]:
		for low in [false,true]:
			var mesh=MeshInstance3D.new();mesh.name=part+("_Far" if low else "_Close")
			mesh.mesh=load("res://assets/characters/realistic/"+part+("_low" if low else "")+".res")
			mesh.skin=skin;mesh.material_override=material;actor.skeleton.add_child(mesh);mesh.skeleton=NodePath("..")
			if low:mesh.visibility_range_begin=8.0
			else:mesh.visibility_range_end=8.0
			if part=="field_head":faces.append(mesh)
	var centers=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/realistic/eye-centers.json"))
	var anchor=actor._anchor("Head_2")
	var eye_material=ShaderMaterial.new();eye_material.shader=preload("res://assets/characters/realistic/eye.gdshader")
	eye_material.set_shader_parameter("eye_color",preload("res://assets/characters/realistic/brown_eye.png"))
	for side in ["L","R"]:
		var eyeball=MeshInstance3D.new();eyeball.name="Eye_"+side
		var sphere=SphereMesh.new();sphere.radius=.0159;sphere.height=.0304;sphere.radial_segments=32;sphere.rings=16
		eyeball.mesh=sphere;eyeball.material_override=eye_material;var p=centers[side];eyeball.position=Vector3(p[0],p[1]+.00044,p[2]+.00434);eyeball.scale.z=.81;anchor.add_child(eyeball)

func update(dt,paused):
	if paused:return
	var a=owner_actor
	var phase=fmod(a.clock+variant*.371,3.9+variant*.13)
	var blink=sin(phase/.16*PI) if phase<.16 else 0.0
	focus=lerpf(focus,1.0 if a._attack_grace>0 else .15,minf(1.,dt*8.))
	pain=lerpf(pain,maxf(0.34 if a.medical_pose=="wounded" else 0.0,clampf(a._hit_time*3.,0.,.85)),minf(1.,dt*14.))
	for face in faces:
		face.set_blend_shape_value(0,.94 if a._dying else minf(1.,blink+pain*.35))
		face.set_blend_shape_value(1,.94 if a._dying else minf(1.,blink+pain*.35))
		face.set_blend_shape_value(2,focus if not a._dying else 0.0)
		face.set_blend_shape_value(3,pain)
