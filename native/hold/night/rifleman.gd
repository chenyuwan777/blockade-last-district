extends "res://hold/defender.gd"
## Keep the live combat AnimationPlayer and hand IK. Never play a second BVH
## over it. The same character asset factory is used by the inspection studio.
const Wardrobe=preload("res://sentinel/wardrobe.gd")
const Resident=preload("res://sentinel/chen.gd")
var outfit
var rest_error=0.
var field=Wardrobe.FieldPose.new()
var tool_hands=[]
var pressing=false
var at_board=false
var transit=0.
var tuck=0.
var recovery_limit=1.
var protect_side=""
var guard_weight=0.
var press_weight=0.
var posed_in_rain=false
var shot_id=-1
var shown_id=-1
var flashes=0
var shot_time=-2.
var shot_age=2.
var impulse=0.
var carry=0.
var yaw_sign=1.
var detail
var shot_fx
var recoil_enabled=true
var sleeve_camera
var timber_blink=0.
var lighting
var eye_center:Vector3
var legs=preload("res://hold/night/leg_pose.gd").new()
var feet
var tracking=preload("res://hold/night/sight_transfer.gd").new()
var previous_chest
var strap=preload("res://hold/night/weapon_sling.gd").new()

class Driver:
	var rig
	var actor
	var skin=Skin.new()
	var pose=[]
	var clip=0
	func init(who):
		rig=who.skeleton
		actor=who
		var file=FileAccess.open("res://sentinel/capture.bin",FileAccess.READ)
		var n=file.get_32()
		var tracks=file.get_32()
		file.seek(8+tracks*4)
		var rest=file.get_buffer(n*12).to_vector3_array()
		assert(n==rig.get_bone_count())
		for i in n:
			var bind=rig.get_bone_global_rest(i)
			actor.rest_error=maxf(actor.rest_error,bind.origin.distance_to(rest[i]))
			skin.add_bind(i,bind.affine_inverse())
			pose.append(Transform3D.IDENTITY)
		assert(rig.find_bone("Head_2")==6 and rig.find_bone("Torso")==4)
	func bind(mesh):
		mesh.skin=skin
		mesh.skeleton=mesh.get_path_to(rig)
		mesh.custom_aabb=AABB(Vector3(-1.27,-.67,-1.7),Vector3(2.54,3.24,3.4))
	func socket(_root,id,label):
		var anchor=actor._anchor(rig.get_bone_name(id))
		anchor.name=label
		return anchor
	func sync():
		for i in [4,6]:pose[i]=rig.get_bone_global_pose(i)*skin.get_bind_pose(i)

func _dress(node,_color):
	if node is MeshInstance3D:node.visible=false
	for child in node.get_children():_dress(child,_color)

func _add_tactical_equipment(_color):
	rifle_pose.support_hand=preload("res://hold/night/support_hand.gd").new()
	weapon=MeshInstance3D.new()
	add_child(weapon)
	_loadout()
	var bounds=weapon.mesh.get_aabb()
	_rifle_ratio=.85/bounds.size.x
	_rifle_center=bounds.get_center()
	flash=MeshInstance3D.new()
	var spark=SphereMesh.new()
	spark.radius=.032
	spark.height=.105
	flash.mesh=spark
	flash.rotation.x=PI/2.
	flash.material_override=_material(Color("ffca81"))
	flash.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.visible=false
	add_child(flash)
	flash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.material_override.emission_enabled=true
	flash.material_override.emission=Color("ffb444")
	flash.material_override.emission_energy_multiplier=3.4
	_muzzle_light=OmniLight3D.new()
	_muzzle_light.light_color=Color("ffb261")
	_muzzle_light.omni_range=1.65
	_muzzle_light.shadow_enabled=false
	_muzzle_light.hide()
	add_child(_muzzle_light)
	identity=ROLE.find(role)
	assert(identity>=0)
	outfit=Wardrobe.new() if identity==0 else Resident.new(role)
	outfit.name=["LUXIAO","CHENCHUAN","LINYE","ZHOUYUE"][identity]
	add_child(outfit)
	outfit.take=Driver.new()
	outfit.take.init(self)
	outfit.has_rest=identity==0
	outfit._actor()
	rifle_pose.support_hand.bind_skin(outfit.get_node("LeftHand"))
	for label in ["LeftHand","RightHand"]:tool_hands.append(outfit.get_node(label).material_override)
	outfit.take.sync()
	eye_center=outfit.eyes[0].get_parent().position.lerp(outfit.eyes[1].get_parent().position,.5)
	outfit._animate(0.,field)
	detail=preload("res://hold/night/field_detail.gd").new(self)
	var sling=_anchor("Torso")
	stowed_rifle=MeshInstance3D.new()
	stowed_rifle.mesh=weapon.mesh
	var basis=Basis(Vector3.FORWARD,1.19).scaled(Vector3.ONE*_rifle_ratio)
	stowed_rifle.transform=Transform3D(basis,Vector3(.245,1.084,-.062)-basis*_rifle_center)
	sling.add_child(stowed_rifle)
	stowed_rifle.hide()
	strap.fit(self)
	# The engineer keeps the shorter work stance for bracing a beam.
	if identity in [0,1,3]:
		rifle_pose.cheek=preload("res://hold/night/cheek_rest.gd").new()
		rifle_pose.cheek.fit(self)

