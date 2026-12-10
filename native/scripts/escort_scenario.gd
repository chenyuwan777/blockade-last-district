extends RefCounted
# A short, replayable operation using the same navigation, combat and medicine
# as the full district. No scripted damage, arrival credit or teleports in tick.
const LIMIT=120.0
const PICKUP_AT=90.0
const ARRIVAL=Vector2(48,44)
const ENCOUNTERS=[
	{"at":8.0,"pos":Vector2(31,53),"count":4,"kind":"walker"},
	{"at":32.0,"pos":Vector2(64,45),"count":7,"kind":"runner"},
	{"at":65.0,"pos":Vector2(32,32),"count":8,"kind":"walker"}]

static func setup(sim):
	var starts=[Vector2(42,53),Vector2(34,44),Vector2(65,53),Vector2(54,43)]
	for i in range(sim.squads.size()):
		var s=sim.squads[i]
		for j in range(s.members.size()):
			var m=s.members[j]
			m.pos=sim._nearest_walkable(starts[i]+sim.FORMATION[j])
			m.heading=PI;m.task="警戒待命"
		sim._update_totals(s)
		s.target=s.pos
	sim.civilians.resize(3)
	var names=["诊所护士 · 杨澜","候诊居民 · 唐叔","药房学徒 · 小许"]
	for i in range(3):
		var c=sim.civilians[i]
		c.name=names[i];c.pos=Vector2(47.0+i*1.15,53.0)
		c.home=c.pos;c.path.clear();c.path_heights.clear()
		c.state="escorted";c.task="等待步枪组接应";c.timer=0.0
	for b in sim.buildings:b.civilians=0
	sim.mission.target=3;sim.mission.evac_time=LIMIT
	sim.mission.escort={"version":1,"stage":"rendezvous","delivered":0,"total":3,"elapsed":0.0,
		"limit":LIMIT,"ready_at":PICKUP_AT,"route_label":"诊所 → 中央路口","group_id":"alpha",
		"civilian_ids":["c_0","c_1","c_2"],"spawn_index":0,"wound_reported":false,"joined":false}
	sim.log.clear()
	sim._message("短程护送：四队各 4 人。步枪组接应诊所 3 名居民，带到中央路口；90 秒后接应车队抵达，120 秒关闭窗口。")

static func queue_threats(sim):
	var e=sim.mission.escort
	while e.spawn_index<ENCOUNTERS.size() and sim.time>=ENCOUNTERS[e.spawn_index].at:
		var event=ENCOUNTERS[e.spawn_index]
		for i in range(event.count):
			sim._pending.append({"type":event.kind,"pos":sim._nearest_walkable(event.pos+Vector2(float(i%3)*0.8,float(i/3)*0.8)),"trait":"none"})
		e.spawn_index+=1;sim.wave=e.spawn_index
		sim._message("街口发现感染者。火力组掩护通道，医疗组留意伤员。")

static func march_speed(sim, squad, person) -> float:
	if squad.id!=sim.mission.escort.group_id or squad.order=="retreat" or person.building_id!="":return person.speed
	var remaining=sim.civilians.filter(func(c):return c.hp>0 and not c.rescued and c.pos.distance_to(ARRIVAL)>2.2)
	if remaining.is_empty() or not sim.mission.escort.joined:return person.speed
	# The escort matches its slowest civilian. A move command must not simply
	# sprint away and leave the named patients stranded at the clinic door.
	return minf(person.speed,1.45)

