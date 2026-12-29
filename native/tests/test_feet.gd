extends "res://tests/test_eyes.gd"
## Live, fixed-step audit. Reconstruct both soles from independently read
## meshes and skin bind matrices, never from the planner's desired poses.
const Ground=Night.Tracks.Ground
var probes=[[],[]]
var skin
var last=[null,null]
var seen={}
var flights={}
var contacts=0
var samples=0
var rollovers=0
var peak_gap=0.
var penetration=0.
var slip=0.
var mark_error=0.
var foot_error=0.
var hip=0.
var misses=0
var height_failure=""
var peak_jump=0.
var wrong_level=0
var stamps=0
var back_steps=0
var water_seen=false
var ripple_error=0.
var gap_log=""
var hip_log=""
var jump_log=""
var ik_log=""

class NoFeet:
	func update(_man,_before,_dt,_speed,_blocked,_tracks,_pane):pass

func read_boot():
	var garment=hero.outfit.get_node("Uniform")
	var arrays=garment.mesh.surface_get_arrays(0)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var bones=arrays[Mesh.ARRAY_BONES]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	skin=garment.skin
	probes=[[],[]]
	for i in vertices.size():
		var pos=vertices[i]
		if pos.y>.05 or weights[i*4]<.999:continue
		var joint=bones[i*4]
		if joint not in [57,62]:continue
		# Lowest ring, maximum boot length and intermediate toe section.
		if pos.y<.0051 or absf(pos.z)>.1658 or (absf(pos.x-.091*signf(pos.x))>.068 and pos.y<.025):
			probes[0 if joint==57 else 1].append(pos)
	for mount in hero.skeleton.find_children("*","BoneAttachment3D",true,false):
		if mount.bone_idx not in [57,62]:continue
		var index=0 if mount.bone_idx==57 else 1
		for node in mount.find_children("bevel0","MultiMeshInstance3D",true,false):
			var boxes=node.get_meta("audit_bounds")
			check(boxes.size()==12,"twelve outsole bars")
			for box in boxes:
				for k in 8:
					var p=box.get_endpoint(k)
					if p.y<.003:probes[index].append(p)
	check(probes[0].size()>100 and probes[1].size()>100,"skinned sole and physical lugs available")
	last=[null,null]
	seen={}
	flights={}

# Dimensions read from apartment.stairs, floorboards and Weather's entry mat.
# Use the projecting nosing as the leading edge, independently of surface().
func floor_y(p:Vector3):
	if p.x>-.099 and p.x<1.619 and p.z>-2.64 and p.z<2.4024:
		return .18*clampi(ceili((2.4024-p.z)/.28),1,18)
	if p.y>1.62:return 3.24885 if p.x>=-1.653 and p.x<=1.912 else 3.249
	if absf(p.x)<.91 and p.z>=5.856 and p.z<6.62:return .0275
	if p.x>=-.75 and p.x<.43 and p.z>=6.677 and p.z<7.327:return .001
	return 0.

