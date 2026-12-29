extends RefCounted
## Build once from the same unbatched meshes as the live room, including chair yaw.
const Solids=preload("res://hold/solids.gd")
const Rooms=preload("res://hold/rooms.gd")
const H=3.24
static var tree:TriangleMesh
static var planks:TriangleMesh
static var labels=PackedStringArray()
static var ends=PackedInt32Array()
static var legs:Array[Vector2]=[]
static var feet=[]
static var chair_feet=[]
static var extent=Rect2()

static func collect(node,frame,soup,zone):
	var transform=frame*node.transform
	for group in node.parts.values():
		var faces=Solids.shape(group.shape).get_faces()
		for row in group.instances:
			var tf:Transform3D=transform*row[0]
			var p=tf.origin
			var part=zone
			if zone=="table" and p.z<1.25:part="cabinet"
			elif zone=="table":
				match group.shape:
					"linen":part="linen"
					"bevel":part="edge"
					"bowl":part="saucer" if tf.basis.y.length()<.05 else "bowl"
					"box":part="leg" if p.y<H+.5 else "chopstick"
					"orb":part="food"
					_:part=group.shape
			elif zone=="chair":
				if group.shape=="round":part="seat"
				elif p.y<H+.4:part="chair_leg"
				else:part="back"
			if part in ["leg","chair_leg"]:
				var mid=Vector2(p.x,p.z)
				var x=Vector2(tf.basis.x.x,tf.basis.x.z)
				var z=Vector2(tf.basis.z.x,tf.basis.z.z)
				var foot={"center":mid,"u":x.normalized(),"v":z.normalized(),
					"half":Vector2(x.length(),z.length())*.5,"top":p.y+tf.basis.y.length()*.5}
				legs.append(mid)
				feet.append(foot)
				if part=="chair_leg":
					var size=Vector2.ONE*foot.half.length()
					var bound=Rect2(mid-size,2.*size)
					extent=bound if chair_feet.is_empty() else extent.merge(bound)
					chair_feet.append(foot)
			soup.append_array(tf*faces)
			labels.append(part)
			ends.append(soup.size()/3)
	for child in node.get_children():collect(child,transform,soup,"chair")

static func prepare():
	if tree!=null:return
	var soup=PackedVector3Array()
	var frame=Transform3D(Basis.IDENTITY,Vector3.UP*H)
	var model=Solids.new()
	Rooms.dining(model)
	collect(model,frame,soup,"table")
	model.free()
	model=Solids.new()
	Rooms.rails(model)
	collect(model,frame,soup,"rail")
	model.free()
	model=Solids.new()
	model.box(3.7,.804,6.,3.34,.066,.16,"586964",3)
	model.trim(4.5,.814,5.97,1.684,.052,.081,"586964",3)
	collect(model,frame,soup,"frame")
	model.free()
	model=Solids.new()
	model.box(3.946,.65,.32,4.,1.3,.146,"c2b9a2",7)
	model.box(5.99,1.52,3.24,.24,3.04,5.58,"c2b9a2",7)
	model.box(1.91,.615,1.485,.14,1.23,4.05,"c2b9a2",7)
	model.box(1.91,.615,5.5375,.14,1.23,.845,"c2b9a2",7)
	collect(model,frame,soup,"wall")
	model.free()
	tree=TriangleMesh.new()
	tree.create_from_faces(soup)
	# Rain can pass between boards. Keep this tree separate from broad
	# contacts such as a seated shard spanning a 4 mm seam.
	model=Solids.new()
	Rooms.planks(model)
	var deck=PackedVector3Array()
	for group in model.parts.values():
		var faces=Solids.shape(group.shape).get_faces()
		for row in group.instances:
			var at:Transform3D=frame*row[0]
			if at.origin.x>1.8 and at.origin.z>.38:deck.append_array(at*faces)
	model.free()
	planks=TriangleMesh.new()
	planks.create_from_faces(deck)

static func trace(a:Vector3,b:Vector3):
	if minf(a.y,b.y)>H+3.04 or maxf(a.y,b.y)<H or maxf(a.z,b.z)<.24 or minf(a.z,b.z)>6.18 or minf(a.x,b.x)>6.12 or maxf(a.x,b.x)<1.84:return {}
	prepare()
	var hit=tree.intersect_segment(a,b)
	if hit==null or hit.is_empty():return {}
	var name=labels[ends.bsearch(hit.face_index+1)]
	var n:Vector3=hit.normal
	if (b-a).dot(n)>0.:n=-n
	return {"p":hit.position,"normal":n,"part":name}

static func in_foot(at:Vector2,margin=0.):
	prepare()
	for foot in feet:
		var d=at-foot.center
		if absf(d.dot(foot.u))<=foot.half.x+margin and absf(d.dot(foot.v))<=foot.half.y+margin:return true
	return false

# Signed separating distance in the floor plane. A low shard has the same
# yaw and polygon as the rendered bevel, even after its first bounce.
static func separation(foot,relative,poly,angle):
	var hull=PackedVector2Array()
	var axes=[foot.u,foot.v]
	for v in poly:hull.append(Vector2(v.x,-v.y).rotated(-angle))
	for i in hull.size():
		var side=hull[i]-hull[i-1]
		if side.length_squared()>.000000001:axes.append(side.orthogonal().normalized())
	var gap=-INF
	var normal=Vector2.ZERO
	for axis in axes:
		var reach=foot.half.x*absf(axis.dot(foot.u))+foot.half.y*absf(axis.dot(foot.v))
		var lo=INF
		var hi=-INF
		for point in hull:
			var dot=axis.dot(relative+point)
			lo=minf(lo,dot)
			hi=maxf(hi,dot)
		if lo-reach>gap:
			gap=lo-reach
			normal=axis
		if -hi-reach>gap:
			gap=-hi-reach
			normal=-axis
	return Vector3(normal.x,gap,normal.y)

static func chair_sweep(c,a,b,angle,limit):
	if minf(a.y,b.y)>H+.46 or maxf(a.y,b.y)<H or not c.has("poly"):return {}
	prepare()
	var move=Vector2(b.x-a.x,b.z-a.z)
	if not extent.grow(c.radius+move.length()).has_point(Vector2(a.x,a.z)):return {}
	var angle_step=c.angle-angle
	var result={}
	for foot in chair_feet:
		var start=Vector2(a.x,a.z)-foot.center
		if start.length_squared()>pow(foot.half.length()+c.radius+move.length()+.001,2):continue
		if a.y>foot.top:continue # descending onto furniture uses the 3-D triangle trace
		var t=0.
		# Conservative advancement bounds tip closure by translation plus
		# angular travel, so even a spinning corner can be the first contact.
		for pass_id in 20:
			var sep=separation(foot,start+t*move,c.poly,angle+t*angle_step)
			var n=Vector3(sep.x,0.,sep.z)
			if sep.y<=.000025:
				var p=a.lerp(b,t)+n*maxf(0.,-sep.y)
				result={"normal":n,"p":p,"part":"chair_leg","time":t}
				limit=t
				break
			var closure=c.radius*absf(angle_step)-move.dot(Vector2(n.x,n.z))
			if closure<=.000001:break
			t+=sep.y/closure
			if t>limit or t>1.:break
	return result
