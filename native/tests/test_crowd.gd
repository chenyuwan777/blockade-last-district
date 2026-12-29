extends SceneTree
## Real actor construction, skin and material isolation. Deliberately avoid
## name-only checks: different ids could otherwise point to the same buffers.
const Cast=preload("res://hold/civilian.gd")
const Stride=preload("res://hold/infected_stride.gd")
var app
var checks=0
var failures=0
var maps=[{},{},{},{},{},{}]
var signatures=[{},{},{},{}]
var materials={}
var pairs={}
var lanes={}
var slots={}
var outfits={}
var memory0

func _initialize():
	if DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	AudioServer.set_bus_mute(0,true)
	call_deferred("run")

func check(ok,where):
	checks+=1
	if not ok:
		failures+=1
		printerr("CAST FAIL ",where)

func shared(channel,key,mesh):
	var map=maps[channel]
	if map.has(key):check(map[key]==mesh,"reused resource "+str(channel))
	else:
		map[key]=mesh
		if channel<4:
			var points=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			signatures[channel][hash(points)]=true
			if channel==3:
				var a=mesh.surface_get_arrays(0)
				var worst=0.
				for i in points.size():
					var sum=0.
					for k in 4:sum+=a[Mesh.ARRAY_WEIGHTS][i*4+k]
					worst=maxf(absf(sum-1.),worst)
				check(worst<.001,"normalized weights "+str(worst))

func inspect_actor(serial):
	var g=app.sim
	var lane=g.schedule[serial][1]
	var m=g.spawn(lane,serial)
	var actor=app._opponent(m)
	var face=actor.enemy_face
	var body=actor.model.find_child("geometry_0",true,false)
	var p=face.person
	var kit=face.tailor
	var pair=Vector2i(p.face,p.cut)
	check(not pairs.has(pair),"unique head and cut")
	pairs[pair]=true
	for item in [[lanes,Vector2i(lane,p.face)],[slots,Vector2i(serial%3,p.face)],[outfits,Vector2i(lane,p.cut)]]:
		item[0][item[1]]=item[0].get(item[1],0)+1
	check(p.rig==(3 if lane==0 else serial%3) and actor.identity==serial,"physical identity")
	check(body.get_active_material(0).get_shader_parameter("seed")==float(serial%13),"original stain")
	shared(0,p.face,face.faces[0].mesh)
	shared(1,p.face,face.faces[1].mesh)
	shared(2,p.face,face.hair.mesh)
	shared(3,p.rig*8+p.cut,face.coat.mesh)
	shared(4,p.rig,body.mesh)
	shared(5,p.rig,kit.core.mesh)
	check(face.coat.skin==body.skin and face.coat.get_node(face.coat.skeleton)==actor.skeleton,"outer layer bound")
	check(face.faces[0].mesh.get_surface_count()==2 and face.faces[0].mesh.surface_get_array_len(1)>90,"facial strands")
	for mat in [face.skin,face.iris,kit.cloth,body.get_active_material(0)]:
		check(not materials.has(mat),"expression and cloth isolation")
		materials[mat]=true
	var identity=p.duplicate()
	var pos=actor.global_position+Vector3.UP*.94
	var pupil=face.iris.get_shader_parameter("pupil")
	var prev=face.iris.get_shader_parameter("gaze")
	for i in 4:
		app._frame(pos,.2,.17,[1.2,8.,32.,1.2][i],42.)
		face.detail(actor,app.camera)
		check(face.tier==[0,1,2,0][i] and face.faces[0].visible==(face.tier==0) and face.faces[1].visible==(face.tier!=0),"LOD "+str(face.tier))
		check(face.hair.visible and face.coat.visible and kit.core.visible and p==identity,"persistent silhouette")
		check(face.iris.get_shader_parameter("gaze")==prev and face.iris.get_shader_parameter("pupil")==pupil,"no gaze reset")
		var delta=0.
		for k in 8:delta=maxf(delta,absf(face.faces[0].get_blend_shape_value(k)-face.faces[1].get_blend_shape_value(k)))
		check(delta<.00001,"paired expression weights")
	g.hostiles.erase(m)
	app.infected.erase(serial)
	actor.free()

func stair_queue():
	var g=app.sim
	var m=g.spawn(0,15)
	m.stage="stairs"
	m.heading=PI
	m.point=Vector3(.6372,0.,Stride.S.LOWER)
	var x=Stride.new(m,m.point)
	x.soles[0]=x.place(m.point+Vector3.FORWARD*.104,PI,0)
	var at=x.soles.duplicate()
	var serial=g.tracks.steps
	for k in 15:
		x.update(m,m.point,1./60.,g.tracks,g.pane)
		check(x.soles==at and x.loaded==[true,true] and x.contacts==[0,0] and g.tracks.steps==serial,"preserve first tread under queue")

func run():
	root.size=Vector2i(1440,900)
	app=load("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	await process_frame
	memory0=OS.get_static_memory_usage()
	for serial in 72:inspect_actor(serial)
	check(lanes.size()==24 and lanes.values().all(func(n):return n==3),"every head in both waves")
	check(slots.size()==36 and slots.values().all(func(n):return n==2),"uncoupled from door position")
	check(outfits.size()==16 and outfits.values().all(func(n):return n in [4,5]),"all trades")
	check(maps.map(func(m):return m.size()).slice(0,3)==[12,12,12],"bounded head meshes")
	check(maps[4].size()==4 and maps[5].size()==4 and maps[3].size()<=32,"bounded rig caches")
	check(signatures.map(func(m):return m.size())==maps.slice(0,4).map(func(m):return m.size()),"distinct geometry")
	print("CAST pairs ",pairs.size()," meshes near/far/hair/coat/body/bearing ",maps.map(func(m):return m.size())," static bytes incl retained test materials ",OS.get_static_memory_usage()-memory0)
	stair_queue()
	app.queue_free()
	materials.clear()
	await process_frame
	await process_frame
	print("CROWD: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
