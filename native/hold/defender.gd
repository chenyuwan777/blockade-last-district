extends "res://scripts/field_visual.gd"
const HEAD_DIR="res://assets/characters/realistic/"
const SKIN_SURFACE=preload("res://hold/dermis.gdshader")
const IRIS=preload("res://hold/cornea.gdshader")
const ROLE=["rifle","gunner","engineer","medic"]
var aim_pitch=0.
var identity=0
var construction
var dermis
var cornea
var magazine
var breathing=0.
var alertness=0.
var fatigue=0.
var look=Vector2.ZERO
var gaze_target=Vector2.ZERO
var head_turn=0.
var mag_weight=0.
var mag_glance=0.
var reload_phase=-1.
var injury=0.
var enemy_face
var startled=0.
var low_pose=0.
var bracing=0.
var shielding=0.
var recoil_side=0.
var reaction_direction=Vector3.ZERO

func setup(infected:bool,color:Color,kind="rifle",variant=0):
	super.setup(infected,color,kind,variant)
	if infected:
		for node in model.find_children("*","MeshInstance3D",true,false):
			for j in node.mesh.get_surface_count():
				var old=node.get_active_material(j)
				if old is StandardMaterial3D and old.albedo_texture!=null and node.mesh.surface_get_format(j)&Mesh.ARRAY_FORMAT_TEX_UV:
					var m=ShaderMaterial.new()
					m.shader=preload("res://hold/infected_skin.gdshader")
					m.set_shader_parameter("pigment",old.albedo_texture)
					m.set_shader_parameter("seed",float(variant%13))
					if kind in ["walker","runner"] and node.name=="geometry_0" and j==0:
						enemy_face=preload("res://hold/infected_face.gd").new()
						enemy_face.build(self,node,3 if kind=="runner" else variant%3)
						m.set_shader_parameter("cloth_tint",Color(enemy_face.Cast.DYE[enemy_face.person.cut]))
					node.set_surface_override_material(j,m)

func _personalize():
	identity=maxi(0,ROLE.find(role))
	dermis=face_detail.faces[0].material_override
	var color_map=dermis.get_shader_parameter("skin_color")
	var bumps=dermis.get_shader_parameter("skin_normal")
	var gloss=dermis.get_shader_parameter("skin_specular")
	dermis=ShaderMaterial.new()
	dermis.shader=SKIN_SURFACE
	dermis.set_shader_parameter("skin_color",color_map)
	dermis.set_shader_parameter("skin_normal",bumps)
	dermis.set_shader_parameter("skin_specular",gloss)
	dermis.set_shader_parameter("complexion",Color(["fae5d1","d8b69a","edccb5","fff1e2"][identity]))
	dermis.set_shader_parameter("age",[.36,.63,.93,.19][identity])
	dermis.set_shader_parameter("beard",[.47,.87,.66,.11][identity])
	dermis.set_shader_parameter("seed",19.+float(identity)*29.)
	var palms=dermis.duplicate()
	palms.set_shader_parameter("face",false)
	for mesh in skeleton.find_children("field_hand*","MeshInstance3D",true,false):
		mesh.material_override=palms
	for i in 2:
		var surface=face_detail.faces[i]
		surface.mesh=load(HEAD_DIR+"resident_"+str(identity)+("_low" if i else "")+".res")
		surface.material_override=null
		surface.set_surface_override_material(0,dermis)
	cornea=ShaderMaterial.new()
	cornea.shader=IRIS
	cornea.set_shader_parameter("eye_color",preload("res://assets/characters/realistic/brown_eye.png"))
	cornea.set_shader_parameter("iris_tint",[Vector3(1.,.91,.77),Vector3(.71,.65,.6),Vector3(.89,.95,.91),Vector3(1.08,.79,.58)][identity])
	for eye in skeleton.find_children("Eye_*","MeshInstance3D",true,false):eye.material_override=cornea

