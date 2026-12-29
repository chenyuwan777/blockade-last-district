extends Node3D
## Receives one fixed step after both actors have posed. Does not issue a
## command, consume stock or advance the treatment.
const Kit=preload("res://sentinel/kit.gd")
const Ground=preload("res://hold/night/ground.gd")
const Rifle=preload("res://scripts/rifle_pose.gd")
const Gauze=preload("res://hold/night/gauze.gd")
var serial=-1
var band
var working=false
var packets=[]
var site=Vector3.ZERO
var roll_point=Vector3.ZERO
var focus=Vector3.ZERO
var contact={}
var row_id=-1
var sample_ids={}
var before={}
var roll_frame
var last_tick=-1.
var approach=Vector3.ZERO
var patient=-1
var settled=false

func wrapper(data,time,lower):
	for j in data.size():
		var record=data[j]
		if j>=packets.size():
			var paper=Kit.new()
			add_child(paper)
			for n in 7:
				var t=n-3
				paper.add_piece("box",Vector3(.012*t,.002+.0014*abs(t),.001*cos(t)),Vector3(.0127,.0014,.068+.003*sin(4.*t)),"d6d3b9",6,Basis(Vector3.BACK,.109*sign(t)))
			paper.trim(0.,.005,.019,.073,.001,.008,"465e63",6)
			paper.finish()
			packets.append(paper)
		var p=record.p
		var h=Ground.surface(p)[1]
		var t=clampf((time-record.time)/.75,0.,1.)
		packets[j].visible=not lower or h<2.
		packets[j].global_position=Vector3(p.x+.062*sin(2.*PI*t),h+.002+1.14*(1.-t*t),p.z-.15*t)
		packets[j].rotation=Vector3(.97*sin(TAU*t),j*.91+t*2.4,.53*sin(PI*t))

func start(actors,aid):
	working=true
	serial=aid.serial
	patient=aid.patient
	var person=actors[patient]
	band=Gauze.new()
	band.build(person,aid.side)
	row_id=aid.used
	approach=aid.direction
	contact.clear()
	sample_ids.clear()
	settled=false
	var medic=actors[3]
	Rifle.prepare(medic)
	for side in ["L","R"]:
		var m=medic.outfit.get_node("LeftHand" if side=="L" else "RightHand")
		var a=m.mesh.surface_get_arrays(0)
		var rest=a[Mesh.ARRAY_VERTEX]
		var ids=[]
		# Fingertip samples on the actual distal pads in the bound glove.
		for k in range(0,rest.size(),3):
			if absf(rest[k].x)>.836:ids.append(k)
		sample_ids[side]={"points":rest,"bones":a[Mesh.ARRAY_BONES],"weights":a[Mesh.ARRAY_WEIGHTS],"ids":ids,"skin":m.skin}

func closest(actor,side,point):
	var data=sample_ids[side]
	var rig=actor.skeleton
	var matrices={}
	var d=INF
	var best=Vector3.ZERO
	for i in data.ids:
		var pos=Vector3.ZERO
		for j in range(i*4,i*4+4):
			var w=data.weights[j]
			if w<=0.:continue
			var b=data.bones[j]
			if not matrices.has(b):
				matrices[b]=rig.global_transform*rig.get_bone_global_pose(data.skin.get_bind_bone(b))*data.skin.get_bind_pose(b)
			pos+=(matrices[b]*data.points[i])*w
		var gap=point.distance_squared_to(pos)
		if gap<d:
			d=gap
			best=pos
	return best

func hand(doc,side,point,outward,grasp,blend,flip=0.):
	var s=1. if side=="L" else -1.
	var frame=Rifle.hand_frames[side]
	var rig=doc.skeleton
	var pole=doc.to_global(Vector3(s*.42,1.04,.052))
	var up=outward.normalized()
	var tangent=Vector3.UP.rotated(up,flip).slide(up).normalized()
	if tangent.length_squared()<.01:tangent=doc.global_basis.z
	var toward=(tangent*.74-up*.67).normalized()
	var x=toward*s
	var y=up.slide(x).normalized()
	var basis=Basis(x,y,x.cross(y))
	var desired=rig.global_basis.inverse()*basis*frame.rest
	var neutral=rig.global_transform*rig.get_bone_global_pose(frame.bone)
	var wrist=point-toward*(.191-.039*grasp)+up*.032
	wrist=neutral.origin.lerp(wrist,blend)
	var q=rig.get_bone_global_pose(frame.bone).basis.get_rotation_quaternion().slerp(desired.get_rotation_quaternion(),blend)
	doc.construction.fingers(doc,side,s,grasp)
	for iteration in 2:
		doc._aim_arm(side,wrist,pole)
		doc._set_global_bone_rotation(frame.bone,q)
		if blend<.99:break
		var actual=closest(doc,side,point)
		if iteration==1:
			contact[side]=actual.distance_to(point)
		else:wrist+=(point-actual).limit_length(.046)

