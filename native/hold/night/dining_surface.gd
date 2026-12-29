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
			if part in ["leg","chair_leg"]:legs.append(Vector2(p.x,p.z))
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

static func in_foot(at:Vector2):
	prepare()
	for p in legs:
		if absf(p.x-at.x)<.036 and absf(p.y-at.y)<.036:return true
	return false
