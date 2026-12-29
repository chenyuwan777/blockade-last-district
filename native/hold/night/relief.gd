extends RefCounted
## One crossing at a time through the apartment's common aisle.
## Legs use the same stair ownership, eased corners, boots and clock as assign.
const Pace=preload("res://hold/night/stair_clock.gd")
const SETTLE=12
const TURN_IN=9
var active={}

func contains(id):
	return not active.is_empty() and id in active.ids

func available(g,m):
	return m.hp>0 and not m.moving and m.station>=0 and m.goal==m.station and m.slot>=0 and m.job=="" and not m.interacting and m.id!=g.aid.patient and not m.has("reaction") and m.point.distance_to(g.DEST[m.station][m.slot])<.002

func occupant(g,post,slot):
	for m in g.team:
		if m.hp>0 and m.goal==post and m.slot==slot:return m.id
	return -1

func branch(g,m):
	var path=g.route_for(m.station,m.slot)
	# The upper west seat has to pass behind its neighbour, not cut the
	# corner by the neighbour's right shoulder.
	if m.station==0 and m.slot==0:path.insert(2,Vector3(-4.94,g.H,3.19))
	if m.station==3 or m.station==2 and m.slot==0:
		if occupant(g,2,1)>=0:
			path.insert(2,Vector3(-.74,g.H,-4.29))
			path.insert(3,Vector3(.60,g.H,-4.29))
			path[4]=Vector3(.60,g.H,-3.49)
	return path

func paths(g,a,b):
	if a.station==b.station:
		var off=[Vector3.RIGHT,Vector3.FORWARD,Vector3.FORWARD,Vector3.FORWARD][a.station]
		if a.station==0:
			# Keep the sidestep south of the sofa arm. The return leg
			# follows the gap behind the other guard's shoulder.
			var turn=Vector3(-4.94,g.H,3.19)
			var space=Vector3(-4.72,g.H,4.2)
			var exit=[a.point,turn,space] if a.slot==0 else [a.point,space]
			var enter=[space,turn,b.point] if b.slot==0 else [space,b.point]
			return [exit,[b.point,a.point],enter]
		var side=a.point+off*1.09
		return [[a.point,side],[b.point,a.point],[side,b.point]]
	# The upper guard always yields first. Nobody waits on a stair tread.
	var near=a.station==2 and b.station==3
	if near and a.slot==1:
		# That seat occupies the only upper approach. Cross at the bottom
		# instead, while the person at the door is still covering it.
		var down=[a.point,Pace.TOP,Pace.BASE,g.route_for(3,b.slot)[5]]
		var refuge=Vector3(1.22,0.,4.08)
		var up=down.duplicate()
		up.reverse()
		return [down+[refuge],[b.point,Pace.LOW_TURN]+up,[refuge,Pace.LOW_TURN,b.point]]
	var left=branch(g,a).slice(int(near))
	var right=branch(g,b).slice(int(near))
	var pocket=left[0]+Vector3.BACK*1.03 if near else g.HUB+Vector3.BACK*1.1
	var back=left.duplicate()
	back.reverse()
	var across=right.duplicate()
	across.reverse()
	return [back+[pocket],across+left.slice(1),[pocket]+right]

func clear_of(path,point,radius):
	for i in range(1,path.size()):
		if Geometry3D.get_closest_point_to_segment(point,path[i-1],path[i]).distance_to(point)<radius:return false
	return true

func conflicts(g,m,line):
	return _crosses(g.plan(m,line).points,active.legs)

func _crosses(path,legs):
	for leg in legs:
		for i in range(1,leg.size()):
			for j in range(1,path.size()):
				var points=Geometry3D.get_closest_points_between_segments(leg[i-1],leg[i],path[j-1],path[j])
				if points[0].distance_to(points[1])<.61:return true
	return false