func step(sim,actors,lower):
	var aid=sim.aid
	var doc=actors[3]
	var bag=doc.outfit.aid_bag
	if aid.elapsed<=0. and not working and aid.packets.is_empty():return
	if sim.time==last_tick:return
	last_tick=sim.time
	wrapper(aid.packets,sim.time,lower)
	if aid.elapsed<=0.:
		if working:
			working=false
			settled=aid.completed>before.count
			if settled:band.wind(1.)
			else:
				band.queue_free()
				band=null
			bag.present(0.)
			bag.inventory(aid)
		return
	if serial!=aid.serial:
		before={"count":aid.completed}
		start(actors,aid)
	var person=actors[patient]
	var t=aid.elapsed
	var pressure=smoothstep(.04,.53,t)*(1.-smoothstep(aid.SEAL,aid.FINISH,t))
	var rig=person.skeleton
	var right=aid.direction
	var forward=Vector3.BACK.rotated(Vector3.UP,aid.facing)
	var elbow=person.global_position+right*.32+Vector3.UP*1.08+forward*.27
	var wrist=rig.get_bone_global_pose(rig.find_bone("Index1."+aid.side))
	person._aim_arm(aid.side,(rig.global_transform*wrist.origin).lerp(elbow,pressure),person.global_position+right*.54+Vector3.UP*1.17)
	bag.present(t)
	bag.inventory(aid)
	var turns=smoothstep(aid.WRAP,aid.SEAL,t)
	band.wind(turns)
	var support=band.location(person,31,right+doc.global_basis.x*.56)
	var sweep=sin(TAU*turns)*.69
	var work=band.location(person,36+roundi(turns*6.),right-doc.global_basis.x*(.74+sweep))
	site=support.p
	var frame=doc.equipment_pose()
	var k=bag.COUNT_ORDER[row_id]
	var roll=bag.rolls[k]
	var pickup=frame*bag.seats[k]
	var transfer=smoothstep(.99,1.55,t)
	var extract=smoothstep(aid.PICK,.99,t)
	var radius=lerpf(.032,.009,turns)
	var above=pickup.origin+Vector3.UP*.155*extract
	roll_point=above.lerp(work.p+work.out*radius,transfer)+doc.global_basis.z*.105*sin(PI*transfer)
	var axis=-work.axis
	var z=work.out
	var aligned=Basis(axis.cross(z),axis,z)
	var spin=Basis(Vector3.UP,-turns*TAU*2.)
	var orient=pickup.basis.orthonormalized().slerp(aligned,transfer)*spin
	roll_frame=Transform3D(orient*Basis.from_scale(Vector3(radius/.032,1.-.46*transfer,radius/.032)),roll_point)
	if aid.held:
		roll.visible=t<aid.SEAL
		roll.transform=frame.affine_inverse()*roll_frame
	var palm=(-doc.global_basis.x).lerp(work.out,transfer).normalized()
	# Pinch near the rim with the wrist above the pouch, then supinate
	# as the roll reaches chest height.
	var carry=roll_point+palm*radius+orient.y*.052*(1.-transfer)
	var left=smoothstep(.12,1.02,t)
	var release=1.-smoothstep(aid.SEAL,aid.FINISH,t)
	var seal=smoothstep(aid.SEAL-.12,aid.SEAL+.075,t)
	hand(doc,"L",support.p+support.out*.0015,support.out,0.,left*release)
	hand(doc,"R",carry.lerp(work.p+work.out*.0015,seal),palm,.58*(1.-seal),smoothstep(.02,.64,t)*release,PI*(1.-smoothstep(.94,1.42,t)))
	focus=site.lerp(carry,.45)
	var head=doc.skeleton.find_bone("Head_2")
	var gaze=doc.skeleton.to_local(focus)-doc.skeleton.get_bone_global_pose(head).origin
	doc._offset_bone("Head_2",Quaternion(Vector3.RIGHT,clampf(-gaze.y,.08,.4)*pressure))
	doc.outfit.take.sync()
