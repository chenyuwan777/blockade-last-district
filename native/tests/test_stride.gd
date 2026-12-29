extends SceneTree
## Fixed vertex pairs, never the closest point on successive frames. Use
## indexed triangles of the live skinned body, not the IK target positions.
const Night=preload("res://hold/night/watch.gd")
const G=preload("res://hold/night/ground.gd")
const DT=1./60.
var app
var checks=0
var failures=0
var models={}

func _initialize():call_deferred("run")

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("STRIDE FAIL ",msg)

func fit(node):
	var face=node.enemy_face
	var kit=face.tailor
	var body=node.model.find_child("geometry_0",true,false)
	for panel in [kit.core,kit.close]:
		check(panel.skin==body.skin and panel.get_node(panel.skeleton)==node.skeleton,"live binding")
		check(panel.transform==body.transform,"shared bind space")
	var digits=[]
	for hand in ["mixamorig_LeftHand","mixamorig_RightHand"]:
		var count=0
		for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
			var region=kit.ranges.get(hand+digit+"3",Vector2i.ZERO)
			if region.y-region.x==42:count+=1
		digits.append(count)
	if not models.has(face.id):
		print("STRIDE profile ",face.id," additional triangles base / close ",kit.detail_counts," nails ",digits)
		models[face.id]=true
	check(digits==[5,5],"all distal phalanges "+str(face.id))
	var a=kit.core.mesh.surface_get_arrays(0)
	for name in ["neck","collar"]:
		var region=kit.ranges[name]
		var blended=0
		for k in range(region.x,region.y):
			if a[Mesh.ARRAY_WEIGHTS][4*k+1]>.05 and a[Mesh.ARRAY_WEIGHTS][4*k+1]<.95:blended+=1
		check(blended>=36,"deforming "+name)
	for d in [24.,1.1,24.]:
		app._frame(node.global_position+Vector3.UP,.2,.17,d,42.)
		face.detail(node,app.camera)
		check(kit.core.visible and kit.close.visible==(d<2.),"common sole and collar, near seam and nails")
	var pairs=[]
	var rest=a[Mesh.ARRAY_VERTEX]
	var bones=a[Mesh.ARRAY_BONES]
	for foot in ["mixamorig_LeftFoot","mixamorig_RightFoot"]:
		var region=kit.ranges[foot+"Tread"]
		var pair=[-1,-1]
		for k in range(region.x,region.y):
			if rest[k].y>.00001:continue
			if pair[0]<0 or rest[k].z<rest[pair[0]].z:pair[0]=k
			if pair[1]<0 or rest[k].z>rest[pair[1]].z:pair[1]=k
		check(pair[0]>=0 and rest[pair[1]].z-rest[pair[0]].z>.27,"heel and toe")
		for k in pair:check(a[Mesh.ARRAY_WEIGHTS][4*k]>.999 and body.skin.get_bind_name(bones[4*k])==foot,"sole skin")
		pairs.append([bones[4*pair[0]],rest[pair[0]],rest[pair[1]]])
	return pairs