func _expression():
	# Called after the weapon and both hands finish solving. Read the
	# current bone pose directly, before BoneAttachment3D's deferred update.
	outfit.take.sync()
	var head=_head_transform()
	if lighting!=null:field.illumination=lighting.illumination_at(head*eye_center)
	field.attention=maxf(alertness,mag_glance)
	field.gaze=look+tracking.lead*(1.-mag_glance)
	field.gaze.y+=.074*aim_pitch*alertness*(1.-mag_glance)
	field.converge=.42
	if mag_glance>0.:
		# Receiver +X points along the barrel. In the scan +Z is forward
		# and negative elevation is down, hence the separate conversion.
		var delta=head.affine_inverse()*magazine.to_global(Vector3(-.011,-.085,0.))-eye_center
		var azimuth=atan2(delta.x,maxf(delta.z,.01))
		field.gaze.x+=clampf(azimuth,-.132,.132)*mag_glance
		var elevation=atan2(delta.y,Vector2(delta.x,delta.z).length())
		field.gaze.y=lerpf(field.gaze.y,clampf(elevation,-.116,.118),mag_glance*.5)
		field.converge=lerpf(.42,clampf(1./maxf(delta.length(),.1),.42,1.72),mag_glance)
	if construction!=null and construction.working:
		var aim=head.affine_inverse()*construction.goal-eye_center
		var gaze=Vector2(atan2(aim.x,aim.z),atan2(aim.y,Vector2(aim.x,aim.z).length()))
		field.gaze=field.gaze.lerp(gaze.clamp(Vector2(-.17,-.116),Vector2(.17,.118)),construction.weight)
		field.attention=1.
		field.converge=1.62
	field.flinch=maxf(timber_blink,smoothstep(.33,.82,startled))*(1.-smoothstep(.85,1.,startled))
	field.exertion=fatigue
	field.hurt=maxf(injury,.82*(bracing+shielding))
	if rifle_pose.cheek!=null:
		var watch=rifle_pose.cheek
		field.gaze.x=lerpf(field.gaze.x,clampf(watch.sightline*.29,-.16,.16),watch.protect)
		field.attention=maxf(field.attention,.91*watch.protect)
		field.exertion=maxf(field.exertion,.47*watch.protect)
	if identity==0:
		outfit.skin.set_shader_parameter("strain",clampf(injury*.42+fatigue*.36+alertness*.22,0.,1.))
		outfit.irises.set_shader_parameter("lid",maxf(outfit.blink,.92*(bracing+shielding)))
	field.flinch=maxf(field.flinch,.92*(bracing+shielding))
	field.closed=_dying

func _head_transform()->Transform3D:
	return skeleton.global_transform*skeleton.get_bone_global_pose(6)*outfit.face.get_parent().transform

func eye_position()->Vector3:
	return _head_transform()*eye_center