func _loadout():
	weapon.mesh=preload("res://scripts/field_rifle.gd").make_mesh(true)
	magazine=preload("res://hold/solids.gd").new()
	magazine.name="CurvedMagazine"
	weapon.add_child(magazine)
	for i in 4:
		var angle=Basis(Vector3.FORWARD,i*.055)
		var p=Vector3(-.005-i*i*.0018,-.045-i*.027,0)
		magazine.add_piece("bevel",p,Vector3(.052,.033,.028),"51574d",3,angle)
		for dz in [-.014,.014]:
			for dx in [-.014,0.,.014]:
				magazine.add_piece("box",p+angle*Vector3(dx,0,dz),Vector3(.004,.031,.003),"373f3b",3,angle)
	# Dummy MultiMesh readback returns identity transforms. Keep the exact
	# input transforms alongside the generated triangle meshes for audits.
	if rifle_pose.support_hand!=null:
		rifle_pose.support_hand.set_sections(magazine.parts["bevel3"].instances)
		if DisplayServer.get_name()=="headless":magazine.set_meta("audit_parts",magazine.parts.duplicate(true))
	magazine.finish()

func _perform(data,dt):
	var hurt=1.-clampf(data.get("hp",100.)/100.,0.,1.)
	injury=lerpf(injury,hurt,minf(1.,dt*5.))
	var engaging=data.get("target",-1)>=0 or _attack_grace>.03
	alertness=move_toward(alertness,1. if engaging else .09,dt*(6.2 if engaging else 1.27))
	fatigue=move_toward(fatigue,clampf((.64 if moving else 0.)+alertness*.45+injury,0.,1.),dt*.56)
	var phase=clock*(1.49+.087*identity)+identity*1.92
	breathing=sin(phase)+.14*sin(phase*2.-.62)+fatigue*.36*sin(phase*2.34)
	var glance=fmod(clock*(.96+.05*identity)+identity*1.41,7.4)
	var scan=smoothstep(.42,.54,glance)-smoothstep(2.05,2.18,glance)-.81*(smoothstep(4.3,4.48,glance)-smoothstep(5.71,5.86,glance))
	gaze_target=Vector2(.148*scan,-.041*cos(phase*.64))*(1.-alertness)
	# Find the magazine as the support hand moves in. The eyes return to
	# the target before the stock settles back against the shoulder.
	mag_glance=smoothstep(.085,.215,reload_phase)*(1.-smoothstep(.565,.79,reload_phase))
	gaze_target=gaze_target.lerp(Vector2(0.,-.148),mag_glance)
	look=look.lerp(gaze_target,1.-exp(-dt*38.))
	head_turn=lerpf(head_turn,gaze_target.x*1.32,1.-exp(-dt*4.7))
	aim_pitch=lerpf(aim_pitch,data.get("pitch",0.),minf(1.,dt*14.))

func _expression():
	var lift=maxf(0.,absf(look.x)-.019)*2.96*(1.-alertness)
	var tension=clampf(alertness*.7+injury*.62+face_detail.pain*.26,0.,1.)
	var inhale=clampf(.5+.42*breathing,0.,1.)
	var blink_phase=fmod(clock+.81*identity,3.18+.27*identity)
	var blink=smoothstep(.0,.057,blink_phase)*(1.-smoothstep(.065,.173,blink_phase))
	for face in face_detail.faces:
		face.set_blend_shape_value(0,1. if _dying else maxf(blink,.45*face_detail.pain))
		face.set_blend_shape_value(1,1. if _dying else maxf(pow(blink,1.16),.46*face_detail.pain))
		face.set_blend_shape_value(2,clampf(.083+tension*.84,.0,1.))
		face.set_blend_shape_value(4,.11+inhale*(.21+.39*fatigue))
		face.set_blend_shape_value(5,lift+.075*inhale)
		face.set_blend_shape_value(6,tension*.87)
		face.set_blend_shape_value(7,inhale*(.25+.64*fatigue))
	cornea.set_shader_parameter("gaze",look-Vector2(.54*head_turn,0.))
	cornea.set_shader_parameter("pupil",.148-.024*alertness+.004*breathing)
	dermis.set_shader_parameter("exertion",fatigue)
	dermis.set_shader_parameter("tension",tension)

