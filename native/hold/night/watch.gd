extends "res://hold/defense.gd"
const Pane=preload("res://hold/night/pane.gd")
const Footwork=preload("res://hold/night/footwork.gd")
const Tracks=preload("res://hold/night/tracks.gd")
const DEST=[
	[Vector3(-5.54,H,2.93),Vector3(-5.54,H,4.02)],
	[Vector3(4.055,H,5.54),Vector3(2.93,H,5.54)],
	[Vector3(1.18,H,-3.29),Vector3(.087,H,-3.37)],
	[Vector3(-.364,0,7.07),Vector3(.375,0,7.07)]]
const TURN=Vector3(-.84,H,-3.39)
const LAND=Vector3(.412,H,-3.39)
const TIMED=[[17.,Vector2(4.055,1.184)],[24.,Vector2(4.055,1.184)],[61.,Vector2(5.054,1.922)]]
var pane=Pane.new()
const GateBrace=preload("res://hold/night/gate_brace.gd")
var brace=GateBrace.new()
const WindowPanel=preload("res://hold/night/window_panel.gd")
var panel=WindowPanel.new()
const Rain=preload("res://hold/night/window_rain.gd")
var rain=Rain.new()
var tracks=Tracks.new()
var rehearsal=false
var impacts=0
var history=[]
var power=true
var finished_work=0
var gate_impacts=0
var stair_owner=-1
var aid=preload("res://hold/night/field_aid.gd").new()
var gate_drill=false
var stair_guests=0
var next_impact=0.
var selected=3
var return_post=0
# Compatibility for the selected guard. There is no squad gait.
var gait:
	get:return team[selected].gait
	set(value):team[selected].gait=value
const Course=preload("res://hold/night/turn_course.gd")
const Pace=preload("res://hold/night/stair_clock.gd")
const STYLES={"rush":"跑步","walk":"慢行","back":"倒退","crouch":"蹲行","limp":"跛行"}
var door_worker=-1
var board_worker=-1
var relief=preload("res://hold/night/relief.gd").new()
var edits=preload("res://hold/night/order_history.gd").new()

func toggle():
	edits.clear()
	super.toggle()

func _init():
	super()
	tracks.rain=rain
	for idx in 4:
		var man=team[idx]
		var post=idx if idx<3 else 0
		var slot=0 if idx!=3 else 1
		var route=route_for(post,slot)
		man.merge({"id":idx,"sector":0,"goal":post,"slot":slot,"line":route,"destination":route,
			"meter":length(route),"turn":length(route),"job":"","elapsed":0.,"flinch":0.,
			"interacting":false,"moving":false,"waiting":false,"gait":"rush"})
		place(man,route.back())
		man.heading=-PI/2 if post==0 else 0.
		man.feet=Footwork.new(man.point,man.heading)
		if post==1:man.task="玻璃遮挡"

func setup_drill(enabled):
	rehearsal=enabled
	if enabled:
		# Test schedule only. Normal play reacts to contact with the street wave.
		schedule.clear()
		for wave in [[3.,0,3],[24.,1,1],[32.,0,1],[45.,1,2],[58.,0,2],[75.,1,2]]:
			for j in wave[2]:schedule.append([wave[0]+j*.89,wave[1]])
		schedule.sort_custom(func(a,b):return a[0]<b[0])
		door=100.
	notify("演练 · 南窗第 17 秒受击 · J 游荡者 · K 奔跑者" if enabled else "点选队员后派往防位 · 按住 O 观察",4.)

static func route_for(post,slot):
	var goal=DEST[post][slot]
	match post:
		0:return [HUB,Vector3(-4.907,H,4.32),goal]
		1:return [HUB,Vector3(2.93,H,4.32),Vector3(goal.x,H,4.51),goal] if slot==0 else [HUB,Vector3(2.93,H,4.32),goal]
		2:return [HUB,TURN,LAND,goal] if slot==0 else [HUB,TURN,goal]
		_:return [HUB,TURN,LAND,Pace.TOP,Pace.BASE,Pace.BASE.move_toward(Pace.LOW_TURN,Pace.RUNOUT),Pace.LOW_TURN,goal]

static func length(line):
	var result=0.
	for i in range(1,line.size()):result+=line[i].distance_to(line[i-1])
	return result