func offer(g,who,other):
	if not g.aid.site.is_empty() or g.finished() or who==other or not active.is_empty() or who<0 or other<0 or who>=g.team.size() or other>=g.team.size():return {}
	var a=g.team[who]
	var b=g.team[other]
	if not available(g,a) or not available(g,b):return {}
	if a.station==3 and b.station!=3:
		a=g.team[other]
		b=g.team[who]
	var legs=paths(g,a,b)
	if not clear_of(legs[0],b.point,.59) or not clear_of(legs[1],legs[0].back(),.65) or not clear_of(legs[2],a.point,.55):return {}
	for m in g.team:
		if m.id in [who,other] or m.hp<=0:continue
		for path in legs:
			if not clear_of(path,m.point,.56):return {}
			if m.moving and not clear_of(path,m.destination.back(),.56):return {}
		if m.moving and (b.station==3 and (m.point.y<g.H or m.destination.back().y<g.H) or _crosses(g.plan(m,m.destination).points,legs)):return {}
	if a.station!=b.station and b.station==3 and g.stair_owner>=0:return {}
	var ticks=[]
	for i in 3:
		var gait=g.style_of(b if i==1 else a)
		ticks.append(ceili(Pace.traverse(legs[i],0.,g.length(legs[i]),gait,INF)[1]*60.-.00001))
	var depart=TURN_IN+ticks[0]+TURN_IN
	var second=depart+ticks[1]+SETTLE
	var first=second+ticks[2]+SETTLE
	return {"ids":[a.id,b.id],"seats":[[a.station,a.slot],[b.station,b.slot]],"hp":[a.hp,b.hp],
		"styles":[g.style_of(a),g.style_of(b)],"legs":legs,"eta":[first,second],"gap":[second-1,first-depart+TURN_IN],
		"who":who,"other":other,"phase":0,"delay":TURN_IN}

func confirm(g,preview):
	var plan=offer(g,preview.who,preview.other)
	if plan.is_empty() or plan.seats!=preview.seats or plan.hp!=preview.hp or plan.styles!=preview.styles or plan.legs!=preview.legs:
		g.notify("换防条件已变 · 请重新选择")
		return false
	active=plan
	for j in 2:
		var m=g.team[plan.ids[j]]
		m.last_post=[m.station,m.slot]
		m.hold_slot=m.slot
		m.relieving=true
		m.goal=plan.seats[1-j][0]
		m.slot=plan.seats[1-j][1]
		m.stopping=false
		m.arrived_now=false
	var a=g.team[plan.ids[0]]
	a.station=-1
	a.target=-1
	a.task="收枪让位"
	g.history.append([g.time,plan.who,plan.other,"relief"])
	g.notify("%s 先让位 · %s 掩护"%[a.name,g.team[plan.ids[1]].name])
	return true

func start(g,m,line):
	m.line=line
	m.destination=line
	m.meter=0.
	m.turn=0.
	m.station=-1
	m.target=-1
	m.moving=true
	m.waiting=false
	m.erase("hold_slot")
	g.set_course(m,{"points":line,"pivot":0})

func anchor(g,m):
	# Restore the root-relative position required by ordinary orders. Never
	# replace the visual root with the nearest navigation sample.
	var dist=INF
	var line=[]
	var meter=0.
	for post in 4:
		for slot in 2:
			var path=g.route_for(post,slot)
			var at=0.
			for j in range(1,path.size()):
				var q=Geometry3D.get_closest_point_to_segment(m.point,path[j-1],path[j])
				var d=m.point.distance_to(q)
				if d<dist:
					dist=d
					line=path
					meter=at+path[j-1].distance_to(q)
					if d>.001:
						line=path.slice(0,j)
						if q.distance_to(line.back())>.001:line.append(q)
						line.append(m.point)
						meter=g.length(line)
				at+=path[j-1].distance_to(path[j])
	m.line=line
	m.destination=line
	m.turn=meter
	m.meter=meter

func release_stop(g,m):
	if m.get("sidestep",0)==2:anchor(g,m)
	m.erase("sidestep")