func _play(clip:String,blend=.16):
	if construction!=null and construction.approaching:
		clip="Run_Arms"
	elif construction!=null and construction.working:
		_interaction="Idle"
		clip="Idle"
	super._play(clip,blend)

func pose(data:Dictionary,dt:float,selected=false,paused=false):
	if construction!=null and not paused:construction.begin(self,data,dt)
	if not is_infected:
		var hit=data.get("reaction")
		bracing=0.
		shielding=0.
		if hit!=null:
			var strength=smoothstep(0.,.073,hit.age)*(1.-smoothstep(.112,.465,hit.age))
			bracing=strength if hit.part=="shoulder" else 0.
			shielding=strength if hit.part=="torso" else 0.
			recoil_side=1. if hit.side=="L" else -1.
			reaction_direction=global_basis.inverse()*hit.direction
		startled=clampf(data.get("flinch",0.)/.43,0.,1.)
		low_pose=move_toward(low_pose,1. if data.get("gait","")=="crouch" and data.get("moving",false) else 0.,dt*5.) if not paused else low_pose
		reload_phase=1.-data.reload/1.65 if data.get("reload",0.)>0 else -1.
		mag_weight=smoothstep(0.,.22,reload_phase)*(1.-smoothstep(.77,1.,reload_phase))
		var slide=smoothstep(.235,.445,reload_phase)*(1.-smoothstep(.565,.763,reload_phase))
		magazine.position=Vector3(-.062,-.145,-.06)*slide
		if rifle_pose.support_hand!=null:magazine.position.x*=slide
		if not paused:_perform(data,dt)
	super.pose(data,dt,selected,paused)
	if not is_infected:
		if reload_phase>=0 and not _dying:weapon.visible=true
		if not paused and construction!=null and (construction.working or construction.approaching) and not _dying:
			weapon.hide()
			flash.hide()
			construction.posture(self)
			construction.solve(self)
		elif not paused and construction!=null and construction.release>0. and not _dying:
			construction.blend(self,1.-construction.weight)
		elif not _dying and (data.get("receiving",false) or data.get("job","")=="aid" and data.interacting):
			weapon.hide()
			flash.hide()
		elif data.get("interacting",false) and not _dying and (construction==null or not construction.working):
			weapon.hide()
			var lift=.094*sin(clock*8.4)
			_aim_arm("L",global_transform*Vector3(-.13,1.24,.43),global_transform*Vector3(-.38,.93,.15))
			_aim_arm("R",global_transform*Vector3(.13,1.16+lift,.45),global_transform*Vector3(.37,.89,.14))
		if not paused:_expression()
	elif not paused and enemy_face!=null:enemy_face.animate(self)

func _apply_combat_gestures(health_ratio:float,firing:bool):
	super._apply_combat_gestures(health_ratio,firing)
	if is_infected:
		var stride=clock*(4.6 if role=="runner" else 2.13)+float(_visual_rng.seed%11)
		_offset_bone("Head_2",Quaternion(Vector3.UP,.125*sin(stride)) * Quaternion(Vector3.FORWARD,.085*cos(.59*stride)))
		_offset_bone("Torso",Quaternion(Vector3.RIGHT,.052*sin(1.3*stride)))
		return
	if bracing+shielding>0.:
		# Raise only the contacted shoulder or tuck the torso behind the
		# stock. Apply before the original rifle and planted-foot solvers.
		var side="L" if recoil_side>0. else "R"
		var amount=bracing+shielding
		model.position+=reaction_direction*(.056*bracing+.091*shielding)
		model.position.y-=.018*bracing+.069*shielding
		_offset_bone("Torso",Quaternion(Vector3.UP,recoil_side*(.18*bracing+.35*shielding))*Quaternion(Vector3.RIGHT,.16*shielding))
		_offset_bone("Head_2",Quaternion(Vector3.RIGHT,.115*amount)*Quaternion(Vector3.FORWARD,-.15*recoil_side*bracing))
		if bracing>0.:
			var clavicle=skeleton.find_bone("clavicle_"+side.to_lower())
			var axis=skeleton.global_basis.orthonormalized().inverse()*global_basis.z
			var base=skeleton.get_bone_global_pose(clavicle).basis.get_rotation_quaternion()
			_set_global_bone_rotation(clavicle,Quaternion(axis.normalized(),recoil_side*.29*bracing)*base)
	if low_pose>.01:
		_offset_bone("spine_01",Quaternion(Vector3.RIGHT,.284*low_pose))
		_offset_bone("spine_02",Quaternion(Vector3.RIGHT,.158*low_pose))
	var sway=sin(clock*1.27+identity)*.0085
	var drop=.212*mag_weight-.43*aim_pitch
	_offset_bone("Torso",Quaternion(Vector3.RIGHT,breathing*.015+.064*mag_weight+.177*startled)*Quaternion(Vector3.FORWARD,sway))
	_offset_bone("Head_2",Quaternion(Vector3.UP,head_turn-.352*startled)*Quaternion(Vector3.RIGHT,drop-.009*breathing+.05*alertness)*Quaternion(Vector3.FORWARD,-sway-.037*alertness))

