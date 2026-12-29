extends RefCounted
## All coordinates are metres. Both the cutaway and combat use the same planes.
# The scene can sample the moving rig on the shot step. Neither signal
# decides eligibility, health, or the next shot. Standalone replays need no view.
signal door_loaded
signal opponents_advanced(dt:float)
signal shot_landed(shot:Dictionary,shooter:Dictionary,victim:Dictionary)
var shot_serial=0
const Grapple=preload("res://hold/grapple.gd")
var melee_serial=0
var melee_log=[]
const H = 3.24
const SOUTH = 6.0
const WEST = -6.0
const GateSkin=preload("res://hold/door_contact.gd")
const GATE=GateSkin.Z
const LOWER = 2.4
const UPPER = -2.64
const STEPS = 18
const RUN = LOWER - UPPER
const WEST_OPEN = Vector2(1.73, 4.87)
const SOUTH_OPEN = Vector2(2.03, 5.37)
const DURATION = 90.0
const POSTS = ["西窗", "南窗", "楼梯口", "店门"]
const NAMES = ["陆骁", "陈川", "林野", "周岳"]
const STATIONS = [Vector3(-5.55,H,2.93),Vector3(4.06,H,5.55),Vector3(1.09,H,-3.24)]
const HUB = Vector3(-0.84,H,4.32)
# One continuous polyline per branch. Order changes reverse progress on the
# current branch, without snapping to a graph node or teleporting to the hub.
const BRANCHES = [
	[HUB,Vector3(-4.85,H,4.32),Vector3(-5.55,H,3.87)],
	[HUB,Vector3(2.92,H,4.32),Vector3(2.92,H,5.55)],
	[HUB,Vector3(-0.84,H,-3.3),Vector3(0.14,H,-3.3)],
	[HUB,Vector3(-0.84,H,-3.3),Vector3(0.18,H,-3.3),Vector3(0.18,H,UPPER),Vector3(0.18,0,LOWER),Vector3(0.18,0,5.76),Vector3(-0.65,0,7.03)]
]
const WAVES = [
	[2,0,5,1.25],[10,1,6,1.1],[18,0,3,1.8],
	[25,1,7,.95],[30,0,6,1.05],[39,0,6,1.1],
	[45,1,7,1.0],[54,1,4,1.4],[58,0,7,.96],
	[65,1,6,1.05],[68,0,4,1.3],[74,1,6,.94],[77,0,5,.93]
]
var time=0.0
var mode="ready"
var focus=0
var repair=false
var work=0.0
var kits=2
var door=100.0
var breaches=0
var stopped=0
var team=[]
var hostiles=[]
var events=[]
var schedule=[]
var cursor=0
var arm=0
var progress=0.0
var lengths=[]
var door_jolt=0.0
var facade=GateSkin.new()
var door_hits=[]
var last_notice=""
var notice_left=0.0

func _init():
	for line in BRANCHES:
		var d=0.0
		for i in range(1,line.size()):d+=line[i-1].distance_to(line[i])
		lengths.append(d)
	progress=lengths[0]
	for i in 4:
		var man=body(STATIONS[i] if i<3 else BRANCHES[0].back())
		man.merge({"name":NAMES[i],"station":i if i<3 else 0,"ammo":18,
			"reload":0.0,"task":"驻防","pitch":0.0,"target":-1,"shots":0})
		man.heading=-PI/2 if i in [0,3] else 0.
		team.append(man)
	for wave in WAVES:
		for j in wave[2]:
			schedule.append([wave[0]+j*wave[3],wave[1]])
	schedule.sort_custom(func(a,b):return a[0]<b[0])

static func body(p:Vector3):
	return {"point":p,"pos":Vector2(p.x,p.z),"elevation":p.y,"attack_flash":0.,
		"heading":0.,"hp":100.,"max_hp":100.,"cooldown":0.}

static func place(unit:Dictionary,p:Vector3):
	var diff=p-unit.point
	if diff.length_squared()>.00000001:unit.heading=atan2(diff.x,diff.z)
	unit.point=p
	unit.pos=Vector2(p.x,p.z)
	unit.elevation=p.y

static func along(points:Array,meters:float)->Vector3:
	for i in range(1,points.size()):
		var d=points[i-1].distance_to(points[i])
		if meters<d:return points[i-1].lerp(points[i],meters/d)
		meters-=d
	return points.back()

func notify(message:String,span=2.1):
	last_notice=message
	notice_left=span

func finished():return mode in ["won","lost"]