static func civilians_tick(sim,dt):
	if sim.phase!="combat":return
	var e=sim.mission.escort
	var escorts=[]
	for s in sim.squads:
		if s.id!=e.group_id:continue
		for m in s.members:
			if m.hp>0 and m.building_id=="" and not m.get("medical_pose","") in ["kneel","wounded","pack"]:escorts.append(m)
	for c in sim.civilians:
		if c.hp<=0 or c.rescued:continue
		c.timer=maxf(0,c.timer-dt);c.attack_flash=maxf(0,c.attack_flash-dt)
		var leader={};var gap=INF
		for m in escorts:
			var d=c.pos.distance_to(m.pos)
			if d<gap and sim.line_of_sight(c.pos,m.pos):leader=m;gap=d
		var close_threat=false
		for z in sim.enemies:
			if z.hp>0 and z.building_id=="" and c.pos.distance_to(z.pos)<4.0 and sim.line_of_sight(c.pos,z.pos):close_threat=true;break
		if leader.is_empty() or gap>8.0:
			c.task="等待护送组靠近";c.path.clear();continue
		e.joined=true
		if close_threat:
			c.task="躲避感染者 · 等待掩护";c.path.clear();c.panic=1.0;continue
		c.panic=maxf(0,c.panic-dt)
		if c.pos.distance_to(ARRIVAL)<=2.2:
			c.task="集合点 · 等待接应";c.path.clear()
			if sim.time>=e.ready_at:
				c.rescued=true
				sim.mission.street_rescued+=1
				sim._message("%s已到达接应点。"%c.name)
			continue
		if gap<1.8 and leader.pos.distance_to(ARRIVAL)>=4.0:
			c.task="跟随护送组 · 等待前进";c.path.clear();continue
		c.task="跟随步枪组过街"
		if c.timer<=0 or c.path.is_empty():
			# Offset behind the real nearest escort; every step follows nav.
			var goal=leader.pos+(c.pos-leader.pos).normalized()*1.1
			if leader.pos.distance_to(ARRIVAL)<4.0:goal=ARRIVAL+Vector2(float(int(c.id.trim_prefix("c_")))-1.0,0)
			c.path=sim.find_path(c.pos,sim._nearest_walkable(goal));c.timer=0.65
			# A moving target must not send the pedestrian back to the snapped
			# start grid cell every replan. Skip only geometrically clear legs.
			while c.path.size()>1 and sim._street_line_clear(c.pos,c.path[1]):c.path.pop_front()
		c.speed=1.5 if c.id=="c_1" else 1.85
		var budget=c.speed*dt*sim._surface_speed(c)
		while budget>0 and not c.path.is_empty():
			var delta:Vector2=c.path[0]-c.pos
			var distance=delta.length()
			if distance>0.0001:c.heading=atan2(delta.x,delta.y)
			if distance<=budget:
				c.pos=c.path.pop_front();budget-=distance
			else:c.pos+=delta/distance*budget;budget=0
		c.surface=sim.City.surface_at(c.pos)

static func check_mission(sim):
	var e=sim.mission.escort
	e.elapsed=sim.time
	var living=0;var arrived=0;var survivors=0;var staged=0
	for c in sim.civilians:
		if c.rescued:arrived+=1
		if c.hp>0:survivors+=1
		if c.hp>0 and c.pos.distance_to(ARRIVAL)<=2.2:staged+=1
	for s in sim.squads:
		for m in s.members:
			if m.hp>0:living+=1
			if m.hp>0 and m.hp<m.max_hp and not e.wound_reported:
				e.wound_reported=true
				sim._message("%s受伤。选择队伍查看伤员；H 原地自救，或点姓名旁的呼叫医疗，让其余队员继续护送。"%m.name)
	e.delivered=arrived;sim.mission.rescued=arrived
	sim.mission.evacuated=living;sim.mission.evac_ready=sim.time>=e.ready_at
	e.stage="hold" if staged==e.total else "escort" if e.joined else "rendezvous"
	if arrived==e.total:
		e.stage="complete";sim.phase="victory"
		sim.mission.result="诊所 %d 名居民全部抵达接应点，%d 名队员生还。护送用时 %d 秒。"%[arrived,living,ceili(sim.time)]
	elif survivors<e.total or living==0 or sim.time>=e.limit:
		e.stage="failed";sim.phase="defeat"
		sim.mission.result="护送中止："+("有居民遇难。" if survivors<e.total else "护送组失联。" if living==0 else "错过接应窗口。")+" 已接应 %d / %d 人。"%[arrived,e.total]
	if sim.phase in ["victory","defeat"]:sim._message(sim.mission.result)

static func validate(data) -> bool:
	if not data.mission.has("escort"):return true
	var e=data.mission.escort
	var schema={"version":1,"stage":"","delivered":0,"total":3,"elapsed":0.0,"limit":LIMIT,"ready_at":PICKUP_AT,
		"route_label":"","group_id":"alpha","civilian_ids":[""],"spawn_index":0,"wound_reported":false,"joined":false}
	# Validation runs before Sim mutates, including the optional operation state.
	for key in schema:
		if not e is Dictionary or not e.has(key):return false
		if typeof(e[key])!=typeof(schema[key]) and not (typeof(schema[key])==TYPE_FLOAT and typeof(e[key])==TYPE_INT):return false
	if e.version!=1 or e.total!=3 or e.limit!=LIMIT or e.ready_at!=PICKUP_AT:return false
	if e.group_id!="alpha" or not e.stage in ["rendezvous","escort","hold","complete","failed"]:return false
	if e.spawn_index<0 or e.spawn_index>ENCOUNTERS.size() or e.delivered<0 or e.delivered>3:return false
	if not is_finite(e.elapsed) or e.elapsed<0 or absf(e.elapsed-data.time)>0.11:return false
	if e.civilian_ids!=["c_0","c_1","c_2"] or data.civilians.size()!=3:return false
	var arrived=0
	for i in range(3):
		if data.civilians[i].id!=e.civilian_ids[i]:return false
		if data.civilians[i].rescued:arrived+=1
	return arrived==e.delivered