func attackers(lane):
	var drift=[]
	var visible=0
	var lag=0
	var scuffs=0
	var airborne=0
	var gap=0.
	var errors=0
	var steps=0
	for id in range(12,18):
		var sim=Night.new()
		sim.schedule.clear()
		sim.toggle()
		sim.door=0.
		for p in sim.team:p.hp=0.
		var m=sim.spawn(lane,id)
		m.thrown=true
		var node=app._opponent(m)
		var sc=node.contact_surface
		var pairs=fit(node)
		var anchors=[[],[]]
		var first=[-1,-1]
		var peak=[0.,0.]
		var levels={}
		for t in 1400:
			var before=sim.tracks.serial
			sim.tracks.tick(DT)
			sim._enemy(m,DT)
			node.step_live(m,DT)
			sc.pose()
			var walk=m.motion
			if walk.scuff>=0:
				scuffs+=1
				if walk.loaded[walk.scuff]:errors+=1
			if not walk.loaded[0] and not walk.loaded[1]:airborne+=1
			for j in 2:
				var skin=sc.matrices[pairs[j][0]]
				var a=skin*pairs[j][1]
				var b=skin*pairs[j][2]
				# A heel can overhang a riser. The uphill contact determines
				# the load level. Trigger when the actual sole reaches it.
				var ground=maxf(G.surface(a)[1],G.surface(b)[1])
				var y=maxf(absf(a.y-ground),absf(b.y-ground))
				if y>.002:first[j]=-1
				elif first[j]<0:first[j]=t
				if not walk.loaded[j]:
					if not anchors[j].is_empty():drift.append(peak[j])
					anchors[j]=[]
					continue
				gap=maxf(gap,y)
				if anchors[j].is_empty():
					anchors[j]=[a,b]
					peak[j]=0.
					if G.on_flight(walk.soles[j].origin):levels[G.stair(walk.soles[j].origin)]=true
				for k in 2:
					var delta=(a if k==0 else b)-anchors[j][k]
					peak[j]=maxf(peak[j],Vector2(delta.x,delta.z).length())
			if before!=sim.tracks.serial:
				var mark=sim.tracks.prints.back()
				var j=mark.foot
				visible+=1
				if not walk.loaded[j] or first[j]<0 or mark.person!=1000+id or mark.time!=sim.tracks.current or walk.stamp[j]!=t+1 or sim.tracks.serial!=before+1:errors+=1
				lag=maxi(lag,t-first[j])
			if m.stage=="breach":break
		for j in 2:
			if not anchors[j].is_empty():drift.append(peak[j])
		steps+=levels.size()
		check(levels.size()==18 and m.stage=="breach","all stairs "+str(id))
		node.free()
		app.infected.erase(id)
	drift.sort()
	print("STRIDE lane ",lane," supports / p95 mm / max mm / gap mm ",[drift.size(),drift[ceili(drift.size()*.95)-1]*1000.,drift.back()*1000.,gap*1000.]," steps / prints / lag ticks / errors / scuff / air ",[steps,visible,lag,errors,scuffs,airborne])
	check(drift.size()>180 and drift.back()<.005,"support drift")
	check(gap<.004,"support height")
	check(visible>=108 and lag<=2 and errors==0,"single load and impression")
	check((scuffs>0)==(lane==1) and (airborne>0)==(lane==0),"drag versus flight")

func guards():
	for mode in ["walk","rush","back","crouch","limp"]:
		var sim=Night.new()
		sim.schedule.clear()
		sim.toggle()
		var a=sim.team[0]
		a.gait=mode if mode!="limp" else "walk"
		if mode=="limp":a.hp=42.
		var intervals=[]
		var air=0
		for post in [3,1,2]:
			if not sim.assign(0,post):continue
			var prior=-1
			for t in 1700:
				if not a.moving:break
				var angle=a.heading
				var b=a.feet.boots
				var count=b[0].contacts+b[1].contacts
				sim._support(DT)
				if a.point.y<3.23 or absf(angle_difference(angle,a.heading))>.01:
					prior=-1
					continue
				if not b[0].planted and not b[1].planted:air+=1
				if count==b[0].contacts+b[1].contacts:continue
				if prior>=0:intervals.append(t-prior)
				prior=t
		intervals.sort()
		var median=intervals[intervals.size()/2]
		print("STRIDE guard ",mode," median step ticks / flight frames ",[median,air])
		check(median>=15 and median<=32 and ((air>0)==(mode=="rush")),"level cadence "+mode)

func run():
	AudioServer.set_bus_mute(0,true)
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	attackers(1)
	attackers(0)
	check(models.size()==4,"all four bodies")
	guards()
	app.queue_free()
	await process_frame
	print("STRIDE: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