func _two_hand_aim():
	if civilian or not is_instance_valid(weapon):return
	if reload_phase>=0:
		# Enter and leave the reload at the actual line of aim. At a high
		# window a hard switch to level would snap the muzzle on both cuts.
		rifle_pose.solve(self,lerpf(aim_pitch+.005*breathing,-.25,mag_weight),mag_weight,magazine.position)
	elif not hands_busy and _interaction=="":
		rifle_pose.solve(self,aim_pitch+.005*breathing,0.,Vector3.ZERO,recoil_side*shielding)

# Details in the same bind space as the ballistic shell. The radio lead and
# identification strip move with the head, even when the rifle recoils.
func _add_tactical_equipment(color):
	super._add_tactical_equipment(color)
	_personalize()
	_loadout()
	var kit=preload("res://hold/solids.gd").new()
	kit.name="HelmetRig"
	_anchor("Head_2").add_child(kit)
	var tape={"rifle":"9a8659","gunner":"677e81","engineer":"a4704d","medic":"898c60"}.get(role,"87846c")
	var rubber="242a25"
	var frame="555741"
	for i in 28:
		var a=i*TAU/28.
		var x=sin(a)
		var z=cos(a)
		kit.box(x*.121,1.744,-.015+z*.134,.032,.009,.011,rubber,3,a)
		kit.box(x*.122,1.761,-.015+z*.133,.032,.021,.009,tape,6,a)
		if i%4==2:kit.trim(x*.124,1.762,-.015+z*.137,.012,.029,.007,frame,3,a)
	for side in [-1,1]:
		var sx=.127*side
		kit.trim(sx,1.695,-.017,.031,.087,.078,rubber,3)
		kit.trim(sx+side*.015,1.695,-.021,.018,.064,.059,frame,3)
		kit.rod(Vector3(sx,1.773,-.044),Vector3(sx+side*.02,1.697,-.033),.007,"8b8974")
		kit.trim(sx,1.769,-.013,.011,.025,.088,frame,3)
		for i in 4:kit.box(sx+side*.007,1.771,-.046+.019*i,.005,.017,.007,rubber,3)
		for z in [-.042,.002]:kit.ball(sx+side*.024,1.696,z,.005,.008,.008,"ada58a",3)
		kit.rod(Vector3(side*.102,1.727,.05),Vector3(side*.095,1.63,.004),.009,frame,6)
		kit.trim(side*.091,1.632,.021,.009,.021,.018,rubber,3)
	kit.trim(0,1.782,.117,.061,.051,.015,frame,3)
	kit.trim(0,1.782,.127,.035,.033,.009,rubber,3)
	for dx in [-.023,.023]:
		for y in [1.765,1.797]:kit.ball(dx,y,.126,.006,.006,.006,"c3b494",3)
	kit.cable(Vector3(-.142,1.667,.003),Vector3(-.038,1.633,.115),.012,.004,rubber)
	kit.ball(-.038,1.633,.115,.034,.018,.019,rubber,6)
	kit.finish()
	for node in kit.get_children():node.visibility_range_end=13.
