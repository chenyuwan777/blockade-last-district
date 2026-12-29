extends RefCounted
## Fit a rigid outsole to each imported last. Bone weights remain blended at
## the cuff. Below the welt the original calf influences would drag the heel.
var legs=[]
var pads=[]
var bones=[]
var length=[]
var drop=0.
var slip=0.
var arm_wave=1.
var braking=false

static func pad(rig,i):
	var foot=rig.find_bone("mixamorig_"+("Left" if i==0 else "Right")+"Foot")
	var ankle=rig.get_bone_global_rest(foot).origin
	return Vector3(ankle.x,0.,ankle.z+.071)

static func fit(a,skin,rig):
	var xyz=a[Mesh.ARRAY_VERTEX]
	var joints=a[Mesh.ARRAY_BONES]
	var mix=a[Mesh.ARRAY_WEIGHTS]
	for side in 2:
		var label="mixamorig_"+("Left" if side==0 else "Right")
		var foot=-1
		var toe=-1
		for id in skin.get_bind_count():
			var name=str(skin.get_bind_name(id))
			if name==label+"Foot":foot=id
			if name==label+"ToeBase":toe=id
		if foot<0:continue
		var center=pad(rig,side)
		var angle=.173 if side==0 else -.132
		var align=Basis(Vector3.UP,-angle)
		var ankle=Vector3(center.x,0.,center.z-.071)
		var points=[]
		var bounds=AABB(Vector3.ZERO,Vector3.ZERO)
		for j in xyz.size():
			var p=xyz[j]
			if p.y>.235 or p.x*center.x<=0.:continue
			var belongs=false
			for k in range(4*j,4*j+4):
				if joints[k] in [foot,toe] and mix[k]>.0001:belongs=true
			if not belongs and p.y>.125:continue
			points.append(j)
			bounds=bounds.expand(align*(p-ankle))
		for j in points:
			var p=xyz[j]
			var q=(align*(p-ankle)-bounds.position)/bounds.size
			q=Vector3((q.x-.5)*.13,p.y,(q.z-.5)*.302)
			q.y=maxf(0.,p.y-.0045*(1.-smoothstep(.01,.074,p.y)))
			var w=1.-smoothstep(.105,.226,p.y)
			xyz[j]=p.lerp(center+q,w)
			if p.y<.112:
				for k in 4:
					joints[4*j+k]=foot
					mix[4*j+k]=1. if k==0 else 0.
	a[Mesh.ARRAY_VERTEX]=xyz
	a[Mesh.ARRAY_BONES]=joints
	a[Mesh.ARRAY_WEIGHTS]=mix

func bind(rig):
	for side in 2:
		var hip=rig.find_bone("mixamorig_"+("Left" if side==0 else "Right")+"UpLeg")
		bones.append(hip)
		var chain=[]
		for j in 4:chain.append(rig.get_bone_global_rest(hip+j))
		legs.append(chain)
		var center=pad(rig,side)
		pads.append(chain[2].origin-center)
		length.append(Vector2(chain[0].origin.distance_to(chain[1].origin),chain[1].origin.distance_to(chain[2].origin)))

func upper(actor,walk):
	var running=walk.runner
	var strain=walk.moving
	# When a forward step is interrupted, the foot solver may replan
	# on the opposite half-cycle. The loaded shoulder keeps its momentum.
	var wave=arm_wave
	var profile=float(actor.identity%5)*.2
	var offset=(.052+.041*profile)*(-1. if walk.weak==1 else 1.)
	var reach=actor.swing
	var free=1. if reach==null else 1.-reach.weight
	if actor.ram!=null:free*=1.-actor.ram.weight
	if actor._melee_time>0.:free*=1.-smoothstep(.02,.22,actor._melee_time)
	actor.turn("mixamorig_Spine",Vector3.RIGHT,((.225 if running else .114)+.034*sin(walk.clock*2.)-.057*walk.lean-.056*absf(walk.bend))*strain*free)
	actor.turn("Torso",Vector3.UP,(-.123*wave+.27*walk.turn)*strain*free)
	actor.turn("mixamorig_Neck",Vector3.UP,(walk.turn*.22+walk.scan*.25)*free)
	actor.turn("mixamorig_Spine1",Vector3.BACK,(offset+.05*wave-walk.turn*.16+walk.bend*(-.169 if running else -.084))*strain*free)
	actor.turn("Head_2",Vector3.RIGHT,-.108*strain*free)
	var rig=actor.skeleton
	for i in 2:
		var s=1. if i==0 else -1.
		var side="L" if i==0 else "R"
		var cycle=wave*s
		var hang=i==walk.weak
		var swing_angle=.40*cycle if running else .24*cycle
		var fore=.02 if running else (.085 if hang else .43)
		for j in 2:
			var label=("UpperArm." if j==0 else "LowerArm.")+side
			var bone=rig.find_bone(label)
			var bind=rig.get_bone_global_rest(bone)
			var right=rig.get_bone_global_rest(bone+1).origin-bind.origin
			var pitch=fore+swing_angle+((1.31 if running else (.21 if hang else .55)) if j==1 else 0.)
			var down=Vector3(.18*s,-cos(pitch),sin(pitch)).normalized()
			var q=Quaternion(right.normalized(),down)*bind.basis.get_rotation_quaternion()
			var from=rig.get_bone_global_pose(bone).basis.get_rotation_quaternion()
			actor._set_global_bone_rotation(bone,from.slerp(q,free*(.46+.54*strain)))
		for digit in ["Index","Middle","Ring","Pinky"]:
			var curl=(.115+.065*["Index","Middle","Ring","Pinky"].find(digit)+.046*cycle)*free
			for k in [1,2,3]:
				actor._offset_bone("mixamorig_"+("Left" if i==0 else "Right")+"Hand"+digit+str(k),Quaternion(Vector3.FORWARD,-s*curl))