static func common(a,b):
	var d=0.
	for k in range(1,mini(a.size(),b.size())):
		if a[k]!=b[k]:break
		d+=a[k-1].distance_to(a[k])
	return d

func free_slot(idx,post):
	var man=team[idx]
	if man.goal==post and seat_open(idx,post,man.slot):return man.slot
	for slot in ([1,0] if post==1 and pane.phase<2 else [0,1]):
		if seat_open(idx,post,slot):return slot
	return -1

func style_of(man):
	return "limp" if man.hp<43 else man.gait

func plan(man,line):
	var turn=minf(man.meter,common(man.line,line))
	var points=[along(man.line,man.meter)]
	# Include the turn on the old branch, including a mid-flight recall.
	var lengths_on_old=[0.]
	for i in range(1,man.line.size()):
		lengths_on_old.append(lengths_on_old.back()+man.line[i].distance_to(man.line[i-1]))
	for j in range(man.line.size()-1,-1,-1):
		if lengths_on_old[j]>turn and lengths_on_old[j]<man.meter:points.append(man.line[j])
	if man.meter>turn:points.append(along(man.line,turn))
	var meter=0.
	for i in range(1,line.size()):
		meter+=line[i].distance_to(line[i-1])
		if meter>turn+.00001:points.append(line[i])
	var style=style_of(man)
	var seconds=0.
	var meters=0.
	var stairs=false
	var approach=0.
	for j in range(1,points.size()):
		var d=points[j-1].distance_to(points[j])
		var on_steps=absf(points[j].y-points[j-1].y)>.0001
		if on_steps and not stairs:approach=seconds
		meters+=d
		seconds+=d/Pace.pace(points[j-1],points[j],style)
		stairs=stairs or on_steps
	var pivot=Course.pivot_for(man,points)
	seconds+=pivot/60.
	approach+=pivot/60.
	var wait=""
	var delay=0.
	if stairs and stair_owner not in [-1,man.id]:
		var owner=team[stair_owner]
		var remaining=owner.point.y/H
		if owner.destination.back().y>0.:remaining=1.-remaining
		delay=maxf(0.,remaining*STEPS*Pace.interval(style_of(owner),owner.destination.back().y>0.)-approach)
		wait="等%s让行 %.1f–%.1f 秒"%[owner.name,seconds,seconds+delay+.04]
	return {"pivot":pivot,"turn":turn,"points":points,"meters":meters,"seconds":seconds,"wait":wait,"delay":delay,"line":line}

func set_course(man,path):
	man.course=Course.new(path.points,style_of(man),man.point,man.get("travel_dir",Vector3.ZERO),path.pivot,man.get("stride_speed",0.))
	man.pivot_left=path.pivot
	man.progress=0.

func eta(route):
	return route.wait if route.wait!="" else "%.1f 秒"%route.seconds

func seat_open(idx,post,slot):
	return slot in [0,1] and not team.any(func(m):return m.id!=idx and m.hp>0 and m.goal==post and m.slot==slot)

func forecast(idx,post,requested=-1):
	var slot=free_slot(idx,post) if requested<0 else requested
	if not seat_open(idx,post,slot):return "位置有人 · 点按查看换防顺序与空窗"
	var man=team[idx]
	var path=plan(man,route_for(post,slot))
	var view=["西巷 · 墙脚盲区","左位可看街口" if slot==1 else ("右扇被板挡住" if pane.boarded else "右扇玻璃遮挡" if pane.phase<2 else "右扇有缺口"),"守住平台","入口驻守"][post]
	return "%s → %s  %.1f 米  %s · %s"%[man.name,POSTS[post],path.meters,eta(path),view]

func available_kits(idx):
	# A valid redirect by the current builder can reuse their own reservation.
	return kits-int(door_worker not in [-1,idx])-int(board_worker not in [-1,idx])

