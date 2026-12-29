extends RefCounted
## Fit the original clothing to the new heads once per enemy type. Retain
## skeletal weights and the original body UVs below the collar.
const Cast=preload("res://hold/civilian.gd")
static var bodies={}
static var heads={}
static var sphere
var person={}
var hair
var coat
var tailor
const PATH="res://assets/characters/realistic/"
var binding:Transform3D
var socket:Transform3D
var previous_head
var leave_gate=0.
var released_gaze=Vector2.ZERO
var faces=[]
var iris
var skin
var id
var head_index
var tier=-1
var eyes=[]
const Detail=preload("res://hold/night/field_detail.gd")

func tailored(m,rest,rig):
	if bodies.has(id):return bodies[id]
	var a=m.mesh.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var weights=a[Mesh.ARRAY_WEIGHTS]
	var bones=a[Mesh.ARRAY_BONES]
	var faces_in=a[Mesh.ARRAY_INDEX]
	var faces_out=PackedInt32Array()
	var trim=PackedByteArray()
	# Bind the wear pattern before skinning so a bent elbow keeps the
	# same pale fold and a raised cuff does not lose its wet hem.
	var wear=PackedVector2Array()
	for j in points.size():
		var p=points[j]
		var knee=(1.-smoothstep(.04,.164,absf(p.y-.49)))*smoothstep(.0,.068,p.z)
		var elbow=(1.-smoothstep(.032,.129,absf(absf(p.x)-.46)))*smoothstep(.95,1.14,p.y)
		wear.append(Vector2(maxf(knee,elbow),1.-smoothstep(.1,.36,p.y)))
		# Remove the coarse thumb-web bulge and shape the heel of the
		# bare hand beneath the compressible thenar pad.
		if id==0 and absf(p.x)>.54 and p.y>1.1:
			var s=signf(p.x)
			var web=(p-Vector3(s*.648,1.228,.061))/Vector3(.032,.036,.046)
			var heel=(p-Vector3(s*.689,1.258,.0115))/Vector3(.028,.022,.018)
			points[j]=p+Vector3(s*.0059,.022,.00286)*exp(-web.length_squared())+Vector3(0.,-.013,.0)*exp(-heel.length_squared())
		var delta=p-rest
		var w=0.
		for k in 4:
			if m.skin.get_bind_name(bones[j*4+k])=="Head_2":w+=weights[j*4+k]
		var head=w>.34 or (absf(delta.x)<.182 and delta.y>-.043)
		trim.append(1 if head and delta.y>-.127 else 0)
	for i in range(0,faces_in.size(),3):
		var l=faces_in[i]
		var r=faces_in[i+1]
		var t=faces_in[i+2]
		if trim[l]+trim[r]+trim[t]>0:continue
		faces_out.append(l)
		faces_out.append(r)
		faces_out.append(t)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_INDEX]=faces_out
	a[Mesh.ARRAY_TEX_UV2]=wear
	preload("res://hold/infected_legs.gd").fit(a,m.skin,rig)
	var out=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	bodies[id]=out
	return out

func build(a,m,kind):
	id=kind
	# The studio still enumerates physical rigs directly.
	person=Cast.describe(a.identity,id) if a.get("appearance")!=null else {"rig":id,"face":id,"cut":id,"style":id,"lead":0.,"phase":0.}
	var f=person.face
	var b=a.skeleton
	head_index=b.find_bone("Head_2")
	var rest=b.get_bone_global_rest(head_index).origin
	m.mesh=tailored(m,rest,b)
	var pivot=a.global_transform.affine_inverse()*b.global_transform*rest
	var size=[1.024,1.061,1.042,1.018][id]
	binding=Transform3D(Basis.from_scale(Vector3.ONE*size),pivot-Vector3(0,1.562,-.007)*size)
	var mount=Node3D.new()
	mount.name="FittedCranium"
	a._anchor("Head_2").add_child(mount)
	mount.transform=binding
	socket=mount.get_parent().transform*binding
	skin=ShaderMaterial.new()
	skin.shader=preload("res://hold/dermis.gdshader")
	skin.set_shader_parameter("skin_color",preload("res://assets/characters/realistic/Aksel_Skin_diffuse.png"))
	skin.set_shader_parameter("skin_normal",preload("res://assets/characters/realistic/Aksel_Skin_NRM.png"))
	skin.set_shader_parameter("skin_specular",preload("res://assets/characters/realistic/Aksel_Skin_SPEC.png"))
	skin.set_shader_parameter("complexion",Color(Cast.SKIN[f]))
	skin.set_shader_parameter("seed",24.+f*11.+person.cut*.27)
	skin.set_shader_parameter("illness",.93)
	skin.set_shader_parameter("age",Cast.AGE[f])
	skin.set_shader_parameter("beard",Cast.BEARD[f])
	for low in [false,true]:
		var node=MeshInstance3D.new()
		node.name="InfectedHeadFar" if low else "InfectedHead"
		var key=f*2+int(low)
		if not heads.has(key):heads[key]=load(PATH+"resident_"+str(4+f)+("_low" if low else "")+".res")
		node.mesh=heads[key]
		node.set_surface_override_material(0,skin)
		node.visible=not low
		mount.add_child(node)
		faces.append(node)
	hair=MeshInstance3D.new()
	hair.name="CrownAndTemples"
	hair.mesh=preload("res://hold/civilian_hair.gd").make(faces[1].mesh,f)
	mount.add_child(hair)
	iris=ShaderMaterial.new()
	iris.shader=preload("res://hold/cornea.gdshader")
	iris.set_shader_parameter("eye_color",preload("res://assets/characters/realistic/brown_eye.png"))
	iris.set_shader_parameter("iris_tint",Vector3(.54,.69,.61))
	iris.set_shader_parameter("pupil",.193)
	if sphere==null:
		sphere=SphereMesh.new()
		sphere.radius=.0159
		sphere.height=.0304
		sphere.radial_segments=26
		sphere.rings=14
	for side in [-1,1]:
		var eye=MeshInstance3D.new()
		eye.name="Eye_L" if side==1 else "Eye_R"
		eye.mesh=sphere
		eye.material_override=iris
		eye.position=Vector3(side*.0293125,1.70705,.074775)
		eye.scale.z=.81
		eyes.append(eye)
		mount.add_child(eye)
	tailor=preload("res://hold/infected_tailor.gd").new()
	tailor.build(a,m,id)
	coat=preload("res://hold/civilian_coat.gd").new().sew(tailor,m,person.cut)
	tailor.cloth.set_shader_parameter("trade",float(person.cut))
	animate(a)