func solve(actor,walk,dt):
	var rig=actor.skeleton
	if legs.is_empty():bind(rig)
	var scale=rig.global_basis.x.length()
	var inv=rig.global_transform.affine_inverse()
	var targets=[]
	var bank=walk.bend*walk.moving
	var wanted=Vector3(.025*arm_wave*walk.moving+.045*bank,.932+walk.drive-.039*absf(bank),0.)
	if absf(bank)>.00001:actor.turn("Hips",Vector3.UP,.082*bank)
	if actor.ram!=null:
		var r=actor.ram
		# At the shutter the braced pelvis follows the planted sole phase.
		# Residual arm swing cannot move the loaded hip off the foot.
		wanted.x=lerpf(wanted.x,.025*cos(walk.clock)*walk.moving,r.weight)
		wanted+=inv.basis*(Vector3.FORWARD*r.offset+Vector3.DOWN*((.073 if r.runner else .042)*r.brace+.042*r.drive))
		wanted.x+=(.03 if r.side=="L" else -.03)*r.drive
	if actor.recovery!=null:wanted=actor.recovery.pelvis(actor,wanted,inv)
	if actor.swing!=null:wanted.z=-.018*actor.swing.crouch
	rig.set_bone_pose_position(0,wanted)
	var lower=0.
	var bias=Vector3.ZERO
	for side in 2:
		var sole=walk.soles[side]
		var target=inv*(sole.origin+sole.basis*pads[side]*scale)
		targets.append(target)
		var delta=target-rig.get_bone_global_pose(bones[side]).origin
		var flat=Vector3(delta.x,0.,delta.z)
		bias+=flat-flat.limit_length(.562)
	if bias.length_squared()>.000001:
		wanted+=bias.limit_length(.23)
		rig.set_bone_pose_position(0,wanted)
	for i in 2:
		var delta=targets[i]-rig.get_bone_global_pose(bones[i]).origin
		var radius=length[i].x+length[i].y-.001
		var available=sqrt(maxf(.001,radius*radius-delta.x*delta.x-delta.z*delta.z))
		lower=maxf(lower,-delta.y-available)
	drop=maxf(lower,drop-dt*.98)
	rig.set_bone_pose_position(0,wanted-Vector3.UP*drop)
	slip=0.
	for i in 2:
		var hip=bones[i]
		var p=rig.get_bone_global_pose(hip).origin
		var end=targets[i]
		var d=maxf(.001,p.distance_to(end))
		var axis=p.direction_to(end)
		var along=(length[i].x**2-length[i].y**2+d*d)/(2.*d)
		var bend=sqrt(maxf(0.,length[i].x**2-along*along))
		var pole=(Vector3.BACK*.74+inv.basis*walk.soles[i].basis.z*.26+Vector3.RIGHT*(.116 if i==0 else -.116)).slide(axis).normalized()
		var knee=p+axis*along+pole*bend
		for j in 2:
			var base=legs[i][j]
			var v=base.origin.direction_to(legs[i][j+1].origin)
			var aim=p.direction_to(knee) if j==0 else knee.direction_to(end)
			actor._set_global_bone_rotation(hip+j,Quaternion(v,aim)*base.basis.get_rotation_quaternion())
		var rotation=inv.basis.orthonormalized()*walk.soles[i].basis
		actor._set_global_bone_rotation(hip+2,(rotation*legs[i][2].basis).orthonormalized().get_rotation_quaternion())
		actor._set_global_bone_rotation(hip+3,(rotation*legs[i][3].basis).orthonormalized().get_rotation_quaternion())
		if walk.loaded[i]:slip=maxf(slip,rig.get_bone_global_pose(hip+2).origin.distance_to(end)*scale)