func assign(idx,post,job="",requested=-1):
	if finished() or idx<0 or idx>3 or post<0 or post>3:return false
	var man=team[idx]
	if man.hp<=0:
		notify(man.name+"已倒下")
		return false
	if job in ["gate","panel"] and available_kits(idx)<1:
		notify("材料已预留给另一处施工" if kits>0 else "加固材料用尽")
		return false
	if job=="gate" and (door>=100 or kits<=0 or door_worker not in [-1,idx]):
		notify("门已完好" if door>=100 else "加固材料用尽" if kits<1 else "已有队员在修门")
		return false
	if job=="panel" and (post!=1 or pane.boarded or board_worker not in [-1,idx] or kits<=0):
		notify("已经封板" if pane.boarded else "材料不足或已有队员在封板")
		return false
	var slot=free_slot(idx,post) if requested<0 else requested
	if requested>=0 and not seat_open(idx,post,slot):
		notify("这个位置有人 · 原命令保留")
		return false
	if job=="panel":
		slot=0
		if not seat_open(idx,1,0):
			notify("南窗右侧有人 · 请派右侧队员封板或先调离他")
			return false
	if slot<0:
		notify(POSTS[post]+" 两个位置都有人 · 请先调走一人")
		return false
	if man.goal==post and man.slot==slot and man.job==job and (man.station>=0 or man.moving or job!=""):
		notify(man.name+"已在执行这个命令")
		return true
	if aid.blocked(self,idx,route_for(post,slot)):
		notify("救护通路占用 · 请稍后再派")
		return false
	var custom=[]
	# A valid new order for the patient takes effect after the medic
	# has backed out of the narrow side of the refuge.
	if idx==aid.patient and not aid.site.is_empty() and aid.stage!="escape" and job=="":
		var later=aid.space.route(man.point,DEST[post][slot],aid.space.obstacles(self,idx,aid.medic))
		if later.is_empty():
			notify("回防受阻 · 需先调开队友")
			return false
		aid.stop(self,"改令 · 周岳先让出通道")
		man.resume_post=[post,slot]
		man.goal=post
		man.slot=slot
		man.task="等待周岳让行"
		history.append([time,idx,post,"after_aid"])
		return true
	if man.get("sheltered",false):
		custom=aid.space.route(man.point,DEST[post][slot],aid.space.obstacles(self,idx))
		if custom.is_empty():
			notify("回防受阻 · 先调开通道上的队友")
			return false
	if not relief.active.is_empty() and not relief.contains(idx) and relief.conflicts(self,man,route_for(post,slot)):
		notify("换防通路占用 · 请等队员站稳")
		return false
	relief.interrupt(self,idx,"改令")
	relief.release_stop(self,man)
	if aid.patient>=0 and idx in [aid.patient,aid.medic]:
		aid.stop(self,"改令 · 停止救护",idx==aid.medic)
	if idx==door_worker:
		door_worker=-1
		work=0.
		repair=false
	if idx==board_worker:board_worker=-1
	if job=="gate":
		repair=true
		door_worker=idx
		return_post=man.goal
	if job=="panel":board_worker=idx
	man.erase("resume_post")
	if man.station>=0 and man.slot>=0:man.last_post=[man.station,man.slot]
	man.stopping=false
	man.goal=post
	man.slot=slot
	man.job=job
	man.elapsed=0.
	man.interacting=false
	man.destination=route_for(post,slot)
	var path=plan(man,man.destination)
	man.turn=path.turn
	set_course(man,path)
	man.station=-1
	man.target=-1
	if style_of(man)!="back" or man.get("close_watch",0.)<=0.:man.pitch=0.
	man.moving=true
	if not custom.is_empty():
		aid.space.launch(self,man,custom)
		path.seconds=aid.space.duration(self,man,custom)/60.
		path.wait=""
		if custom.size()==1 and job=="":man.station=post
	man.task="前往"+POSTS[post]
	man.waiting=false
	if post<3:focus=post
	history.append([time,idx,post,job])
	notify(man.name+" → "+POSTS[post]+" · "+eta(path)+(" · 继续后出发" if mode!="running" else ""))
	return true