func toggle():
	if finished():return
	mode="paused" if mode=="running" else "running"
	notice_left=0.

func dispatch(post:int):
	if post<0 or post>=3 or finished():return
	if team[3].hp<=0:
		notify("周岳已倒下，无法换防")
		return
	var unchanged=focus==post and not repair
	focus=post
	repair=false
	work=0.
	if unchanged and team[3].station==post:
		notify("周岳已在"+POSTS[post])
	elif mode=="ready":notify("已部署支援命令  ·  开始后前往"+POSTS[post])
	else:notify("周岳  →  "+POSTS[post]+("  ·  继续后出发" if mode=="paused" else ""))

func reinforce():
	if repair or finished():return
	if door>=100 or kits<=0 or team[3].hp<=0:
		notify("店门完好" if door>=100 else "没有可用的加固材料或队员")
		return
	repair=true
	work=0.
	notify("周岳下楼加固  ·  切换防位可召回")

func _support(dt):
	var man=team[3]
	if man.hp<=0:
		repair=false
		return
	var desired=3 if repair else focus
	# The two stair destinations share their corridor as far as the landing.
	if desired!=arm and desired>=2 and arm>=2 and progress<=7.62:arm=desired
	var turn=7.62 if desired>=2 and arm>=2 else 0.
	var distance=dt*(2.65 if man.point.y>0 and man.point.y<H else 4.45)
	if arm!=desired:
		progress=move_toward(progress,turn,distance)
		if progress==turn:arm=desired
	else:
		progress=move_toward(progress,lengths[arm],distance)
	place(man,along(BRANCHES[arm],progress))
	if progress!=lengths[arm] or desired!=arm:
		man.station=-1
		man.task="下楼加固" if repair else "转移至"+POSTS[focus]
		man.target=-1
		man.pitch=0.
		return
	if arm<3:
		if man.station!=arm:
			man.heading=-PI/2 if arm==0 else 0.
			man.task="驻防"
		man.station=arm
		return
	man.station=-1
	man.heading=0.
	man.task="修理店门"
	work+=dt
	if work>=1.6 and not hostiles.any(func(m):return m.stage=="shop" and absf(m.point.z-GATE)<.3):
		kits-=1
		door=minf(100.,door+45.)
		repair=false
		work=0.
		notify("店门已加固  ·  周岳返回"+POSTS[focus])

func spawn(lane:int,id:int):
	var spread=(id%3-1)*.5
	var x=-10.55+spread
	var z=(8.6 if lane==0 else 10.75)+spread
	var slot=(id%3-1)*.58
	var path=[Vector3(x,0,-8),Vector3(x,0,z),Vector3(-2.5,0,z),Vector3(slot,0,GATE+.57)] if lane==0 else [Vector3(16,0,z),Vector3(3,0,z),Vector3(slot,0,GATE+.57)]
	var m=body(path[0])
	m.merge({"id":id,"source":lane,"route":path,"node":1,"stage":"street","slot":slot,
		"swing":null,"speed":(3.65 if lane==0 else 2.55)+.13*(id%3),"kind":"runner" if lane==0 else "walker"})
	hostiles.append(m)
	return m

