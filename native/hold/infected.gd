extends "res://hold/defender.gd"
## Apartment infection rigs use one clock for animation, impact and collapse.
## The base actor remains available for the original district and soldiers.
const Surface=preload("res://hold/impact_surface.gd")
const Fall=preload("res://hold/impact_fall.gd")
const Ground=preload("res://hold/night/ground.gd")
var room_light
var pupil=.193
var eye_lux=0.
var shot_fx
var contact_surface
var pulses=[]
var marks=[]
var last_contact={}
var received=0
var fall
var flinch=0.
var reach=preload("res://hold/grapple_pose.gd").new()
var swing
var ram
var recovery
var press=preload("res://hold/door_pose.gd").new()
var rail=preload("res://hold/night/rail_brace.gd").new()
var motion
var appearance=-1
var stride_pose=preload("res://hold/infected_legs.gd").new()

func _play(clip:String,blend=.16):
	# Running uses a neutral source under the original step-driven performance.
	super._play("Idle" if clip in ["Run_Arms","Walk"] else clip,blend)

func setup(infected:bool,color:Color,kind="walker",variant=0):
	contact_driven=true
	identity=variant
	super.setup(infected,color,kind,variant if appearance<0 else appearance)
	contact_surface=Surface.new(self)

# The original three marks are all on the chest. Place each new scuff on
# its own weighted vertex instead, even while the sleeve is swinging.
func _add_wound_detail():pass

func _scuff(shot):
	if shot.vertex<0:return
	var node=MeshInstance3D.new()
	var mesh=SphereMesh.new()
	mesh.radius=.014
	mesh.height=.005
	mesh.radial_segments=10
	mesh.rings=4
	node.mesh=mesh
	node.material_override=_material(Color("412c29"),0.,.87)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if marks.size()==4:marks.pop_front().node.queue_free()
	marks.append({"node":node,"index":shot.vertex})
	_place_marks()

func _place_marks():
	if marks.is_empty():return
	contact_surface.pose(marks)
	for mark in marks:
		var point=contact_surface.vertex(mark.index)
		var n=contact_surface.normal(mark.index)
		mark.node.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,n)),point+n*.0005)

func hide_spray():
	_particles=_particles.filter(func(p):return p.kind not in ["blood","stain"])
	_tick_particles(0.)

func _spawn_hit_spray(contact=null):
	if shot_fx==null or contact==null:
		super._spawn_hit_spray(contact)
		return
	shot_fx.impact(contact)
	for j in [0,1,4][shot_fx.mode]:
		var velocity=contact.normal*.55+contact.direction*.19+Vector3(_visual_rng.randf_range(-.4,.4),_visual_rng.randf_range(.12,.8),_visual_rng.randf_range(-.4,.4))
		_add_particle(contact.to,velocity,Color("652d2c"),Vector3(.009,.015,.009),1.21,false,"blood")
		_particles.back().floor=-1.

func take_contact(shot):
	if shot.target_id!=identity or _dying or shot.serial<=last_contact.get("serial",-1):return
	last_contact=shot.duplicate()
	received+=1
	_spawn_hit_spray(shot)
	set_process(false)
	_scuff(shot)
	if shot.fatal:
		# Keep the exact pose, including earlier partial hits, at the handoff.
		_bone_base.clear()
		# Contacts earlier in this same step have not yet contributed
		# to the frozen pose. Keep their pending impulses exactly once.
		pulses=pulses.filter(func(p):return p.age==0.)
		_dying=true
		_last_hp=0.
		_death_time=0.
		_death_length=1.06
		fall=Fall.new(self,shot)
	var local=global_basis.inverse()*shot.direction
	var lever=to_local(shot.to)
	var torque=clampf(lever.cross(local).y*3.,-1.,1.)
	pulses.append({"age":0.,"delta":local,"torque":torque,"part":shot.part,"side":shot.side,
		"duration":(.31 if shot.part=="arm" else .44 if shot.part=="torso" else .57)*(.91 if role=="runner" else 1.)})