# Query the accessory in this frame's skeleton, even on an immediate cut
# before the engine updates the deferred BoneAttachment3D nodes.
func equipment_pose()->Transform3D:
	if sleeve_camera!=null:
		var target=sleeve_camera.world(skeleton,outfit.take.skin)
		return Transform3D(global_basis*Basis(Vector3.UP,sleeve_camera.yaw-.32),target)
	var node=outfit.gear_target
	var local=Transform3D.IDENTITY
	while not node is BoneAttachment3D:
		local=node.transform*local
		node=node.get_parent()
	return skeleton.global_transform*skeleton.get_bone_global_pose(node.bone_idx)*local

func bind_lighting(source):
	_muzzle_light.shadow_enabled=true
	_muzzle_light.shadow_bias=.019
	_muzzle_light.shadow_normal_bias=.12
	_muzzle_light.light_size=.018
	lighting=source
	field.illumination=lighting.illumination_at(eye_position())
	# Establish the starting adaptation once at deployment, never on a cut.
	outfit.pupil=field.pupil_target()
	outfit.irises.set_shader_parameter("pupil",outfit.pupil)

func _work_pressure():
	if construction==null or not construction.working:
		if pressing:
			for material in tool_hands:material.set_shader_parameter("work_pressure",Vector2.ZERO)
			pressing=false
		return
	pressing=true
	var state=construction.brace
	for j in 2:
		var side=1.-2.*j
		var grip=smoothstep(.155,.25,state.elapsed)
		var button=0.
		if side==state.side:
			grip*=1.-smoothstep(.83,.885,state.elapsed)
			button=smoothstep(1.3,1.455,state.elapsed)
		var material=tool_hands[j]
		material.set_shader_parameter("work_pressure",state.pressure(side) if construction.paneling else Vector2(grip,button))
		material.set_shader_parameter("world_to_beam",state.beam.affine_inverse())
		material.set_shader_parameter("beam_extent",state.HALF)
		material.set_shader_parameter("latch_center",state.pin(side))

func _ground_height(data:Dictionary)->float:
	var p=data.point
	if p.y>0. and p.y<legs.Ground.S.H:
		# Follow a continuous hip path through the flight. Keep the
		# tactical elevation (the tread under the body) in the simulation.
		var edge=minf(p.y,legs.Ground.S.H-p.y)
		return p.y+.5*legs.Ground.RISE*smoothstep(0.,.28,edge)-data.elevation
	return 0.

func _protect_arm():
	if guard_weight<=0. or protect_side=="" or _dying:return
	var healthy="R" if protect_side=="L" else "L"
	var s=1. if protect_side=="L" else -1.
	var anchor=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("UpperArm."+protect_side)).origin)
	var wrist=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Index1."+healthy)).origin)
	var brace=anchor+global_basis*Vector3(-s*.11,-.084,.14)
	_aim_arm(healthy,wrist.lerp(brace,guard_weight),to_global(Vector3(-s*.35,1.01,.27)))
	construction.fingers(self,healthy,-s,.36*guard_weight)
	if not hands_busy:
		var injured=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Index1."+protect_side)).origin)
		_aim_arm(protect_side,injured.lerp(to_global(Vector3(s*.18,1.08,.32)),guard_weight),to_global(Vector3(s*.36,1.02,.03)))
	outfit.take.sync()

func _perform(data,dt):
	super._perform(data,dt)
	if tracking.active:aim_pitch=tracking.pitch
	var raise=data.get("sight",0.)
	if raise>0.:aim_pitch=lerpf(aim_pitch,data.sight_pitch,.87*raise)

func _two_hand_aim():
	if transit>0. and (reload_phase>=0. or not hands_busy and _interaction==""):
		# Only lower the stock once the fingers have released the seated
		# magazine. Keep the hand targets in rifle space during the blend.
		var pitch=lerpf(aim_pitch+.005*breathing,-.96,transit)+.018*feet.impact*transit
		if reload_phase>=0.:
			rifle_pose.solve(self,lerpf(pitch,-.25,mag_weight),mag_weight,magazine.position)
		else:rifle_pose.solve(self,pitch,0.,Vector3.ZERO,recoil_side*shielding)
	elif at_board and reload_phase<0.:
		# Carry the muzzle above the planks while holding the closed post.
		rifle_pose.solve(self,.51+.005*breathing)
	elif feet!=null and feet.stair_mix>0. and not hands_busy and _interaction=="" and reload_phase<0.:
		var aim=aim_pitch+.005*breathing
		if alertness<.55:aim+=.14*feet.incline+.024*feet.impact
		rifle_pose.solve(self,aim,0.,Vector3.ZERO,recoil_side*shielding)
	else:super._two_hand_aim()