func halt(idx):
	if relief.contains(idx):
		relief.interrupt(self,idx,"停步")
		return
	var man=team[idx]
	if finished() or man.hp<=0:return
	if aid.patient>=0 and idx in [aid.patient,aid.medic]:
		aid.stop(self,"救护中止",idx==aid.medic)
	relief.release_stop(self,man)
	man.erase("resume_post")
	if man.job=="" and not man.moving and man.station>=0:return
	if idx==door_worker:
		door_worker=-1
		repair=false
		work=0.
	if idx==board_worker:board_worker=-1
	man.job=""
	man.elapsed=0.
	man.interacting=false
	man.waiting=false
	man.station=-1
	man.target=-1
	man.slot=-1
	man.erase("course")
	man.pivot_left=0
	if stair_owner==idx:
		if man.get("sheltered",false):relief.anchor(self,man)
		# Walk out of the shared flight before coming to rest.
		man.destination=route_for(3,0).slice(0,4 if man.point.y>H*.5 else 5)
		man.turn=minf(man.meter,length(man.destination))
		man.stopping=true
		man.task="先让出楼梯"
		if man.has("wound") and not man.get("relieving",false):man.sidestep=1
	else:
		man.moving=false
		man.stopping=false
		man.task="原地待命"
		# A cancelled order may not have moved the guard even one step.
		for post in DEST.size():
			for slot in 2:
				if man.point.distance_to(DEST[post][slot])>.001 or not seat_open(idx,post,slot):continue
				man.goal=post
				man.slot=slot
				man.station=post
				man.destination=man.line
				man.turn=man.meter
				man.task="驻防"
	notify(man.name+" · "+man.task)

func dispatch(post):assign(selected,post)
func reinforce():assign(selected,3,"gate")
func speed(style):
	return Pace.LEVEL.get(style,3.)

func _advance(man,dt):
	var before=man.point
	var style=style_of(man)
	if man.get("pivot_left",0)>0:
		man.pivot_left-=1
		var prior=man.heading
		var t=1.-float(man.pivot_left)/man.course.pivot_ticks
		var turn_point=man.course.pivot(t)
		place(man,turn_point)
		man.travel_dir=before.direction_to(turn_point)
		man.stride_speed=before.distance_to(turn_point)/dt
		var axis=man.course.incoming
		var goal_yaw=atan2(axis.x,axis.z)+(PI if style=="back" else 0.)
		man.heading=rotate_toward(prior,goal_yaw,dt*6.4)
		man.task="收步转向"
		return
	var retreat=man.meter>man.turn and man.line!=man.destination
	var line=man.line if retreat else man.destination
	var goal=man.turn if retreat else length(line)
	var step=Pace.advance(line,man.meter,goal,style,dt)
	var pt=along(line,step)
	var on_stair=pt.y>.0001 and pt.y<H-.0001
	if on_stair and stair_owner not in [-1,man.id]:
		man.task="等待楼梯通行"
		man.waiting=true
		return
	if on_stair:stair_owner=man.id
	elif stair_owner==man.id:stair_owner=-1
	man.waiting=false
	if man.has("course"):
		man.progress+=absf(step-man.meter)
		pt=man.course.sample(pt,man.progress)
	# The exact branch junction can leave a single sub-millimetre
	# remainder. Share that change of speed across the adjacent samples.
	if retreat and step==goal and absf(step-man.meter)<.002 and man.has("course") and not on_stair:
		var inset=minf(dt*speed(style)*.47,man.course.total-man.progress)
		if inset>.0001:pt=man.course.sample(along(man.destination,step+inset),man.progress+inset)
	man.meter=step
	man.line=line
	var prior=man.heading
	place(man,pt)
	if before.distance_to(pt)>.0001:
		man.travel_dir=before.direction_to(pt)
		man.stride_speed=before.distance_to(pt)/dt
		if style=="back":
			man.heading=wrapf(man.heading+PI,-PI,PI)
			if not on_stair and man.get("close_watch",0.)>0.:
				man.heading=rotate_toward(man.heading,man.threat_heading,.83*man.close_watch)
		man.heading=rotate_toward(prior,man.heading,dt*6.4)
	else:man.heading=prior
	if on_stair:
		man.elevation=Tracks.surface(pt)[1]
		man.task="下楼" if man.destination.back().y<.1 else "上楼"
	else:man.task="转移至"+POSTS[man.goal]
	if retreat or step!=goal:return
	man.moving=false
	if man.get("stopping",false):
		man.stopping=false
		man.task="原地待命"
		return
	man.heading=rotate_toward(prior,-PI*.5 if man.goal==0 else 0.,dt*6.4)
	man.station=man.goal if man.job=="" else -1
	man.arrived_now=man.station==3
	man.task="门口警戒" if man.goal==3 else "驻防"