func detail(actor,camera):
	var next=Detail.level(tier,Detail.height_in_view(camera,actor.global_position+Vector3.UP*.94))
	if tier==next:return
	tier=next
	faces[0].visible=tier==0
	faces[1].visible=tier!=0
	tailor.close.visible=tier==0
	for eye in eyes:eye.visible=tier<2

# BoneAttachment3D includes the inverse bind pose. Evaluate that transform
# directly so all six physics steps within one render frame see current eyes.
func head_frame(a):
	return a.skeleton.global_transform*a.skeleton.get_bone_global_pose(head_index)*socket

func follow(a,dt):
	if dt<=0.:return
	var b=a.skeleton
	var world=b.global_basis.orthonormalized().get_rotation_quaternion()
	var next=world*b.get_bone_global_pose(head_index).basis.get_rotation_quaternion()
	var at_gate=a.ram!=null and a.ram.weight>0.
	if at_gate:leave_gate=.136
	else:leave_gate=maxf(0.,leave_gate-dt)
	if previous_head!=null and leave_gate>0. and a.swing==null and a.flinch<.05:
		# Transfer the torso turn over the neck before/after a strike.
		var angle=previous_head.angle_to(next)
		if angle>dt*8.25:
			next=previous_head.slerp(next,dt*8.25/angle).normalized()
			a._set_global_bone_rotation(head_index,world.inverse()*next)
	previous_head=next

func animate(a,pain=0.,closing=0.):
	var effort=sin(clampf(a._melee_time/.84,0.,1.)*PI)
	if a.get("swing")!=null:effort=maxf(effort,a.swing.extension*.94+a.swing.crouch*.38)
	var phase=a.clock*(3.4+person.face*.115)+person.phase
	var swing=a.get("swing")
	var grab=0.
	var focus=0.
	var look=Vector2(.097*sin(phase*.53),.039*cos(phase*.57))
	if a.get("motion")!=null:
		var anticip=a.motion.scan*(1.-pain)
		look=look.lerp(Vector2(signf(anticip)*.157,-.046),absf(anticip))
	if swing!=null and swing.weight>0.:
		focus=swing.weight*(1.-pain)
		grab=focus*(1. if swing.arm=="L" else -1.)*swing.extension
		var head=head_frame(a)
		var ray=(head.affine_inverse()*swing.aim-Vector3(0.,1.70705,.074775)).normalized()
		look=look.lerp(Vector2(ray.x*.41,ray.y*.34).limit_length(.18),focus)
	var ram=a.get("ram")
	if ram!=null and closing<=0.:
		effort=maxf(effort,ram.drive*.91+.3*ram.brace)
		focus=ram.weight*(1.-pain)
		grab=ram.drive*(1. if ram.side=="L" else -1.)
		var head=head_frame(a)
		var target=ram.anchor+Vector3(person.lead*.054,.076+person.lead*.036,0.)
		var ray=(head.affine_inverse()*target-Vector3(0.,1.70705,.074775)).normalized()
		var track=Vector2(ray.x*.32,ray.y*.23).limit_length(.179)
		look=look.lerp(track,focus)
		effort=clampf(effort+person.lead*.107*(ram.brace-ram.drive),0.,1.)
	if ram!=null and ram.weight>0.:released_gaze=look
	elif leave_gate>0. and swing==null:look=look.lerp(released_gaze,smoothstep(0.,.136,leave_gate))
	tailor.strain(swing,closing)
	var blink=.59*maxf(0.,sin(phase*.357))**27
	blink=maxf(blink*(1.-focus*.91),maxf(pain*.81,closing))
	var recoil=a.last_contact.get("side","") if a.get("last_contact")!=null else ""
	var intensity=clampf(.18+.71*effort+.091*cos(phase*1.28)+.59*pain,0.,1.)*(1.-closing)
	for face in faces:
		face.set_blend_shape_value(0,minf(blink+.08+.09*maxf(grab,0.)+(.09*pain if recoil=="L" else 0.),1.))
		face.set_blend_shape_value(1,minf(1.,blink+.09*maxf(-grab,0.)+(.12*pain if recoil=="R" else 0.)))
		face.set_blend_shape_value(2,minf(1.,.35+.3*effort+.3*pain+.14*maxf(grab,0.))*(1.-.8*closing))
		face.set_blend_shape_value(3,minf(1.,.24+.4*effort+.32*pain+.16*maxf(-grab,0.))*(1.-.8*closing))
		face.set_blend_shape_value(4,lerpf(.48+.22*sin(phase)*(1.-focus)+.25*effort-.13*absf(grab),.27,closing))
		face.set_blend_shape_value(5,.08+.16*effort)
		face.set_blend_shape_value(6,intensity*.65)
		face.set_blend_shape_value(7,.49+.39*cos(phase))
	iris.set_shader_parameter("gaze",look*(1.-closing))
	skin.set_shader_parameter("tension",intensity)
