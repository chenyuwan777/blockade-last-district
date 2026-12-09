extends RefCounted
# Continuous weighted sleeves: elbow gusset, gathered cuff, cloth folds.
static func build(actor,shader):
	var sk:Skeleton3D=actor.skeleton
	var skin=Skin.new()
	for i in range(sk.get_bone_count()):skin.add_bind(i,sk.get_bone_global_rest(i).affine_inverse())
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in ["L","R"]:
		var upper=sk.find_bone("UpperArm."+side);var lower=sk.find_bone("LowerArm."+side)
		var hand=sk.find_bone("Index1."+side)
		var a=sk.get_bone_global_rest(upper).origin;var b=sk.get_bone_global_rest(lower).origin;var c=sk.get_bone_global_rest(hand).origin
		var rings=20;var sides=24;var vertices=[]
		for j in range(rings+1):
			var t=float(j)/rings
			var center=a.lerp(b,t*2) if t<0.5 else b.lerp(c,(t-.5)*2)
			center.x-=signf(a.x)*.04*(1.-smoothstep(0.,.3,t))
			var radius=lerpf(.115,.047,t)+sin(t*PI)*.008
			if t>.9:radius*=.91
			for k in range(sides+1):
				var angle=TAU*k/sides
				var crease=(sin(t*49.+angle*3.)+sin(t*85.-angle*2.))*.0027*sin(t*PI)
				var pos=center+Vector3(0,cos(angle)*(radius+crease),sin(angle)*(radius+crease)*.88)
				vertices.append({"p":pos,"uv":Vector2(float(k)/sides,t),"w":smoothstep(.36,.63,t)})
		for j in range(rings):
			for k in range(sides):
				var idx=j*(sides+1)+k
				var order=[0,sides+1,1,1,sides+1,sides+2] if side=="L" else [0,1,sides+1,1,sides+2,sides+1]
				for offset in order:
					var v=vertices[idx+offset]
					surface.set_uv(v.uv);surface.set_bones(PackedInt32Array([upper,lower,0,0]));surface.set_weights(PackedFloat32Array([1.-v.w,v.w,0,0]));surface.add_vertex(v.p)
	var material=ShaderMaterial.new();material.shader=shader;material.set_shader_parameter("authored_maps",false)
	surface.set_material(material);surface.generate_normals();surface.generate_tangents();surface.index()
	var mesh=MeshInstance3D.new();mesh.name="TailoredCombatSleeves";mesh.mesh=surface.commit();mesh.skin=skin
	sk.add_child(mesh);mesh.skeleton=NodePath("..")