func measure(t,track_camera):
	var rig=hero.skeleton
	if hero.legs.pelvis_drop>hip:hip_log=str([man.id,t,man.point,man.feet.phase,man.feet.swing,man.feet.boots[0].frame.origin,man.feet.boots[1].frame.origin,hero.skeleton.get_bone_global_pose(1).origin])
	hip=maxf(hip,hero.legs.pelvis_drop)
	for i in 2:
		var boot=man.feet.boots[i]
		var joint=57 if i==0 else 62
		var world=rig.global_transform*rig.get_bone_global_pose(joint)*skin.get_bind_pose(joint)
		var origin=Vector3(.091 if i==0 else -.091,.002,0.)
		var center=world*origin
		if center.distance_to(boot.frame.origin)>foot_error:
			var m=[]
			for jj in [joint-2,joint-1,joint]:
				m.append([rig.get_bone_rest(jj).origin,rig.get_bone_pose_position(jj),rig.get_bone_pose_scale(jj)])
			ik_log=str([man.id,t,i,man.point,boot.frame.origin,center,hero.legs.targets[i].origin,rig.get_bone_global_pose(joint).origin,hero.legs.pelvis_drop,m])
		foot_error=maxf(foot_error,center.distance_to(boot.frame.origin))
		if last[i]!=null:
			if center.distance_to(last[i][0])>peak_jump:jump_log=str([man.id,t,man.point,man.feet.phase,man.feet.swing,boot.start.origin,boot.target.origin,last[i][0],center])
			peak_jump=maxf(peak_jump,center.distance_to(last[i][0]))
			if last[i][1] and boot.planted:slip=maxf(slip,center.distance_to(last[i][0]))
		last[i]=[center,boot.planted]
		if track_camera and not app.camera.is_position_in_frustum(center):
			if misses<4:print("FRAMING ",[t,man.point,center,app.center,app.camera.to_local(center)])
			misses+=1
		var gap=[INF,INF]
		for local in probes[i]:
			var p=world*local
			var d=p.y-floor_y(p)
			if d< -penetration:
				penetration=-d
				height_failure=str([t,man.id,i,man.point,center,p,local,man.feet.phase])
			if local.y<.003 and absf(local.z)>.045:
				var part=0 if local.z<0. else 1
				gap[part]=minf(gap[part],absf(d))
		if boot.planted:
			contacts+=1
			if maxf(gap[0],gap[1])>peak_gap:gap_log=str([man.id,t,i,man.point,boot.frame,center,gap])
			peak_gap=maxf(peak_gap,maxf(gap[0],gap[1]))
			if center.z> -2.64 and center.z<2.4 and center.x>0. and center.x<1.62:
				flights[roundi(center.y/.18)]=true
				if man.gait=="back" and man.point.y>0. and man.point.y<Night.H:
					if world.basis.z.z<-.95:back_steps+=1
		elif boot.loaded[0]!=boot.loaded[1]:rollovers+=1
		var ink=boot.strike
		if ink.is_empty() or ink.id==0:continue
		var n=seen.get(ink.id,0)
		for j in range(n,ink.rows.size()):
			var row=ink.rows[j]
			var lug=world*(origin+Vector3.BACK*(-.142+.025*row[0]))
			mark_error=maxf(mark_error,lug.distance_to(row[5]))
			if absf(row[1]-.0008-floor_y(row[5]))>.0006:
				if wrong_level<4:print("WRONG layer ",[t,man.id,i,row,floor_y(row[5])])
				wrong_level+=1
			var normal=Vector3(sin(row[6]),0.,cos(row[6]))
			if normal.dot(world.basis.z.normalized())<.985:
				if wrong_level<4:print("WRONG angle ",[t,man.id,i,row,normal,world.basis.z])
				wrong_level+=1
			stamps+=1
		seen[ink.id]=ink.rows.size()
	samples+=1

func frozen():
	var feet=man.feet
	return [app.sim.time,man.point,man.meter,feet.elapsed,feet.boots[0].frame,feet.boots[1].frame,hero.skeleton.get_bone_global_pose(57),hero.skeleton.get_bone_global_pose(62),app.weather.water.get_shader_parameter("clock_seconds"),app.weather.water.get_shader_parameter("strike0"),app.sim.tracks.current,app.sim.tracks.steps,app.sim.tracks.serial,app.sim.tracks.revision,app.sim.tracks.state(man.id).water.duplicate(),app.sim.pane.age]

func cuts():
	app.toggle()
	var hold=frozen()
	for code in [KEY_7,KEY_8,KEY_9,KEY_V,KEY_U,KEY_U,KEY_U]:
		key(code)
		var shot=app.camera.global_transform
		for i in 4:app._sync(.14)
		check(frozen()==hold and shot.is_equal_approx(app.camera.global_transform),"paused contact "+str(code))
	check(app.foot_view and app.following,"return to boots")
	app.toggle()

func combat_clock(sim,id):
	var a=sim.team[id]
	return [sim.time,a.point,a.meter,a.station,a.moving,a.waiting,a.job,a.elapsed,a.interacting,a.ammo,a.shots,sim.kits,sim.door,sim.door_worker,sim.stair_owner,sim.finished_work]