func _enemy(m,dt):
	m.attack_flash=maxf(0.,m.attack_flash-dt)
	m.cooldown=maxf(0.,m.cooldown-dt)
	if m.swing!=null:
		m.swing.advance(dt)
		if m.swing.elapsed>=m.swing.finish:m.swing=null
		elif m.swing.holding():return
	if m.stage=="gate":
		if door>0:
			m.heading=PI
			return
		m.stage="shop"
		var x=1.02+m.slot*.66
		var entry=m.route.back() if m.has("motion") and m.motion.through else m.point
		m.route=[entry,Vector3(m.slot,0,6.15),Vector3(x,0,LOWER),Vector3(x,H,UPPER),Vector3(x,H,-4.28)]
		m.node=1
	var speed=m.speed if m.stage=="street" else 1.65 if m.stage=="stairs" else 2.04
	var next:Vector3=m.route[m.node]
	var nav=m.point
	if m.has("rounding") and m.rounding[0]==m.point:nav=m.rounding[1]
	var path_point=nav.move_toward(next,speed*dt)
	var to=path_point
	var rounding=m.has("motion") and m.stage in ["street","shop"]
	if rounding:
		if m.stage=="street" and m.node==m.route.size()-1:
			m.motion.approach(m,nav,door<=0.)
		to=m.motion.corner(m,path_point)
	# Leave space for the arms on a second grab. Do not walk the chest
	# through a defender still standing in the lane during recovery.
	if m.stage in ["stairs","landing","shop"]:
		for man in team:
			if man.hp<=0. or absf(man.point.y-to.y)>=.6:continue
			var range2=to.distance_squared_to(man.point)
			if range2<.58*.58 and range2<m.point.distance_squared_to(man.point):
				to=m.point
				break
	# Keep a queue on the stairs and stop a crowd piling into one door slot.
	for other in hostiles:
		if other==m or other.hp<=0:continue
		var gap=to.distance_to(other.point)
		if gap<.50 and gap+.0001<m.point.distance_to(other.point) and other.id<m.id:
			if m.stage==other.stage or other.stage=="gate":return
	var advanced=not to.is_equal_approx(m.point)
	if rounding and advanced:m.rounding=[to,path_point]
	place(m,to)
	if m.swing==null and m.stage in ["stairs","shop","landing"] and m.cooldown<=.000001:
		for idx in team.size():
			var man=team[idx]
			if man.hp<=0 or m.point.distance_to(man.point)>=Grapple.LIMIT or absf(man.point.y-m.point.y)>=.6:continue
			melee_serial+=1
			m.swing=Grapple.new(melee_serial,m,team,idx)
			m.heading=atan2(m.swing.forward.x,m.swing.forward.z)
			# Keep the original start-to-start cadence, including recovery.
			m.cooldown=Grapple.PERIOD
			break
	if not m.point.is_equal_approx(next) and not (rounding and advanced and path_point.is_equal_approx(next)):return
	m.node+=1
	if m.stage=="street":
		if m.node==m.route.size():m.stage="gate"
	elif m.node==3:m.stage="stairs"
	elif m.node==4:m.stage="landing"
	elif m.node==5:
		m.stage="breach"
		breaches+=1
		notify("感染者冲过平台  ·  %d / 3"%breaches)

# Trace from the shoulder through the physical opening, including its sill.
static func visible_from(man,m,endpoint=null)->bool:
	if man.station<0 or man.hp<=0 or m.hp<=0:return false
	var a:Vector3=man.point+Vector3.UP*1.44
	var b:Vector3=m.point+Vector3.UP*1.12 if endpoint==null else endpoint
	if man.station==2:
		if m.stage not in ["stairs","landing"]:return false
		return m.point.z>=man.point.z-.15 and m.point.x>=-.12 and m.point.x<=1.59
	if m.stage not in ["street","gate"]:return false
	var west=man.station==0
	if west and b.x>=WEST or not west and b.z<=SOUTH:return false
	var t=(WEST-a.x)/(b.x-a.x) if west else (SOUTH-a.z)/(b.z-a.z)
	if t<0 or t>1:return false
	var at=a.lerp(b,t)
	var limits=WEST_OPEN if west else SOUTH_OPEN
	var coord=at.z if west else at.x
	if coord<limits.x+.06 or coord>limits.y-.06 or at.y<H+.73:return false
	# The shop canopy is below the south windows.
	if not west and b.z>GATE and a.lerp(b,(GATE-a.z)/(b.z-a.z)).y<2.55:
		var x=a.lerp(b,(GATE-a.z)/(b.z-a.z)).x
		if absf(x)<1.48:return false
	return true

func can_hit(man,m,endpoint=null):
	return visible_from(man,m,endpoint)

# Guns and impacts share a deterministic sight picture. Preview has no
# side effects, eligibility decisions and ammunition stay in _guard.
static func sight_region(who,number,id):
	var seed=hash([who,number,id])
	var region=seed%10
	return ["arm" if region<3 else "leg" if region<6 else "torso","L" if seed&64 else "R"]

func _contact(man,target):
	shot_serial+=1
	var origin=man.point+Vector3.UP*1.44
	var region=sight_region(man.name,man.shots,target.id)
	var part=region[0]
	var side=region[1]
	var lateral=1. if side=="L" else -1.
	var offset=Vector3(.054*lateral,1.16,.06)
	if part=="arm":offset=Vector3(.265*lateral,1.22,.09)
	if part=="leg":offset=Vector3(.107*lateral,.61,.03)
	var aim=target.point+offset.rotated(Vector3.UP,target.heading)
	if not can_hit(man,target,aim):
		aim=target.point+Vector3.UP*1.12
		part="torso"
	var shot={"type":"shot","serial":shot_serial,"time":time,"from":man.pos,"from_elevation":man.point.y,
		"shooter_id":man.name,"target_id":target.id,"target_kind":target.kind,"stage":target.stage,
		"origin":origin,"to":aim,"direction":origin.direction_to(aim),"part":part,"side":side,
		"damage":minf(target.hp,36.),"fatal":target.hp<=36.,"vertex":-1}
	shot_landed.emit(shot,man,target)
	events.append(shot)

