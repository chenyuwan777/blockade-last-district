extends RefCounted
## Blend the last live pose onto supports in the apartment, without moving
## the simulation root or starting the legacy empty Death clip.
const Ground=preload("res://hold/night/ground.gd")
const S=preload("res://hold/defense.gd")
const CONTACTS={"Hips":.132,"Torso":.153,"Head_2":.101,
	"UpperArm.L":.076,"UpperArm.R":.076,"LowerArm.L":.058,"LowerArm.R":.058,
	"Index1.L":.04,"Index1.R":.04,"mixamorig_LeftLeg":.081,"mixamorig_RightLeg":.081,
	"mixamorig_LeftFoot":.075,"mixamorig_RightFoot":.075,
	"mixamorig_LeftToeBase":.027,"mixamorig_RightToeBase":.027}
var start:Transform3D
var direction:Vector3
var on_stairs=false
var stage
var phase=0.
var contact=""
var drop=0.
var spine_flex=0.
var hip_fold=0.
var pitch_fit=0.
var skull_local=Vector3.ZERO

func _init(actor,shot):
	start=actor.model.transform
	if actor.enemy_face!=null:
		# The head joint is at the neck. The fitted skull is farther along
		# the head axis, and belongs to a separate high-detail mesh.
		var mount=actor.enemy_face.faces[0].get_parent()
		skull_local=mount.get_parent().transform*mount.transform*Vector3(0.,1.686,-.012)
	stage=shot.stage
	on_stairs=stage in ["stairs","landing"]
	var p=actor.global_position
	var d=shot.direction
	d.y=0.
	if actor.moving:d+=actor.global_basis.z*(.34 if actor.role=="runner" else .12)
	d=d.normalized() if d.length_squared()>.0001 else -actor.global_basis.z
	if on_stairs:
		# The handrails confine the long axis of a falling body.
		d.x=clampf(d.x,(.26-p.x)/1.76,(1.24-p.x)/1.76)
		d.z=sqrt(maxf(0.,1.-d.x*d.x))*(-1. if d.z<0. else 1.)
	elif stage in ["street","gate"]:
		if p.x<S.WEST and p.x+d.x*1.8>S.WEST-.25:d.x=-absf(d.x)
		if p.z>S.GATE and absf(p.x)<1.8 and p.z+d.z*1.8<S.GATE+.17:d.z=absf(d.z)
	elif stage=="shop" and p.z+d.z*1.8>S.GATE-.2:d.z=-absf(d.z)
	direction=d.normalized()

func center(actor,label):
	if label=="Head_2" and actor.enemy_face!=null:
		return actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(actor.enemy_face.head_index)*skull_local
	return actor.contact_surface.joint(label)

func height(p:Vector3):
	if on_stairs:
		if p.z<=S.UPPER:return S.H+.00885
		if p.z>=S.LOWER:return 0.
		return Ground.stair(p)*Ground.RISE
	if stage=="shop":return Ground.surface(Vector3(p.x,0.,p.z))[1]
	return 0.

# Test the rounded support against the next higher nosing as well as
# the tread under its centre. A head can straddle the edge of two stairs.
func support(p:Vector3,r:float):
	var base=height(p)
	if not on_stairs or p.z<=S.UPPER or p.z>S.LOWER+r:return base+r
	var edge=S.LOWER-Ground.RUN*Ground.stair(p) if p.z<S.LOWER else S.LOWER
	var dz=maxf(0.,p.z-edge)
	if dz>=r or edge<S.UPPER+.001:return base+r
	return maxf(base+r,base+Ground.RISE+sqrt(maxf(0.,r*r-dz*dz)))

func incline(z):
	return clampf((S.LOWER-z)/S.RUN,0.,1.)*S.H if on_stairs else 0.