func route(id,gait,recall,live):
	app.reset()
	var sim=app.sim
	man=sim.team[id]
	hero=app.guards[id]
	read_boot()
	reference=Night.new()
	reference.setup_drill(true)
	for actor in reference.team:actor.feet=NoFeet.new()
	if not live:
		for s in [sim,reference]:s.schedule.clear()
	app.toggle()
	reference.toggle()
	if live:
		for i in 38*60:
			sim.tick(STEP)
			reference.tick(STEP)
		app._sync(STEP)
	else:
		for s in [sim,reference]:s.door=45.
	key(KEY_F1+id)
	# Reverse is a movement fixture, not a persistent preference on Z.
	if gait=="back":sim.team[id].gait=gait
	for change in 5:
		if sim.gait==gait:break
		key(KEY_Z)
	reference.team[id].gait=gait
	check(sim.gait==gait,"selected gait "+gait)
	key(KEY_R)
	reference.assign(id,3,"gate")
	key(KEY_U)
	check(sim.door_worker==id and app.foot_view,"assigned "+str(id))
	var arrival=-1
	var done=-1
	var sync=true
	var stairs=0
	var route_start=stamps
	var returned=false
	# Arrival and return deadlines for the exact six fixtures, in ticks
	# from dispatch. Earlier arrivals are also regressions.
	var clock={"3rush":[640,1165],"3walk":[1106,1947],"3back":[1372,2370],
		"0walk":[1129,2391],"1back":[1414,2943],"2rush":[456,1027]}[str(id)+gait]
	var arrived_home=-1
	for tick in clock[1]+1:
		for s in [sim,reference]:s.tick(STEP)
		if live:
			app._sync(STEP)
			var wave=app.weather.water.get_shader_parameter("strike0")
			if wave!=null and wave.w>0. and wave.z>38.:
				for k in range(sim.tracks.prints.size()-1,-1,-1):
					var mark=sim.tracks.prints[k]
					if not mark.soaked:continue
					if mark.person==id:
						for row in mark.rows:
							if row[3]!="water":continue
							var actual=Vector2(row[5].x,row[5].z)-Ground.POOL.get_center()
							ripple_error=maxf(ripple_error,Vector2(wave.x,wave.y).distance_to(actual))
							water_seen=true
							break
					break
		else:hero.pose(man,STEP,false,false)
		sync=sync and combat_clock(sim,id)==combat_clock(reference,id)
		measure(tick,live)
		if man.point.y>0. and man.point.y<Night.H:
			stairs+=1
			if live and stairs==43:cuts()
		if man.interacting and arrival<0:
			arrival=tick
			if live:cuts()
		if recall and arrival>=0 and tick==arrival+22:
			key(KEY_3)
			reference.assign(id,2)
		if sim.finished_work>0 and done<0:done=tick
		if arrival>=0 and man.station>=0 and man.station!=3:
			returned=true
			arrived_home=tick
			break
	check([arrival,arrived_home]==clock,"out and back timing "+str([id,gait,arrival,arrived_home]))
	check(sync,"fixed simulation clock, travel and cost "+str(id))
	check(arrival>=0 and returned and flights.size()==18,"both landings and eighteen treads "+str(id))
	check(sim.kits==(2 if recall else 1) and (done<0 if recall else done-arrival==96),"job charge, timing or redirect")
	var serial=sim.tracks.state(id).counter
	for i in 55:
		sim.tick(STEP)
		hero.pose(man,STEP,false,false)
		measure(i,false)
		if i==24:serial=sim.tracks.state(id).counter
	check(sim.tracks.state(id).counter==serial,"quiet stance")
	print("FEET route ",[id,gait,arrival,done,stairs,flights.size(),stamps-route_start])

func flat_walk(x,z,heading,style):
	var sim=Night.new()
	var a=sim.team[3]
	sim.schedule.clear()
	sim.toggle()
	var start=Vector3(x,Night.H if x>3. else 0.,z)
	a.line=[start,start-Vector3.BACK*3.62]
	a.destination=a.line
	a.meter=0.
	a.turn=0.
	a.moving=true
	a.station=-1
	a.gait=style
	a.feet=Night.Footwork.new(start,heading)
	Night.place(a,start)
	a.heading=heading
	return sim

func water_and_glass():
	# Travel along the rim so that only the left boot enters the water.
	var wet=flat_walk(.424,7.59,PI,"walk")
	var soaked=false
	var single=true
	for j in 102:
		wet.tick(STEP)
		var amounts=wet.tracks.state(3).water
		if amounts[0]>.98:soaked=true
		if amounts[1]>0.:single=false
	check(soaked and single,"one shoe in the pool, other dry")
	var dry=true
	var fade=[]
	for strike in wet.tracks.prints:
		if strike.foot==1 and strike.wet>0.:dry=false
		if strike.foot==0 and strike.wet>0.:fade.append(strike.wet)
	check(dry and fade.size()>=2 and fade.front()>fade.back(),"only wet side transfers")
	var retreat=flat_walk(4.1,5.49,0.,"back")
	var a=retreat.team[3]
	var g=retreat.pane
	var pos=Vector3(4.207,Night.H+.013,5.08)
	var chip={"floor":"wood","p":pos,"v":Vector3.ZERO,"radius":.015,"settled":true,"large":false,"id":0,"angle":0.,"spin":1.,"bounces":2}
	g.chips.append(chip)
	var large=chip.duplicate()
	large.large=true
	g.chips.append(large)
	check(g.kick(pos,Vector3.ZERO)==0 and g.kick(pos-Vector3.UP*Night.H,Vector3.BACK)==0,"quiet stance and other floor")
	var hit=false
	var toward=false
	for j in 27:
		retreat.tick(STEP)
		if not chip.settled:
			hit=true
			toward=chip.v.z<0. and a.feet.boots[0].frame.basis.z.z>.96
			break
	check(hit and toward and large.settled,"backpedalling pushes small shard along actual travel")
	print("FEET transfer ",fade," toe and chip ",[a.feet.boots[0].frame.basis.z,chip.v])