func _work(man,dt):
	var is_gate=man.job=="gate"
	man.interacting=true
	man.station=-1
	man.target=-1
	man.task="修理店门" if is_gate else "封南窗"
	man.heading=0.
	var previous=man.elapsed
	man.elapsed+=dt
	if is_gate:
		man.task=GateBrace.label(man.elapsed)
		if man.elapsed>=GateBrace.WAIT and hostiles.any(func(m):return m.hp>0 and m.stage=="shop" and absf(m.point.z-GATE)<.3):
			man.elapsed=maxf(previous,GateBrace.WAIT)
			man.task="门洞有人 · 等待"
		work=man.elapsed
	else:man.task=WindowPanel.label(man.elapsed)
	if man.elapsed<GateBrace.FINISH:return
	if kits>0:
		kits-=1
		finished_work+=1
		if is_gate:
			door=minf(100.,door+45.)
			brace.secured=true
		else:pane.board()
		history.append([time,man.id,man.goal,"done"])
		notify(man.name+(" · 门已补好" if is_gate else " · 南窗已封板"))
	else:notify("材料用尽 · 停止施工")
	man.job=""
	man.interacting=false
	man.elapsed=0.
	if is_gate:
		door_worker=-1
		repair=false
		work=0.
		if return_post!=3 and free_slot(man.id,return_post)>=0:assign(man.id,return_post)
		else:
			man.task="门口警戒"
			man.station=3
	else:
		board_worker=-1
		man.station=1

# Track an actual stair opponent. The retreat still follows the commanded
# route and clock, with a separate facing for the planted feet and chest.
func _close_watch(man,dt):
	var best=2.35
	var bearing=man.heading
	if man.hp>0. and man.point.y>=H-.02 and man.point.z< -2.57 and man.job=="" and not man.get("receiving",false):
		for foe in hostiles:
			if foe.hp<=0. or foe.stage not in ["stairs","landing"] or absf(foe.point.y-man.point.y)>.96:continue
			var line=foe.point-man.point
			var gap=line.length()
			if gap<best:
				bearing=atan2(line.x,line.z)
				man.threat_pitch=atan2(line.y-.32,Vector2(line.x,line.z).length())
				best=gap
	var previous=man.get("close_watch",0.)
	var active=1.-smoothstep(1.04,2.25,best)
	man.close_watch=move_toward(previous,active,dt*(4.4 if active>previous else 2.6))
	if best<2.35:man.threat_heading=bearing

func _support(dt):
	relief.before(self,dt)
	for man in team:
		man.flinch=maxf(0.,man.flinch-dt)
		if man.hp<=0:
			if stair_owner==man.id:stair_owner=-1
			if door_worker==man.id:
				door_worker=-1
				repair=false
				work=0.
			if board_worker==man.id:board_worker=-1
			man.station=-1
			man.job=""
			man.interacting=false
			continue
		if man.id in [0,1,3]:_close_watch(man,dt)
		if man.get("sheltered",false):
			var low=man.moving and man.job!="shelter" and man.point.distance_to(man.destination.back())>.71
			man.carry=move_toward(man.get("carry",0.),.72 if low else 0.,dt*4.5)
		var before=man.point
		man.arrived_now=false
		if man.moving:_advance(man,dt)
		if man.has("sidestep"):relief.settle(self,man)
		var pace=speed(style_of(man))
		man.feet.update(man,before,dt,pace,stair_owner not in [-1,man.id],tracks,pane)
		if not man.moving and man.job in ["panel","gate"]:_work(man,dt)
	relief.after(self)
	aid.resume(self)
	aid.step(self,dt)

func impact(pos,id,incidence=Vector3.FORWARD):
	var mat=pane.hit(pos,id,true,incidence)
	if mat=="glass":
		for man in team:
			if man.station==1:
				man.flinch=.43
				man.target=-1
		notify("南窗  ·  "+Pane.LABEL[pane.phase],2.7)
	elif mat=="frame":notify("南窗 · 击中窗框")
	elif mat=="open":notify("南窗 · 穿过空洞")
	elif mat=="board":
		panel.struck_at=pane.age
		notify("南窗 · 木板挡住冲击")
	return mat

