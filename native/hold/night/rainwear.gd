extends RefCounted
## Read the same surface rings as scripts/sentinel/{tailor,helmet}.py.
## A ring has identical weights around its circumference. Skin its reduced
## outline with one weighted transform, retaining the original rest points.
const LIMIT=24
const ARM_ROWS=[0,6,13,20,31,48,66,76,85,94,107,119,132,139,146]
const TORSO_ROWS=[82,93,102,111,118,123,127,131]
const SHELL_ROWS=[0,7,15,23,32,41,50,60,69,76]

class Ring:
	var rest=PackedVector3Array()
	var indices=PackedInt32Array()
	var points=PackedVector3Array()
	var ids=[]
	var weights=[]
	var box=AABB()
	var shift=Vector3.ZERO

	func _init(arrays,start,cols,count,helmet):
		var vertices=arrays[Mesh.ARRAY_VERTEX]
		for n in count:
			var index=start+roundi(n*float(cols)/count)
			indices.append(index)
			rest.append(vertices[index])
		if helmet:return
		for j in 4:
			var index=start*4+j
			var w=arrays[Mesh.ARRAY_WEIGHTS][index]
			if w<=.00001:continue
			ids.append(arrays[Mesh.ARRAY_BONES][index])
			weights.append(w)

	func sample(skin,head,continuous):
		var pose=head
		if not ids.is_empty():
			pose=skin[ids[0]]
			if ids.size()>1:
				var x=Vector3.ZERO
				var y=Vector3.ZERO
				var z=Vector3.ZERO
				var p=Vector3.ZERO
				for j in ids.size():
					var m=skin[ids[j]]
					x+=m.basis.x*weights[j]
					y+=m.basis.y*weights[j]
					z+=m.basis.z*weights[j]
					p+=m.origin*weights[j]
				pose=Transform3D(Basis(x,y,z),p)
		points=pose*rest
		var previous=box.get_center()
		box=AABB(points[0],Vector3.ZERO)
		for p in points:box=box.expand(p)
		shift=box.get_center()-previous if continuous else Vector3.ZERO

class Patch:
	var label
	var rings=[]
	var bounds=AABB()
	var strips=[]

	func _init(tag,mesh,offset,cols,rows,count):
		label=tag
		for row in rows:
			rings.append(Ring.new(mesh,offset+cols*row,cols,count,label=="helmet"))

	func sample(skin,head,continuous):
		strips.clear()
		for i in rings.size():
			var ring=rings[i]
			ring.sample(skin,head,continuous)
			if i==0:
				bounds=ring.box
				continue
			var before=rings[i-1]
			var box=before.box.merge(ring.box)
			var change=before.shift.lerp(ring.shift,.5)
			strips.append([box.grow(.0002),change])
			bounds=bounds.merge(box).merge(AABB(box.position-change,box.size))

	func intersect(a:Vector3,b:Vector3,best):
		if bounds.intersects_segment(a,b)==null:return
		for j in strips.size():
			# Approximate the short sweep of this strip by its centre motion.
			# The endpoint is the newly posed surface, not the previous frame.
			var start=a+strips[j][1]
			if strips[j][0].intersects_segment(start,b)==null:continue
			var lower=rings[j]
			var upper=rings[j+1]
			for k in lower.points.size():
				var next=(k+1)%lower.points.size()
				_triangle(start,b,lower,k,lower,next,upper,k,best)
				_triangle(start,b,lower,next,upper,next,upper,k,best)

	func _triangle(a,b,r0,i,r1,j,r2,k,best):
		var u=r0.points[i]
		var v=r1.points[j]
		var w=r2.points[k]
		# Normalize first. A 6 mm segment through a small triangle would
		# otherwise fall below the determinant epsilon of the segment test.
		var p=Geometry3D.ray_intersects_triangle(a,a.direction_to(b),u,v,w)
		if p==null:return
		var t=a.distance_to(p)/maxf(.000001,a.distance_to(b))
		if t>1. or t>=best.fraction:return
		var weights=Geometry3D.get_triangle_barycentric_coords(p,u,v,w)
		best.fraction=t
		best.surface=label
		best.rest=r0.rest[i]*weights.x+r1.rest[j]*weights.y+r2.rest[k]*weights.z

		best.corners=[r0,i,r1,j,r2,k]
		best.blend=weights

# Retain the hit triangle only while its stain (or its close-up) lasts.
# Re-skin just this point for the camera, including outside the rainy room.
class Stitch:
	var bones=[]
	var weights=[]
	var offsets=[]
	var yaw:float

	func _init(hit):
		yaw=(.72 if hit.surface!="shoulders" else .34)*signf(hit.rest.x)
		for j in 3:
			var ring=hit.corners[j*2]
			var at=ring.rest[hit.corners[j*2+1]]
			for k in ring.ids.size():
				var id=ring.ids[k]
				var index=bones.find(id)
				if index<0:
					index=bones.size()
					bones.append(id)
					weights.append(0.)
					offsets.append(Vector3.ZERO)
				var weight=hit.blend[j]*ring.weights[k]
				weights[index]+=weight
				offsets[index]+=weight*at

	func world(rig,skin):
		var p=Vector3.ZERO
		for i in bones.size():
			var pose=rig.get_bone_global_pose(bones[i])*skin.get_bind_pose(bones[i])
			p+=pose.basis*offsets[i]+pose.origin*weights[i]
		return rig.to_global(p)