func priority_score(man,m):
	return m.point.distance_squared_to(Vector3(0,0,GATE) if man.station!=2 else Vector3(.8,H,UPPER))

func _guard(man,dt):
	man.attack_flash=maxf(0.,man.attack_flash-dt)
	man.cooldown=maxf(0.,man.cooldown-dt)
	if man.hp<=0:
		man.task="倒下"
		return
	if man.reload>0:
		man.reload=maxf(0.,man.reload-dt)
		if man.reload==0:man.ammo=18
		else:return
	if man.station<0:return
	var target=null
	var best=INF
	var blocked=false
	for m in hostiles:
		if not can_hit(man,m):
			if m.hp>0 and m.stage in ["gate","street"] and man.station==(0 if m.point.x<WEST else 1):blocked=true
			continue
		var score=priority_score(man,m)
		if score<best:
			best=score
			target=m
	man.task="临窗警戒" if man.station<2 else "守住平台"
	man.target=-1
	if target==null:
		if blocked:man.task="射界外"
		man.pitch=0.
		man.heading=-PI/2 if man.station==0 else 0.
		return
	man.target=target.id
	man.task="交战"
	var delta:Vector3=target.point-man.point+Vector3.DOWN*.32
	man.heading=atan2(delta.x,delta.z)
	man.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	if man.cooldown>0:return
	man.cooldown=(.46 if man==team[3] else 1.36)*(1.6 if man.station==2 else 1.)
	man.ammo-=1
	man.shots+=1
	man.attack_flash=.11
	_contact(man,target)
	target.hp=maxf(0.,target.hp-36.)
	if target.hp==0:
		stopped+=1
		if target.swing!=null:target.swing.resolve(self,target,true)
	if man.ammo==0:man.reload=1.65

func _resolve_swing(m):
	m.swing.resolve(self,m)

func _door_damage(_before):pass

func _land_blows():
	var accepted=[]
	for m in hostiles:
		if not m.has("ram") or door<=0.:continue
		if m.ram.resolve(m):accepted.append(m)
	if accepted.is_empty():return
	# Simultaneous palms see the same intact support. Spend durability
	# once per accepted hand and remove the broken barrier only once.
	var old=door
	for m in accepted:
		var ram=m.ram
		var hit={"id":m.id,"tick":facade.tick,"point":ram.point,"board":ram.board,"hand":ram.side,"sample":ram.sample,"gap":ram.gap,"kind":m.kind}
		facade.loads.append(hit)
		door_hits.append(hit)
		if door_hits.size()>128:door_hits.pop_front()
		m.cooldown=.9
		door=maxf(0.,door-6.)
		door_jolt=.21
		_door_damage(old)
		old=door
		if ram.board>=0 and door<=ram.board*33:facade.reveal[ram.board]=facade.tick+10
	facade.rebuild()
	door_loaded.emit()
	if door<=0.:notify("店门被破坏  ·  来敌进入一楼",3.)

func tick(dt):
	if mode!="running":return
	time+=dt
	notice_left=maxf(0.,notice_left-dt)
	door_jolt=maxf(0.,door_jolt-dt)
	while cursor<schedule.size() and schedule[cursor][0]<=time:
		spawn(schedule[cursor][1],cursor)
		cursor+=1
	for man in team:
		if man.has("reaction"):
			man.reaction.age+=dt
			if man.reaction.age>=.48:man.erase("reaction")
	_support(dt)
	facade.begin(time)
	for m in hostiles:
		if m.hp<=0.:continue
		_enemy(m,dt)
		facade.advance(m,door)
	opponents_advanced.emit(dt)
	_land_blows()
	for m in hostiles:
		if m.swing!=null and m.swing.due():_resolve_swing(m)
	for man in team:_guard(man,dt)
	for i in range(hostiles.size()-1,-1,-1):
		if hostiles[i].hp<=0 or hostiles[i].stage=="breach":hostiles.remove_at(i)
	if breaches>=3 or team.all(func(m):return m.hp<=0):mode="lost"
	elif time>=DURATION-.00001:
		time=DURATION
		mode="won"

func counts():
	var result=[0,0,0]
	for m in hostiles:
		if m.stage not in ["street","gate"]:result[2]+=1
		elif m.point.x<WEST:result[0]+=1
		else:result[1]+=1
	return result