# Rotate in the actor's axes instead of assuming the imported left and
# right bones have identical local axes. Cache the unmodified pose once.
func turn(label,axis:Vector3,angle:float):
	if absf(angle)<.000001 or axis.length_squared()<.000001:return
	var id=skeleton.find_bone(label)
	var relative=skeleton.global_basis.orthonormalized().inverse()*global_basis*axis.normalized()
	var base=skeleton.get_bone_global_pose(id).basis.get_rotation_quaternion()
	_set_global_bone_rotation(id,Quaternion(relative.normalized(),angle)*base)

func _impulses():
	flinch=0.
	var budget=1.42
	for i in range(pulses.size()-1,-1,-1):
		var hit=pulses[i]
		var t=hit.age/hit.duration
		var w=smoothstep(0.,.16,t)*(1.-smoothstep(.17,1.,t))
		w=minf(w,budget)
		budget-=w
		if w<=0.:continue
		flinch=maxf(flinch,w)
		var d=hit.delta
		var side=1. if hit.side=="L" else -1.
		var bend=Vector3.UP.cross(d)
		var shift=d*w
		if hit.part=="arm":
			var arm="UpperArm."+hit.side
			var elbow="LowerArm."+hit.side
			var limb=global_basis.inverse()*(contact_surface.joint(elbow)-contact_surface.joint(arm)).normalized()
			turn("Torso",Vector3.UP,.115*hit.torque*w)
			turn(elbow,Vector3.FORWARD,side*.19*w*(1.-smoothstep(.14,.55,t)))
			turn("mixamorig_"+("Left" if side>0. else "Right")+"Shoulder",Vector3.UP,.21*hit.torque*w)
			turn(arm,limb.cross(d),.48*w)
			turn(elbow,Vector3.RIGHT,-.24*w)
			model.position+=shift*.024
		elif hit.part=="torso":
			turn("mixamorig_Spine",bend,.185*w*Vector2(d.x,d.z).length())
			turn("mixamorig_Spine1",Vector3.RIGHT,.22*w)
			turn("Torso",Vector3.UP,.175*w*hit.torque)
			turn("Head_2",Vector3.RIGHT,-.135*w*smoothstep(.025,.21,t))
			model.position+=shift*.063+Vector3.DOWN*.052*w
		else:
			var leg="mixamorig_"+("Left" if side>0. else "Right")
			turn(leg+"UpLeg",Vector3.RIGHT,-.46*w)
			turn(leg+"Leg",Vector3.RIGHT,.73*w)
			turn(leg+"Foot",Vector3.RIGHT,-.25*w)
			turn("Hips",Vector3.FORWARD,.115*w*side)
			turn("Torso",Vector3.BACK,.14*w*side)
			model.position+=shift*.044+Vector3(-side*.058,-.092,0.)*w
		turn("Head_2",bend,.058*w)

func _apply_combat_gestures(health_ratio:float,firing:bool):
	super._apply_combat_gestures(health_ratio,firing)
	if motion!=null:stride_pose.upper(self,motion)
	if swing!=null:reach.lean(self,swing)
	if ram!=null:press.lean(self,ram)
	if enemy_face!=null:enemy_face.Cast.bearing(self,enemy_face.person)
	_impulses()

func _step(dt):
	for i in range(pulses.size()-1,-1,-1):
		pulses[i].age+=dt
		if pulses[i].age>=pulses[i].duration:pulses.remove_at(i)
	# A fragment may have crossed the next stair nosing since the last step.
	for bit in _particles:
		if bit.kind=="blood":
			var point=bit.position+(bit.velocity+Vector3.DOWN*9.8*dt)*dt
			if shot_fx!=null:
				var hit=shot_fx.trace(bit.position,point)
				if not hit.is_empty() or shot_fx.mode==0:
					if not hit.is_empty():shot_fx.stain(hit)
					bit.life=0.
			elif Ground.on_flight(point):bit.floor=Ground.surface(point)[1]+.003
	_tick_particles(dt)