# A cancelled crossing can strand a guard in a doorway or on the last
# tread. Walk to the recess, without claiming a post or granting fire.
func step_aside(g,m):
	if m.hp<=0 or m.station>=0 or m.job!="":return
	if m.moving:
		m.sidestep=1
		return
	var at=m.point
	var path=[at]
	if at.distance_to(Pace.BASE)<.02:
		path.append(Vector3(1.18,0.,3.15))
	elif at.distance_to(Pace.TOP)<.02:
		var exit_x=.92 if occupant(g,2,1)>=0 else .36
		path.append(Vector3(exit_x,g.H,-3.4))
		path.append(Vector3(exit_x,g.H,-4.21))
	elif at.y>=g.H-.001 and absf(at.z-g.HUB.z)<.35 and at.x> -4.7 and at.x<2.7:
		var x=at.x
		for wall in [-1.65,1.91]:
			if absf(x-wall)<.48:x=wall+(.52 if x>wall else -.52)
		path.append(Vector3(x,g.H,5.03))
	elif at.y<.001 and at.z>2.8 and at.z<5.48 and absf(at.x)<.6:
		path.append(Vector3(1.13,0.,at.z))
	if path.size()==1:return
	for other in g.team:
		if other.id==m.id or clear_of(path,other.point,.66):continue
		# Do not crowd a partner already waiting in the same recess.
		if at.y>=g.H-.001 and absf(at.z-g.HUB.z)<.35 and absf(at.x-g.HUB.x)<.86:
			var alternate=[at,Vector3(.18,g.H,4.98)]
			if g.team.all(func(x):return x.id==m.id or clear_of(alternate,x.point,.66)):path=alternate
			else:return
		else:return
	start(g,m,path)
	m.sidestep=2
	m.stopping=true
	m.task="让出通道"

func settle(g,m):
	if m.moving or not m.has("sidestep"):return
	var leaving=m.sidestep==1
	release_stop(g,m)
	if leaving:step_aside(g,m)
	else:m.task="靠边待命"

func interrupt(g,id,reason):
	if not contains(id):return
	var old=active
	active={}
	for j in 2:
		var m=g.team[old.ids[j]]
		m.slot=-1
		m.erase("relieving")
		m.goal=old.seats[j][0]
		m.erase("hold_slot")
		m.station=-1
		m.target=-1
		m.moving=false
		m.waiting=false
		m.erase("course")
		m.pivot_left=0
		anchor(g,m)
	for uid in old.ids:
		var m=g.team[uid]
		if m.hp<=0:
			if g.stair_owner==uid:g.stair_owner=-1
			continue
		if g.stair_owner==uid:m.moving=true
		g.halt(uid)
		if uid!=id or reason not in ["改令","前往救护"]:step_aside(g,m)
	g.notify("%s%s · 换防中止，另一人就近待命"%[g.team[id].name,reason])

func check(g):
	if active.is_empty():return
	for j in 2:
		var m=g.team[active.ids[j]]
		if m.hp<active.hp[j]:
			interrupt(g,m.id,"倒下" if m.hp<=0 else "受伤")
			return

func before(g,dt):
	check(g)
	for m in g.team:
		var carry=(contains(m.id) or m.has("sidestep")) and m.station<0
		var amount=1. if carry else 0.
		if contains(m.id) and carry and active.phase in [3,5] and m.id==active.ids[int(active.phase==3)]:
			amount=float(active.delay)/SETTLE
		if carry or m.get("carry",0.)>0.:m.carry=move_toward(m.get("carry",0.),amount,dt*7.)
	if active.is_empty() or active.delay>0:return
	var j=active.phase
	if j not in [0,2,4]:return
	var m=g.team[active.ids[int(j==2)]]
	if not m.moving:start(g,m,active.legs[j>>1])

func after(g):
	if active.is_empty():return
	var a=g.team[active.ids[0]]
	var b=g.team[active.ids[1]]
	var m=b if active.phase in [2,3] else a
	if active.delay>0:
		if active.phase in [3,5]:
			m.heading=rotate_toward(m.heading,-PI*.5 if m.goal==0 else 0.,6.4/60.)
		active.delay-=1
		if active.delay>0 or active.phase==0:return
		if active.phase==1:
			active.phase=2
			return
		m.station=m.goal
		m.task="驻防"
		m.carry=0.
		if active.phase==5:
			a.erase("relieving")
			b.erase("relieving")
			g.notify("%s、%s 换防到位"%[a.name,b.name])
			active={}
		else:active.phase=4
		return
	if m.moving:return
	m.station=-1
	m.arrived_now=false
	m.target=-1
	active.phase+=1
	if active.phase==1:
		m.task="侧身让行"
		b.station=-1
		b.target=-1
		b.task="收枪接防"
		active.delay=TURN_IN
	else:
		m.line=g.route_for(m.goal,m.slot)
		m.destination=m.line
		m.meter=g.length(m.line)
		m.turn=m.meter
		m.task="举枪就位"
		active.delay=SETTLE