func _door_damage(integrity):
	if door<integrity:
		gate_impacts+=1
		if door<=94. and integrity>94. and door_worker<0:
			var nearest=INF
			var available=-1
			for man in team:
				if man.hp<=0 or man.job!="" or man.interacting:continue
				var slot=free_slot(man.id,3)
				if slot<0:continue
				var path=plan(man,route_for(3,slot))
				var eta_seconds=path.seconds+path.delay
				if eta_seconds<nearest:
					nearest=eta_seconds
					available=man.id
			if available>=0:notify("店门受损 · %s 到门口约 %.1f 秒 · 选人按 R 加固"%[team[available].name,nearest],4.)

func _enemy(m,dt):
	var before=m.point
	super._enemy(m,dt)
	if not m.has("motion"):m.motion=preload("res://hold/infected_stride.gd").new(m,before)
	var glasses=pane.stair
	var sweep=not glasses.chips.is_empty() and m.stage in ["stairs","landing","shop"]
	var from=m.motion.soles.duplicate() if sweep else []
	m.motion.update(m,before,dt,tracks,pane)
	if sweep:
		for side in 2:glasses.sweep(from[side],m.motion.soles[side],dt,1000+m.id,side)
	# A visible throw from an approaching enemy, never a clock event outside the drill.
	if not rehearsal and m.stage=="street" and m.source==1 and m.point.x<7.5 and m.point.x>3. and not m.has("thrown") and time>=next_impact:
		m.thrown=true
		next_impact=time+4.1
		launch(m.point+Vector3.UP*1.54,Pane.AIM if pane.phase<2 else Vector2(4.94,1.81),"throw"+str(m.id))

var incoming=[]
# Optional stair rehearsal, with the ordinary attack, health and weapon
# clocks. Start below the platform. Never insert an actor on top of a queue.
func practice_stairs(runner):
	if not rehearsal or mode!="running":return
	if hostiles.any(func(m):return m.stage in ["stairs","landing"]):
		notify("楼梯有人 · 等梯段清空再试")
		return
	stair_guests+=1
	var m=spawn(0 if runner else 1,300+stair_guests)
	# Start the rehearsal with the same bare-handed walker as the rail study.
	# Keep the spawn serial, movement and combat lookup independent of the mesh.
	if not runner:m.appearance=(stair_guests-1)%3
	var bottom=Vector3(1.02,0.,LOWER)
	var top=Vector3(1.02,H,UPPER)
	place(m,top.lerp(bottom,6./STEPS))
	m.heading=PI
	m.stage="stairs"
	m.route=[m.point,m.point,bottom,top,Vector3(top.x,H,-4.28)]
	m.node=3
	notify(("奔跑者" if runner else "游荡者")+"接近平台 · Shift+6 看楼梯")

func launch(origin,p,id):
	incoming.append({"from":origin,"point":p,"id":id,"elapsed":0.,"pos":origin})

const SECTORS=["自动","店门方向","东街方向"]
const STREET_SPLIT=3.7

func choose_sector(idx):
	var man=team[idx]
	if man.hp<=0 or man.goal!=1 or man.job!="":
		notify("先选择派往南窗的空闲队员")
		return
	man.sector=(man.sector+1)%3
	notify(man.name+" · 南窗优先 "+SECTORS[man.sector]+" · 无目标时照常警戒")

func priority_score(man,m):
	var score=super.priority_score(man,m)
	var sector=man.get("sector",0)
	if sector==0 or (man.station if man.station>=0 else man.goal)!=1:return score
	var side=1 if m.point.x<=STREET_SPLIT else 2
	# A preference applies only after both LOS and aperture checks. A
	# covered or empty sector always falls back to other visible threats.
	return score if side==sector else score+4096.

func can_hit(man,m,endpoint=null):
	if man.flinch>0 or man.interacting or man.moving:return false
	if man.station==3:
		return m.hp>0 and (m.stage=="shop" or (m.stage=="gate" and door<=0.)) and absf(m.point.x)<1.61
	if not visible_from(man,m,endpoint):return false
	var end=m.point+Vector3.UP*1.12 if endpoint==null else endpoint
	if man.station==1 and pane.ray(man.point+Vector3.UP*1.44,end)!="open":return false
	return true