func step_live(data,dt):
	_step(dt)
	if not _placed:rotation.y=data.heading
	motion=data.get("motion")
	if motion!=null:
		# Preserve the measured gait on uninterrupted steps. A stop can
		# restart the foot plan on the opposite side of the stride cycle.
		var phase=cos(motion.clock)
		# A lunge plants both feet and freezes the old stride clock.
		# Move the shoulder load to the trailing support before the
		# reaching foot lifts. Rejoin the actual swing during toe-off.
		var grip=data.get("swing")
		if grip!=null and grip.resolved and grip.elapsed>=grip.finish-.175:
			var to_lift=grip.finish-.065-grip.elapsed
			var seed=1. if grip.arm=="L" else -1.
			if to_lift>0.:
				phase=lerpf(phase,seed,1.-smoothstep(-.012,.11,to_lift))
			elif grip.elapsed<grip.finish:
				phase=lerpf(seed,phase,smoothstep(0.,.065,-to_lift))
		if motion.settling:stride_pose.braking=true
		if stride_pose.braking:
			stride_pose.arm_wave=move_toward(stride_pose.arm_wave,phase,dt*13.4)
			stride_pose.braking=not is_equal_approx(stride_pose.arm_wave,phase)
		else:stride_pose.arm_wave=phase
	swing=data.get("swing")
	var prior=ram
	ram=data.get("ram")
	if prior!=null and ram==null and prior.weight>.035 and swing==null:
		recovery=preload("res://hold/lost_support.gd").new(self,prior)
	if recovery!=null and (ram!=null or swing!=null or recovery.advance(dt)):recovery=null
	if swing!=null:_melee_time=0.
	if ram!=null:rotation.y=lerp_angle(rotation.y,PI,.42*ram.weight)
	pose(data,dt)
	if ram!=null:rotation.y=lerp_angle(rotation.y,PI,ram.weight)
	if motion!=null:
		stride_pose.solve(self,motion,dt)
		reach.clearance=stride_pose.slip
		if not motion.loaded[0] and not motion.loaded[1]:
			reach.clearance=INF
			for sole in motion.soles:
				reach.clearance=minf(reach.clearance,sole.origin.y-Ground.surface(sole.origin)[1])
	if recovery!=null:recovery.unload(self)
	if swing!=null:reach.solve(self,swing)
	rail.solve(self,swing)
	if enemy_face!=null:
		enemy_face.follow(self,dt)
		if ram!=null:press.solve(self,ram)
		elif recovery==null:enemy_face.tailor.hand_load(rail.side,rail.support_pressure)
		if room_light!=null and dt>0.:
			eye_lux=room_light.illumination_at(enemy_face.head_frame(self)*Vector3(0.,1.70705,.074775))
			var target=.119+.086/(1.+pow(eye_lux/.105,1.65))
			pupil=move_toward(pupil,target,dt*(.094 if target<pupil else .051))
			enemy_face.iris.set_shader_parameter("pupil",pupil)
	if is_processing():set_process(false)
	if enemy_face!=null and (flinch>0. or swing!=null or ram!=null or enemy_face.leave_gate>0.):enemy_face.animate(self,flinch)
	_place_marks()

func step_fall(dt):
	_step(dt)
	if _death_time>=_death_length:return
	_death_time=minf(_death_length,_death_time+dt)
	for bone in _bone_base:skeleton.set_bone_pose_rotation(bone,_bone_base[bone])
	_bone_base.clear()
	model.transform=fall.start
	_impulses()
	fall.settle(self,_death_time)
	if enemy_face!=null:enemy_face.animate(self,flinch,smoothstep(.11,.42,_death_time))
	_place_marks()

# Particles and the original Death clip normally run on render time.
# A stopped simulation must never get a second update from that clock.
func _process(_dt):pass