func settle(actor,time):
	var frame=actor.global_basis
	var local=frame.inverse()*direction
	var angle_axis=Vector3.UP.cross(local).normalized()
	var flex=smoothstep(.035,.28,time)*(1.-.73*smoothstep(.33,.83,time))
	var relax=smoothstep(.12,.72,time)
	# Hips give first, the knees fold, and reaching arms drop out of the
	# attack before the shoulder touches. Keep the two sides asymmetric.
	actor.turn("mixamorig_Spine",Vector3.RIGHT,.186*flex)
	actor.turn("Head_2",Vector3.RIGHT,.16*flex)
	var surface=actor.contact_surface
	actor.turn("mixamorig_Spine",angle_axis,-hip_fold)
	for side in ["L","R"]:
		var limb="mixamorig_"+("Left" if side=="L" else "Right")
		actor.turn(limb+"UpLeg",angle_axis,hip_fold*.69)
		var w=flex*(1. if side==actor.last_contact.side else .68)
		actor.turn(limb+"UpLeg",Vector3.RIGHT,-.48*w)
		actor.turn(limb+"Leg",Vector3.RIGHT,.82*w)
		actor.turn(limb+"Foot",Vector3.RIGHT,-.33*w)
		var shoulder=surface.joint("UpperArm."+side)
		var wrist=surface.joint("Index1."+side)
		var axis=(frame.inverse()*(wrist-shoulder)).normalized()
		var down=Vector3(.16 if side=="L" else -.16,-1.,.15).normalized()
		actor.turn("UpperArm."+side,axis.cross(down),axis.angle_to(down)*relax*.9)
		actor.turn("LowerArm."+side,Vector3.RIGHT,-.18*w)
	var feet=(surface.joint("mixamorig_LeftFoot")+surface.joint("mixamorig_RightFoot"))*.5
	var spine=surface.joint("Head_2")-feet
	var end=feet+direction*1.23
	var slope=atan2(incline(feet.z)-incline(end.z),1.23)
	var lean=atan2(spine.dot(direction),maxf(.3,spine.y))
	var tilt=clampf(PI*.5+slope-lean,.68,2.44)
	phase=smoothstep(.06,.84,time)
	var rebound=.037*sin((time-.84)*27.)*exp(-12.*(time-.84)) if time>.84 else 0.
	var rotation=Basis(angle_axis,(tilt+pitch_fit)*phase-rebound)
	actor.model.basis=rotation*start.basis
	actor.model.position+=local*(.092*phase)
	# Relax the trunk and neck into support instead of balancing a stiff
	# straight body on a single hip. Re-evaluate on each fixed step.
	actor.turn("mixamorig_Spine",angle_axis,spine_flex*.36)
	actor.turn("Torso",angle_axis,spine_flex*.46)
	actor.turn("mixamorig_Neck",angle_axis,spine_flex*.18)
	# Find the lowest clearance on the actual treads, including the head
	# and far elbow. Do not let a low hand pull the rest through a step.
	var lift=-INF
	var lower=-INF
	var upper=-INF
	contact=""
	for key in CONTACTS:
		var point=center(actor,key)
		var delta=support(point,CONTACTS[key])-point.y
		if "Foot" in key or "ToeBase" in key or "Leg" in key:lower=maxf(lower,delta)
		else:upper=maxf(upper,delta)
		if delta>lift:
			lift=delta
			contact=key
	var desired=lift*smoothstep(0.,.31,time)
	drop=maxf(desired,drop-.023)
	actor.model.position.y+=drop
	if time>.65 and time<1.02:
		# Let the legs settle as well as the chest. A slope alone misses
		# almost an entire riser when an ankle is opposite a tread edge.
		pitch_fit=clampf(pitch_fit+clampf((lower-upper)*.30,-.028,.0 if phase<.98 else .02),-.47,.43)
	if time>(.67 if on_stairs else .614) and time<1.04:
		var pelvis=center(actor,"Hips")
		var raised=pelvis.y-support(pelvis,CONTACTS.Hips)
		hip_fold=clampf(hip_fold+clampf((raised-.023)*.8,-.02,.049),0.,.59)
		var head=center(actor,"Head_2")
		var gap=head.y-support(head,CONTACTS.Head_2)
		spine_flex=clampf(spine_flex+clampf((gap-.018)*.82,-.039,.062),-.53,1.51)
