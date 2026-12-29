extends RefCounted
## The upper stock is a 150 x 25 x 40 mm box in field_rifle.gd.
## Work in receiver space before solving either wrist.
const LOW=Vector3(-.385,.0275,-.020)
const HIGH=Vector3(-.235,.0525,.020)
var cushion=preload("res://hold/night/shoulder_pad.gd").new()
var skin=PackedVector3Array()
var weight=0.
var ready=0.
var protect=0.
var sightline=0.
var mount=0.
var open=0.
var movement=Vector3.ZERO
var anchor=Vector3.ZERO

func fit(actor):
	cushion.fit(actor)
	# The deployed support gun is already borne at the shoulder.
	# Waiting for a legal shot here would drive the stock through
	# the pad as the first round leaves the newly opened window.
	if actor.role=="gunner":
		mount=1.
		ready=.64
	var raw=actor.outfit.face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in raw:
		if p.x<-.022 and p.y>1.585 and p.y<1.692 and p.z>.012:skin.append(p)

func advance(data,dt,tracking_window=false):
	var engage=(tracking_window or data.get("target",-1)>=0) and not data.get("moving",false) and not data.get("interacting",false)
	# Losing a target while posted is not a return to the locomotion clip.
	# Keep the butt outside the shoulder, release cheek pressure and scan.
	var hold=mount>=.999 and data.get("station",-1) in [0,1,2] and data.hp>0. and not data.moving and not data.interacting and data.get("job","")=="" and data.get("carry",0.)<.01
	ready=move_toward(ready,1. if engage else .64 if hold else data.get("sight",0.)*.86,dt*4.6)
	var phase=1.-data.reload/1.65 if data.get("reload",0.)>0. else -1.
	var release=smoothstep(.0,.166,phase)*(1.-smoothstep(.808,1.,phase))
	weight=smoothstep(0.,1.,ready)*(1.-release)
	open=release
	var threat=data.get("close_watch",0.)
	var yaw=data.get("heading",0.)
	var gap=angle_difference(yaw,data.get("threat_heading",yaw))
	sightline=move_toward(sightline,clampf(gap,-.83,.83)*threat,dt*3.7)
	protect=move_toward(protect,threat if phase<0. else 0.,dt*6.)
	var bound=engage or hold or data.get("shoulder_ready",false) or phase>=0.
	# A retreat changes the footwork before the shoulder lets go of the stock.
	mount=move_toward(mount,1. if bound else protect,dt*(3.95 if data.get("moving",false) else 5.5))

func seat(actor):
	if mount<.001:return
	var rig=actor.skeleton
	var local=rig.global_basis.orthonormalized().inverse()*actor.global_basis
	var amount=smoothstep(0.,1.,mount)
	var yaw=-.54+.05*open
	var bend=Basis(Vector3.RIGHT,-actor.aim_pitch*.73+.065)
	var aim=bend*Basis(Vector3.UP,yaw)
	var neck=bend*Basis(Vector3.BACK,.78*weight)*Basis(Vector3.RIGHT,.64*weight)
	# Follow the downward sightline from the neck, leaving the eyes
	# enough independent travel for scanning and checking a magazine.
	var nod=clampf(.038-actor.aim_pitch*.155,0.,.137)*weight
	var face=Basis(Vector3.UP,.46*sightline)*Basis(Vector3.RIGHT,-actor.aim_pitch*.64+.25*open+nod)*Basis(Vector3.BACK,.45*weight)
	var left=aim*Basis(Vector3.UP,-.64+.4*open)*Basis(Vector3.BACK,-.08)
	for pair in [[4,aim],[5,neck],[6,face],[7,left]]:
		var id=pair[0]
		var prior=rig.get_bone_global_pose(id).basis.get_rotation_quaternion()
		var goal=local*pair[1]*rig.get_bone_global_rest(id).basis
		actor._set_global_bone_rotation(id,prior.slerp(goal.orthonormalized().get_rotation_quaternion(),amount))

func pocket(actor,stock,forward):
	var rig=actor.skeleton
	var chest=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(4)*rig.get_bone_global_rest(4).affine_inverse()
	var clear=1.-smoothstep(.47,.92,weight)
	var point=chest*Vector3(-.083,1.516-.046*open,.148+.036*open+.022*clear*(1.-open))
	var leave=(.032+.006*sin(PI*open))*smoothstep(.16,.445,open)
	point+=forward*leave
	var seat=stock.lerp(point,smoothstep(0.,1.,mount))
	# Lowering the fore-end brings the rear swivel level with the
	# plate. Roll the butt out with the elbow before solving either hand.
	var tucked=smoothstep(.0,.27,actor.tuck)
	seat-=chest.basis.x*.055*tucked
	return seat

func adjust(actor):
	movement=Vector3.ZERO
	if weight<.0001:return
	var gun=actor.weapon
	var local=gun.global_transform.affine_inverse()*actor._head_transform()
	var nearest=INF
	var delta=Vector3.ZERO
	for p in skin:
		var q=local*p
		var error=q-q.clamp(LOW,HIGH)
		var d=error.length_squared()
		if d<nearest:
			nearest=d
			delta=error
			anchor=p
	# A narrow safety gap leaves room for the expression blend shapes.
	var room=maxf(0.,sqrt(nearest)-.0022)
	var aim=delta.normalized()*room
	movement=gun.basis*aim.clamp(Vector3(-.048,0.,-.125),Vector3(.048,.129,.025))*weight
	# Leave room for the lower edge when the stock swings up. The
	# load peaks after the discharge, while the cheek stays on the comb.
	var relief=.012*smoothstep(.08,.51,weight)*(1.-smoothstep(.76,.925,weight))
	relief+=.0072*smoothstep(.0,.125,actor.rifle_pose.low_ready)*smoothstep(.29,.61,weight)
	movement+=gun.basis.x*(relief-actor.rifle_pose.compression*weight)
	gun.position+=movement

# Arm reach can push the stock back into a turning cheek. Test the
# receiver's two exposed planes again in its solved coordinate system.
func clearance(actor):
	if weight<.5:return
	var gun=actor.weapon
	var local=gun.global_transform.affine_inverse()*actor._head_transform()
	var depth=0.
	for p in skin:
		var q=local*p
		if q.x<LOW.x-.002 or q.x>HIGH.x+.002 or q.z>HIGH.z+.002 or q.y<LOW.y-.002:continue
		depth=maxf(depth,minf(HIGH.y+.0016-q.y,q.z-LOW.z+.0016))
	if depth>0.:
		var slide=gun.basis*Vector3(0.,-depth,depth).limit_length(.013)
		gun.position+=slide
		movement+=slide