func _apply_combat_gestures(health_ratio:float,firing:bool):
	super._apply_combat_gestures(health_ratio,firing)
	if recoil_enabled and shot_age<.22:
		var shoulder=smoothstep(.018,.074,shot_age)*(1.-smoothstep(.078,.185,shot_age))
		var lag=smoothstep(.044,.096,shot_age)*(1.-smoothstep(.104,.22,shot_age))
		_offset_bone("clavicle_r",Quaternion(Vector3.UP,-.032*shoulder))
		_offset_bone("Head_2",Quaternion(Vector3.RIGHT,.024*lag))
		_offset_bone("Torso",Quaternion(Vector3.UP,.012*shoulder*yaw_sign))
	if construction!=null and construction.working and construction.paneling:
		var state=construction.brace
		model.position+=Vector3(0.,(-.153+.105*state.lift)*(1.-state.release),-.075-.045*state.release)*construction.weight
	elif at_board:
		model.position.z-=.12
	elif construction!=null and construction.left_window:
		model.position.z-=.12*construction.weight
	if press_weight>0.:
		_offset_bone("Torso",Quaternion(Vector3.RIGHT,.155*press_weight))
		_offset_bone("Head_2",Quaternion(Vector3.RIGHT,.064*press_weight))
	if guard_weight>0.:
		_offset_bone("Torso",Quaternion(Vector3.FORWARD,(.078 if protect_side=="L" else -.078)*guard_weight))
	if feet!=null and not _dying:
		if absf(feet.chest_turn)+absf(feet.twist)>.0001 and not hands_busy and not firing:
			var axis=skeleton.global_basis.orthonormalized().inverse()*Vector3.UP
			var hips=skeleton.get_bone_global_pose(1).basis.get_rotation_quaternion()
			_set_global_bone_rotation(1,Quaternion(axis,-feet.chest_turn*.097)*hips)
			var spine=skeleton.find_bone("Torso")
			var trunk=skeleton.get_bone_global_pose(spine).basis.get_rotation_quaternion()
			_set_global_bone_rotation(spine,Quaternion(axis,feet.chest_turn*.17+feet.twist*.075)*trunk)
			_offset_bone("Head_2",Quaternion(Vector3.UP,.08*feet.twist))
		if transit>0. and (reload_phase>=0. or not hands_busy) and not firing:
			var narrow=transit*(.16+.22*absf(feet.twist))
			_offset_bone("Torso",Quaternion(Vector3.UP,narrow))
			_offset_bone("Head_2",Quaternion(Vector3.UP,-.76*narrow))
		if moving and not hands_busy and not firing:
			var roll=feet.shoulder*(.053 if feet.sprinting else .027)
			_offset_bone("Torso",Quaternion(Vector3.UP,roll))
			_offset_bone("clavicle_r",Quaternion(Vector3.RIGHT,-.45*roll))
			_offset_bone("Head_2",Quaternion(Vector3.UP,-.6*roll))
		if feet.lean!=Vector2.ZERO and not hands_busy:
			var lean=feet.lean
			_offset_bone("spine_01",Quaternion(Vector3.RIGHT,lean.x*.57)*Quaternion(Vector3.BACK,lean.y))
			_offset_bone("Torso",Quaternion(Vector3.RIGHT,.43*lean.x))
			_offset_bone("Head_2",Quaternion(Vector3.RIGHT,-.62*lean.x)*Quaternion(Vector3.BACK,-lean.y*.62))
		# Retain chest momentum through Walk / Run clip changes. Apply
		# before the two arm targets and never filter a weapon afterwards.
		var torso=skeleton.find_bone("Torso")
		var world=skeleton.global_basis.orthonormalized()
		var chest=(world*skeleton.get_bone_global_pose(torso).basis).orthonormalized().get_rotation_quaternion()
		if previous_chest!=null and moving and not hands_busy and not firing and bracing+shielding==0.:
			var angle=previous_chest.angle_to(chest)
			if angle>legs.delta*8.5:
				chest=previous_chest.slerp(chest,legs.delta*8.5/angle)
				_set_global_bone_rotation(torso,world.get_rotation_quaternion().inverse()*chest)
		previous_chest=chest
		legs.solve(self,feet)
	if rifle_pose.cheek!=null and not _dying:rifle_pose.cheek.seat(self)
	if tracking.active and not _dying:
		_offset_bone("Head_2",Quaternion(Vector3.UP,tracking.lead.x*.59))