class Stains:
	var marks=PackedVector4Array()
	var mounts=[]
	var total=0
	var dry_rate:float
	var material
	var dirty=false

	func _init(mat,rate):
		material=mat
		dry_rate=rate

	func deposit(p,mount):
		total+=1
		dirty=true
		var faintest=0
		for j in marks.size():
			var m=marks[j]
			if Vector3(m.x,m.y,m.z).distance_squared_to(p)<.0009:
				m.w=minf(1.,m.w+.33)
				marks[j]=m
				return
			if m.w<marks[faintest].w:faintest=j
		var dot=Vector4(p.x,p.y,p.z,.78)
		if marks.size()==LIMIT:
			marks[faintest]=dot
			mounts[faintest]=mount
		else:
			marks.append(dot)
			mounts.append(mount)

	func focus():
		# Select the wettest cluster on this cut, never the lifetime hit count.
		var strongest=0.
		var anchor=null
		for i in marks.size():
			var at=Vector3(marks[i].x,marks[i].y,marks[i].z)
			var score=0.
			for m in marks:
				var d=at.distance_squared_to(Vector3(m.x,m.y,m.z))
				score+=m.w*maxf(0.,1.-d/.009)
			if score>strongest:
				strongest=score
				anchor=mounts[i]
		return anchor

	func advance(dt):
		if marks.is_empty():return
		for i in range(marks.size()-1,-1,-1):
			var m=marks[i]
			m.w-=dt*dry_rate
			if m.w<=0.:
				marks.remove_at(i)
				mounts.remove_at(i)
			else:marks[i]=m
		dirty=true

	func sync():
		if not dirty:return
		var data=marks.duplicate()
		data.resize(LIMIT)
		material.set_shader_parameter("rain_spots",data)
		material.set_shader_parameter("rain_count",marks.size())
		dirty=false

var actor
var id
var cloth
var shell
var beads
var patches=[]
var active=false
var hits={"helmet":0,"shoulders":0,"left":0,"right":0}
var intercepted={"wall":0,"joinery":0,"ware":0,"back":0,"trim":0,"wood":0,"table":0,"chair":0,"sill":0}
var last_hit={}
var matrices={}
var previous_shots=0

func _init(guard):
	actor=guard
	id=actor.identity
	var uniform=guard.outfit.get_node("Uniform")
	var helmet=guard.outfit.hat.get_node("Shell")
	shell=Stains.new(helmet.material_override,.071)
	cloth=Stains.new(uniform.material_override,.026)
	var a=uniform.mesh.surface_get_arrays(0)
	var h=helmet.mesh.surface_get_arrays(0)
	beads=preload("res://hold/night/helmet_rain.gd").new(guard.outfit.hat,h,LIMIT)
	# Continuous outer panels only. Exclude inside surfaces and leg pieces.
	assert(a[Mesh.ARRAY_VERTEX].size()==95148 and h[Mesh.ARRAY_VERTEX].size()==32200)
	patches.append(Patch.new("helmet",h,0,184,SHELL_ROWS,20))
	patches.append(Patch.new("shoulders",a,0,104,TORSO_ROWS,20))
	const LEFT_START=132*104+2*42*106+45*144+12*76
	const SIDE_SIZE=147*74+2*18*68+157*84+2*42*72
	for j in 2:
		var start=LEFT_START+j*SIDE_SIZE
		assert(a[Mesh.ARRAY_BONES][start*4]==8+j*24)
		patches.append(Patch.new("left" if j==0 else "right",a,start,74,ARM_ROWS,14))

func sample(continuous):
	var rig=actor.skeleton
	for bone in [1,2,4,8,9,10,32,33,34]:
		matrices[bone]=rig.global_transform*rig.get_bone_global_pose(bone)*actor.outfit.take.skin.get_bind_pose(bone)
	var head=actor._head_transform()*actor.outfit.hat.transform
	for patch in patches:patch.sample(matrices,head,continuous)

var preposed=false

func advance(man,dt,open):
	cloth.advance(dt)
	shell.advance(dt)
	var fired=man.shots>previous_shots
	previous_shots=man.shots
	var was_active=active
	active=open and man.hp>0. and man.point.y>3. and man.point.x>2.25 and man.point.z>1.7
	if not active:return
	if not preposed and man.job!="aid" and not man.get("receiving",false):actor.pose_in_rain(man,dt,fired)
	sample(was_active)

func intersect(a,b,best):
	if not active:return
	var distance=best.fraction
	for patch in patches:
		if patch.label=="helmet" and not actor.outfit.hat.visible:continue
		patch.intersect(a,b,best)
	if best.fraction<distance:best.receiver=self

func deposit(hit,drop):
	if hit.surface=="helmet":
		var mount=beads.anchor(hit)
		shell.deposit(mount.origin,mount)
	else:
		cloth.deposit(hit.rest,Stitch.new(hit))
	hits[hit.surface]+=1
	intercepted[drop.surface]+=1
	last_hit={"surface":hit.surface,"rest":hit.rest,"position":hit.position,"behind":drop.surface}

func sync():
	if shell.dirty:beads.sync(shell)
	shell.sync()
	cloth.sync()
