extends RefCounted
## Left hand fit for the scanned rifleman's weighted hand mesh. Positions in
## metres from the weapon origin, rotations from the rig's +X arm bind pose.
## The handguard and the detachable magazine have different cross sections.
const GUARD_WRIST=Vector3(.063718,-.067271,-.081613)
const MAG_WRIST=Vector3(-.067943,-.098266,-.086157)
const GUARD_ROLL=Quaternion(-.798721,-.034206,-.594797,-.084204)
const MAG_ROLL=Quaternion(-.743437,-.155594,-.159909,.630493)
const DIGITS=["index","middle","ring","pinky","thumb"]
# One row per digit. Three flexion angles, knuckle spread and axial roll.
# The thumb uses its own saddle joint and opens around the back edge.
const GUARD=[
	[.533456,.690361,.427350,.117580,-.022048],
	[.624644,.841999,.265824,.078992,.015454],
	[.711611,.746929,.255022,.032366,.006017],
	[.545091,.938742,.310437,.040390,.035336],
	[1.048936,-.163837,-.093031,.476284,-.877231]]
const MAG=[
	[.725396,.903735,.731817,.039731,.021755],
	[.736388,1.198737,.701122,-.028462,-.030474],
	[.763891,1.123955,.796143,-.017439,-.034268],
	[.689053,1.018468,.740768,-.012117,-.026807],
	[.814073,-.679626,-.956604,.768090,.281664]]
const GRASP=.213
const RELEASE=.79
# Wrist in receiver coordinates. Fingers are curled relative to the
# actual right-hand bind lengths, with index along the side of the receiver.
const RIGHT_WRIST=Vector3(-.190902,-.109538,.046274)
const RIGHT_ROTATION=Quaternion(-.16066192,.61919059,.75982797,-.11598371)
const RIGHT_FLEX=[
	[-.0096999,.6901194,0.,-.0316882,.2727624],
	[1.2339661,.5924743,.1,.1277387,.339868],
	[1.0783241,.7270221,.4283328,-.2559039,-.2070054],
	[.7960872,.7666057,.6599568,.0268221,-.0165289],
	[.6873229,-.5027935,-.9080147,-.6095975,.1828972]]
var firing_joints=[]
var travel=0.
var transfer=0.
var joints=[]
var original_positions={}
var sections=PackedVector4Array()
var half_span:Vector3
var skin:ShaderMaterial

func set_sections(instances):
	sections.clear()
	for item in instances:
		var section:Transform3D=item[0]
		var axis=section.basis.x.normalized()
		sections.append(Vector4(section.origin.x,section.origin.y,axis.x,axis.y))
		half_span=section.basis.get_scale()*.5

func bind_skin(hand):
	# Solo and the other hand keep their own uncompressed skin response.
	skin=hand.material_override.duplicate()
	hand.material_override=skin
	skin.set_shader_parameter("sections",sections)
	skin.set_shader_parameter("half_span",half_span)

func pressure(actor):
	var phase=actor.reload_phase
	var weight=smoothstep(.205,.235,phase)*(1.-smoothstep(.764,.796,phase))
	if not actor.weapon.visible or actor._dying:weight=0.
	if weight>0.:skin.set_shader_parameter("world_to_magazine",actor.magazine.global_transform.affine_inverse())
	skin.set_shader_parameter("squeeze",weight)

func target(actor,info):
	# Reach full contact before the first displacement. Keep the entire
	# grip fixed to the moving mesh until it has been seated for two ticks.
	var phase=actor.reload_phase
	travel=clampf(minf(phase/GRASP,(1.-phase)/(1.-RELEASE)),0.,1.)
	transfer=smoothstep(.05,.87,travel)
	var lift=sin(PI*smoothstep(0.,1.,travel))
	var wrist=GUARD_WRIST.lerp(MAG_WRIST,transfer)+Vector3(0.,-.059,-.065)*lift
	var turn=GUARD_ROLL.normalized().slerp(MAG_ROLL.normalized(),smoothstep(.15,.80,travel))
	var rotation=actor.weapon.basis.orthonormalized()*Basis(turn)*info.rest
	return {"rotation":rotation,"contact":wrist/actor._rifle_ratio+actor.magazine.position,"offset":Vector3.ZERO}

