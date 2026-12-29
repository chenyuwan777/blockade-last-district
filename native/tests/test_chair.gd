extends SceneTree
const Pane=preload("res://hold/night/pane.gd")
const Solids=preload("res://hold/solids.gd")
const Room=preload("res://hold/rooms.gd")
const D=preload("res://hold/night/dining_surface.gd")
var app
var bad=0
var checked=0
func check(ok,label):
	checked+=1
	if not ok:
		bad+=1
		printerr("CHAIR FAIL ",label)
func _initialize():call_deferred("run")

func sample(leg,shape,tag,kind):
	var p=app.sim.pane
	p.contacts.clear()
	var c=p.chips[0]
	var axis=leg.basis.orthonormalized()
	var floor=Pane.WOOD_TOP
	var z=.041 if kind=="edge" else .17 if kind=="gap" else 0.
	var point=Vector3(leg.origin.x,floor,leg.origin.z)+axis*Vector3(-.020 if kind=="gap" else -.109,0.,z)
	c.angle=axis.get_euler().y
	c.p=point+Vector3.UP*.00126
	c.floor="wood"
	c.settled=true
	c.spin=4.
	c.part="wood"
	c.bounces=0
	c.v=Vector3.ZERO
	var dir=axis.x
	check(p.kick(point+Vector3.UP*.022,dir*2.94,point+Vector3.UP*.022,1,1)==0,"raised")
	check(p.kick(point,dir*2.94,point-dir*.06,1,0)==1 and p.last_kick.actor==1 and p.last_kick.side==0,"heel")
	var overlap=0.
	var err=0.
	var near=INF
	var bounced=false
	var deflected=false
	var settled=-1
	var n=app.effects.shard_nodes[0]
	var verts=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var seen=[]
	for t in range(1,91):
		p.tick(1./60.)
		app.effects.sync()
		var hull=PackedVector2Array()
		var pts=[]
		for x in verts:
			var y=n.global_transform*x
			pts.append(y)
			hull.append(Vector2(y.x,y.z))
			near=minf(near,y.y-floor)
		for j in c.poly:
			var want=c.p+Basis(Vector3.UP,c.angle)*Vector3(j.x,0.,-j.y)-Vector3.UP*c.thick*.5
			var best=INF
			for pt in pts:best=minf(best,pt.distance_to(want))
			err=maxf(err,best)
		hull=Geometry2D.convex_hull(hull)
		for poly in Geometry2D.intersect_polygons(shape,hull):
			var area=0.
			for i in poly.size():area+=poly[i].cross(poly[(i+1)%poly.size()])
			overlap=maxf(overlap,absf(area)*.5)
		if c.v.dot(dir)<-.01:bounced=true
		if absf(c.v.dot(axis.z))>.04:deflected=true
		seen.append([t,roundi(10000.*(c.p-point).dot(dir)),roundi(c.v.dot(dir)*1000),p.contacts.get("chair_leg",0)])
		if c.settled:
			settled=t
			break
	var forward=(c.p-point).dot(dir)
	var touches=p.contacts.get("chair_leg",0)
	print("LEG ",JSON.stringify([tag,kind,touches,bounced,overlap*1000000.,near*1000.,err*1000.,settled,forward,seen]))
	check(err<.00005 and near>=-.0001 and settled>0 and c.floor=="wood","rest "+tag+kind)
	check(overlap<.000001,"intrusion "+tag+kind)
	check((touches==0 and forward>.078 and not bounced) if kind=="gap" else (touches>=1 and (bounced or (kind=="edge" and deflected))),"trace "+tag+kind)

func run():
	AudioServer.set_bus_mute(0,true)
	app=load("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	await process_frame
	var c={"radius":.026,"angle":0.,"p":Vector3.ZERO,"floor":"wood","settled":true,"large":false,"id":0,"thick":.0022,"air":0.}
	c.poly=Pane.contour(c)
	app.sim.pane.chips.append(c)
	app.effects.sync()
	var model=Solids.new()
	Room.dining(model)
	var i=0
	for chair in model.get_children():
		if not str(chair.name).begins_with("DiningChair") and not chair.parts.has("box1"):continue
		for row in chair.parts["box1"].instances:
			var tf=Transform3D(Basis.IDENTITY,Vector3.UP*Pane.H)*chair.transform*row[0]
			if tf.origin.y>Pane.H+.4:continue
			var footprint=PackedVector2Array()
			for v in Solids.shape("box").get_faces():
				var at=tf*v
				footprint.append(Vector2(at.x,at.z))
			footprint=Geometry2D.convex_hull(footprint)
			if row[0].origin.z>0.:tf.basis=tf.basis.rotated(Vector3.UP,PI)
			check(absf(tf.basis.x.normalized().z)>.1,"real yaw")
			for kind in ["center","edge","gap"]:sample(tf,footprint,str(i),kind)
			i+=1
	check(i==8,"both rotated chairs")
	model.free()
	app.queue_free()
	await process_frame
	await process_frame
	print("CHAIR: ",checked," checks, ",bad," failures")
	quit(1 if bad else 0)