func queue():
	var sim=Night.new()
	var baseline=Night.new()
	for a in baseline.team:a.feet=NoFeet.new()
	for s in [sim,baseline]:
		s.schedule.clear()
		s.toggle()
		s.assign(0,3)
		s.assign(3,3)
	var waiting=0
	var same=true
	var stable=true
	var stamps_before=-1
	for i in 966:
		for s in [sim,baseline]:s.tick(STEP)
		if i<965 and sim.team[0].station==3 and sim.team[3].station==3:same=false
		if sim.team.filter(func(m):return m.point.y>.0001 and m.point.y<Night.H-.0001).size()>1:same=false
		for id in [0,3]:
			same=same and combat_clock(sim,id)==combat_clock(baseline,id)
			if sim.team[id].waiting:
				waiting+=1
				if waiting==26:stamps_before=sim.tracks.state(id).counter
				if waiting>26 and stamps_before!=sim.tracks.state(id).counter:stable=false
	check(waiting==314 and same and stable and sim.team[0].station==3 and sim.team[3].station==3,"single stair, stopped feet and identical queue")
	print("FEET queue wait steps ",waiting)

func mid_stair():
	app.reset()
	var sim=app.sim
	sim.schedule.clear()
	sim.door=45.
	man=sim.team[3]
	hero=app.guards[3]
	read_boot()
	app.toggle()
	key(KEY_F4)
	key(KEY_R)
	key(KEY_U)
	var reversed=false
	var old=[]
	for tick in 760:
		sim.tick(STEP)
		hero.pose(man,STEP,false,false)
		measure(tick,false)
		if not reversed and man.point.y<1.57:
			app.toggle()
			var before=frozen()
			key(KEY_3)
			old=sim.tracks.prints.duplicate(true)
			check(frozen()==before and sim.door_worker<0,"mid-stair cancel does not move a foot")
			app.toggle()
			reversed=true
		if reversed and man.station==2:break
	check(reversed and man.station==2 and sim.stair_owner==-1 and sim.kits==2,"mid-stair return")
	check(not old.is_empty() and sim.tracks.prints[0]==old[0],"prior prints retained after reversal")

func run():
	AudioServer.set_bus_mute(0,true)
	water_and_glass()
	queue()
	app=preload("res://hold/night/first.tscn").instantiate()
	app.review_mode=true
	root.add_child(app)
	app.set_process(false)
	await process_frame
	key(KEY_M)
	await process_frame
	for gait in ["rush","walk","back"]:
		route(3,gait,true,true)
		await process_frame
	route(0,"walk",false,false)
	await process_frame
	route(1,"back",false,false)
	await process_frame
	route(2,"rush",false,false)
	await process_frame
	mid_stair()
	if hip>=.235 or peak_jump>=.3:print("HIP ",hip,hip_log," JUMP ",jump_log)
	if peak_gap>=.0006 or penetration>=.0006 or foot_error>=.0002:print("GAP location ",gap_log," IK ",ik_log," penetration ",height_failure)
	check(hip<.235 and peak_jump<.3,"bounded pelvis drop and swing displacement")
	check(foot_error<.0002 and slip<.0002,"locked ankle IK")
	check(peak_gap<.0006 and penetration<.0006,"supported heel and ball, clear risers")
	check(stamps>400 and mark_error<.0002 and wrong_level==0,"lug alignment and levels")
	check(rollovers>40 and back_steps>40,"independent contacts and backward facing")
	check(misses==0,"follow camera")
	check(water_seen and ripple_error<.00001,"physical wave anchored to first loaded lug")
	app.reset()
	check(app.weather.water.get_shader_parameter("strike0")==Vector4.ZERO,"no waves left after reset")
	print("FEET mm gap / overlap / slip / target / print / hips / jump ",[peak_gap,penetration,slip,foot_error,mark_error,hip,peak_jump].map(func(x):return x*1000.))
	print("FEET frames / supports / rollovers / impressions / errors / misses ",[samples,contacts,rollovers,stamps,wrong_level,misses])
	print("FOOTING: ",checks," checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