func elbow_pole(actor,original:Vector3,wrist:Vector3,rotation:Basis,info)->Vector3:
	# The old pole kept the elbow out to the side even after the palm had
	# rolled. Bring it under the new grip to avoid folding the wrist back.
	var forward=rotation*info.rest.inverse()*Vector3.RIGHT
	var bias=actor.weapon.basis.orthonormalized()*Vector3(0.,-.5,-.23)
	return original.lerp(wrist+(bias-forward)*.29,transfer)

func firing_target(actor,info):
	var frame=actor.weapon.basis.orthonormalized()*Basis(RIGHT_ROTATION.normalized())
	return {"rotation":frame*info.rest,"contact":RIGHT_WRIST/actor._rifle_ratio,"offset":Vector3.ZERO}

func firing_grip(actor):
	var rig=actor.skeleton
	if firing_joints.is_empty():_prepare(rig,"r",firing_joints)
	for i in DIGITS.size():
		var flex=RIGHT_FLEX[i]
		for j in 3:
			var q=Quaternion(Vector3.BACK,flex[j])
			if j==0:q=q*Quaternion(Vector3.UP,flex[3])*Quaternion(Vector3.RIGHT,flex[4])
			_set_joint(actor,firing_joints[3*i+j],q)

func _prepare(rig,side,chain):
	for digit in DIGITS:
		for segment in range(1,4):
			var id=rig.find_bone("%s_%02d_%s"%[digit,segment,side])
			var local=rig.get_bone_rest(id)
			var bind=rig.get_bone_global_rest(id).basis.get_rotation_quaternion()
			chain.append({"id":id,"base":local.origin,"parent":local.basis.get_rotation_quaternion()*bind.inverse(),"bind":bind})

func restore(rig):
	# Return ownership to the animation before the next clip is evaluated,
	# including frames where the rifle is stowed to work on the building.
	for id in original_positions:rig.set_bone_pose_position(id,original_positions[id])
	original_positions.clear()

func articulate(actor):
	var rig=actor.skeleton
	if joints.is_empty():_prepare(rig,"l",joints)
	for i in DIGITS.size():
		var guard=GUARD[i]
		var mag=MAG[i]
		var spread=lerpf(guard[3],mag[3],transfer)
		var roll=lerpf(guard[4],mag[4],transfer)
		var open=smoothstep(.005*i,.31+.005*i,travel)*(1.-smoothstep(.649+.012*i,1.,travel))
		for j in 3:
			var joint=joints[3*i+j]
			var flex=lerpf(guard[j],mag[j],transfer)
			if DIGITS[i]!="thumb":
				flex*=1.-open*(.66+.024*i)
			elif j==0:
				flex+=.07*smoothstep(0.,.18,travel)*(1.-smoothstep(.29,.45,travel))
				flex+=.29*smoothstep(.38,.62,travel)*(1.-smoothstep(.69,1.,travel))
			elif j==1:
				flex+=.05*smoothstep(.78,.88,travel)*(1.-smoothstep(.91,1.,travel))
			var q=Quaternion(Vector3.FORWARD,flex)
			if j==0:q=q*Quaternion(Vector3.UP,spread)*Quaternion(Vector3.RIGHT,roll)
			_set_joint(actor,joint,q)

func _set_joint(actor,joint,q):
	var rig=actor.skeleton
	if not actor._bone_base.has(joint.id):actor._bone_base[joint.id]=rig.get_bone_pose_rotation(joint.id)
	# Imported pistol tracks carry different phalanx translations.
	# Use the actual mesh bind lengths for the duration of hand IK.
	if not original_positions.has(joint.id):original_positions[joint.id]=rig.get_bone_pose_position(joint.id)
	rig.set_bone_pose_position(joint.id,joint.base)
	rig.set_bone_pose_rotation(joint.id,(joint.parent*q*joint.bind).normalized())