# The rain sweep needs each fixed pose even when the display groups steps.
# Consume that pose once on the next view sync, without advancing it twice.
func pose_in_rain(data,dt,_fired):
	posed_in_rain=false
	lighting.sync_pane()
	pose(data,dt)
	posed_in_rain=true

func response(now):
	shot_age=maxf(0.,now-shot_time)
	var rise=smoothstep(0.,.037,shot_age)
	var settle=1.-smoothstep(.04,.17,shot_age)
	var rebound=smoothstep(.125,.17,shot_age)*(1.-smoothstep(.17,.223,shot_age))
	rifle_pose.lift=(carry*(1.-rise)+impulse*(rise*settle-.055*rebound)) if recoil_enabled else 0.
	rifle_pose.yaw=rifle_pose.lift*yaw_sign*.133
	rifle_pose.compression=.0035*rise*settle if recoil_enabled else 0.

func align_bore(at):
	# Iterate about the butt, with both hand targets and the cheek in the
	# loop. Do not rotate a detached muzzle flash to fake a corrected line.
	var local=to_local(at)
	for i in 9:
		var axis=weapon.basis.x.normalized()
		var pivot=weapon.transform*Vector3(-.385,.016,0.)
		var goal=pivot.direction_to(local)
		if axis.distance_squared_to(goal)<.0000000004:break
		rifle_pose.bore=goal
		rifle_pose.solve(self,aim_pitch)
	rifle_pose.bore=Vector3.ZERO
	if rifle_pose.cheek!=null:rifle_pose.cheek.cushion.sync(self,rifle_pose.cheek.mount)
	strap.sync(self)

func discharge(shot,man):
	if shot.serial<=shot_id:return
	tracking.follow_through=weapon.global_basis.x.normalized()
	tracking.discharge_target=shot.target_id
	recovery_limit=1.
	shot_time=shot.time
	shot_id=shot.serial
	carry=rifle_pose.lift
	var degrees=1.34 if role=="gunner" else 1.69
	impulse=deg_to_rad(degrees+(.19 if man.has("wound") else 0.))+.3*carry
	yaw_sign=1. if shot_id%2 else -1.
	response(shot_time)
	shot.muzzle=flash.global_position
	shot.port=weapon.to_global(Vector3(-.046,.021,.042))
	shot.recoil_played=true
	super.shoot()
	if shot_fx!=null:shot_fx.fire(shot,global_basis)

func _spawn_casing():
	if shot_fx==null:super._spawn_casing()

func show_pulse(allow_light):
	# A display may have crossed the entire short pulse. Present it once.
	var pending=shown_id!=shot_id
	if pending:
		shown_id=shot_id
		flashes+=1
	var hot=(pending or shot_age<.048) and not _dying and weapon.visible
	flash.visible=hot
	_muzzle_light.visible=hot and allow_light
	if not hot:return false
	var decay=1. if pending else 1.-smoothstep(.005,.048,shot_age)
	_muzzle_light.position=flash.position
	_muzzle_light.light_energy=.85*decay
	flash.basis=weapon.basis.orthonormalized()*Basis.from_scale(Vector3(2.42,.56,.68)*(.4+.6*decay))
	return true