# Preview only a target already visible through the opening from both
# positions. No reservation, firing or hit test results are changed.
func prepare_sight(man):
	man.sight=0.
	man.shoulder_ready=false
	if relief.contains(man.id) or not man.moving or man.waiting or man.job!="" or man.goal!=1 or man.flinch>0. or man.reload>0.:return
	var dest=man.destination.back()
	var remain=man.point.distance_to(dest)
	if remain>3.65:return
	var at={"station":1,"flinch":0.,"moving":false,"interacting":false,"hp":man.hp,"point":dest}
	var chosen=null
	var best=INF
	for m in hostiles:
		if m.hp<=0. or not can_hit(at,m):continue
		if pane.ray(man.point+Vector3.UP*1.44,m.point+Vector3.UP*1.12)!="open":continue
		var score=priority_score(man,m)
		if score<best:
			chosen=m
			best=score
	if chosen==null:return
	var dir=chosen.point-dest+Vector3.DOWN*.32
	man.shoulder_ready=true
	man.sight=1.-smoothstep(.12,1.6,remain)
	man.sight_pitch=atan2(dir.y,Vector2(dir.x,dir.z).length())

func _guard(man,dt):
	prepare_sight(man)
	if man.get("receiving",false) or man.job=="aid" and man.interacting:return
	if man.flinch>0 and man.hp>0 and not man.moving and not man.interacting:
		man.task="避让碎片"
		man.target=-1
		return
	var prior=man.heading
	super._guard(man,dt)
	# Backing away does not clear the visual target while it remains on
	# the flight. It confers neither a fire target nor a shot while moving.
	if man.moving and man.has("threat_pitch") and man.target<0:
		var follow=man.threat_pitch*man.close_watch if style_of(man)=="back" else 0.
		man.pitch=move_toward(man.pitch,follow,dt*2.4)
	if man.has("course") and man.target<0 and not man.moving and man.station>=0:man.heading=rotate_toward(prior,man.heading,dt*6.4)
	if man.station==3 and man.task in ["临窗警戒","守住平台","射界外"]:man.task="门口警戒"
	if man.station==1 and man.task=="射界外" and man.get("hold_slot",man.slot)==0 and (pane.phase<2 or pane.boarded):man.task="窗扇遮挡"

func _resolve_swing(m):
	super._resolve_swing(m)
	if m.swing.hit:
		var injured=m.swing.victim
		injured.last_hit=m.swing.serial
		# A subsequent blow to the chest cannot move an open shoulder wound.
		if m.swing.part=="shoulder" and not injured.has("wound"):
			injured.wound={"side":m.swing.side,"part":m.swing.part,"serial":m.swing.serial}
	var landing=m.swing.landing
	# A runner still lands when the person steps away. Only the loaded foot
	# leaves a mark, clipped to the tread beneath its toe.
	if not landing.is_empty() and landing.surface in ["step","landing"]:
		var frame=Transform3D(Basis(Vector3.UP,landing.heading),landing.center)
		tracks.touch(1000+m.id,landing.side,frame,"pounce",{})
		tracks.state(1000+m.id).foot=1-landing.side

func tick(dt):
	if mode!="running":return
	# Preserve the 38 s repair demonstration after the 237-tick longer
	# west-window approach. Only the exercise guest moves in the timeline.
	if rehearsal and not gate_drill and time>=36.95:
		# One test runner enters from the awning blind spot. Damage still requires
		# crossing the physical distance and completing each gate attack.
		gate_drill=true
		var runner=spawn(0,982)
		place(runner,Vector3(.52,0,9.55))
		runner.route=[runner.point,Vector3(runner.slot,0,GATE+.57)]
		runner.node=1
	if rehearsal and impacts<TIMED.size() and time>=TIMED[impacts][0]-.56:
		launch(Vector3(4.6,1.6,10.9),TIMED[impacts][1],"drill"+str(impacts))
		impacts+=1
	for item in incoming.duplicate():
		item.elapsed+=dt
		var frac=minf(item.elapsed/.56,1.)
		item.pos=item.from.lerp(Vector3(item.point.x,H+item.point.y,Pane.Z),frac)+Vector3.UP*(2.32*frac*(1.-frac))
		if frac>=1.:
			impact(item.point,item.id,(item.pos-item.from-Vector3.UP*2.32).normalized())
			incoming.erase(item)
	pane.breeze=rain.wind
	pane.tick(dt)
	tracks.tick(dt)
	super.tick(dt)
	aid.after_contact(self)
	relief.check(self)
	brace.update(self,dt)
	panel.update(self,dt)
	# Read the aperture after the work transaction, including the latch tick.
	rain.tick(pane,dt,team)