func pose(data:Dictionary,dt:float,selected=false,paused=false):
	if posed_in_rain:
		posed_in_rain=false
		if data.point.is_equal_approx(global_position):return
	if paused and _placed:
		_paused=true
		return
	var shelter=data.get("job","")=="shelter" and data.has("wound") and data.hp>0. and data.reload<=0.
	if shelter:protect_side=data.wound.side
	var holding=shelter and not data.get("receiving",false)
	if not paused:
		guard_weight=move_toward(guard_weight,1. if holding else 0.,dt*5.)
		press_weight=smoothstep(.14,1.39,data.elapsed)*(1.-smoothstep(3.15,3.57,data.elapsed)) if data.get("sheltered",false) and data.job=="aid" else 0.
	# Draw the rifle down before a fast ground-level pivot. Use the
	# commanded travel direction, not hand speed, to anticipate the turn.
	if not paused:
		var running=data.get("moving",false) and data.get("gait","")=="rush" and data.get("job","")=="" and data.reload<=0.
		var demand=0.
		if running and data.has("course") and data.get("close_watch",0.)<=0.:
			var dir=data.get("travel_dir",Vector3.ZERO)
			if not dir.is_zero_approx() and absf(dir.y)<.05:
				demand=.86*smoothstep(.33,1.31,absf(angle_difference(rotation.y,atan2(dir.x,dir.z))))
		tuck=move_toward(tuck,demand,dt*(2.86 if demand>tuck else 2.85))
	transit=maxf(tuck,data.get("carry",0.))
	if transit>0. and data.reload>0.:
		var stage=1.-data.reload/1.65
		transit*=1.-smoothstep(.0,.18,stage)+smoothstep(.79,1.,stage)
	var right_sash=construction!=null and construction.window!=null and data.get("station",-1)==1 and data.get("hold_slot",data.get("slot",-1))==0
	at_board=right_sash and construction.window.secured and data.get("target",-1)<0
	timber_blink=construction.window.blink if right_sash else 0.
	feet=data.get("feet")
	legs.delta=0. if paused else dt
	if not paused and rifle_pose.cheek!=null:
		var at_window=data.get("station",-1)==1 and not at_board and data.get("job","")=="" and data.hp>0.
		var watching=role=="gunner" and at_window and tracking.active and tracking.from_id>=0
		rifle_pose.cheek.advance(data,dt,watching)
		if identity!=0:
			# As the stairwell closes, break cheek weld and slide
			# the stock back outside the arm instead of overreaching.
			var close=smoothstep(.12,.76,rifle_pose.cheek.protect)
			rifle_pose.cheek.mount*=1.-close
			rifle_pose.cheek.weight*=1.-close
	legs.restore(skeleton)
	rifle_pose.support_hand.restore(skeleton)
	var previous_yaw=field.gaze.x
	if not paused:tracking.follow(self,data,dt)
	rifle_pose.settle=0.
	if tracking.active and tracking.point==null and shot_age<.42 and not tracking.follow_through.is_zero_approx():
		var stay=data.target==tracking.discharge_target and data.reload<=0.
		var recovered=1.-smoothstep(.262,.412,shot_age) if stay else 1.-smoothstep(.015,.154,shot_age)
		# An earlier discharge may already have been released while
		# the body tracked a nearer target. Never pull the stock back to
		# that old world axis when its victim becomes eligible again.
		recovery_limit=minf(recovery_limit,recovered)
		rifle_pose.settle=recovery_limit
		rifle_pose.rest_axis=tracking.follow_through
	var sample=data
	if not paused and tracking.active and dt>0.:
		sample=data.duplicate()
		sample["visual_yaw"]=tracking.yaw
	super.pose(sample,dt,selected,paused)
	rifle_pose.support_hand.pressure(self)
	_work_pressure()
	if not paused:field.gaze.x=lerpf(previous_yaw,field.gaze.x,1.-exp(-dt*32.))
	# Keep the receiver on the sling until the returning hands can grasp it.
	var on_sling=at_board and construction.left_window and construction.release>.05
	if shelter:_protect_arm()
	if on_sling or shelter:weapon.hide()
	stowed_rifle.visible=(shelter or on_sling or data.get("interacting",false) or (construction!=null and construction.approaching)) and not _dying
	if rifle_pose.cheek!=null:rifle_pose.cheek.cushion.sync(self,rifle_pose.cheek.mount)
	strap.sync(self)
	if paused:outfit.take.sync()
	outfit.take.clip=2 if data.get("target",-1)>=0 else 0
	outfit._animate(0. if paused else dt,field)
	if outfit.aid_bag!=null:
		outfit.aid_bag.advance(data.point,global_basis,0. if paused else dt)
