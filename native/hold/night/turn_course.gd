extends RefCounted
## Round a corner in the horizontal plane without borrowing time from the
## next riser. The command's original station coordinate stays monotonic.
const Pace=preload("res://hold/night/stair_clock.gd")
var bends=[]
var total=0.
var lead=0.
var tail=0.
var start:Vector3
var finish:Vector3
var offset:Vector3
var incoming:Vector3
var outgoing:Vector3
var redirect=false
var pivot_ticks=0
var pivot_run=Vector3.ZERO
var pivot_out=Vector3.ZERO

static func pivot_for(man,path):
	if (not man.moving and not man.get("arrived_now",false)) or not man.has("travel_dir") or path.size()<2:return 0
	if absf(man.travel_dir.y)>.01 or absf(path[1].y-path[0].y)>.001:return 0
	if man.point.y>0. and man.point.y<Pace.S.H:return 0
	if Pace.near_edge(man.point) or man.waiting or man.get("stride_speed",0.)<.24:return 0
	if path[0].direction_to(path[1]).dot(man.travel_dir)>-.72:return 0
	return 18 if man.gait=="rush" and man.hp>=43 else 14

func pivot(t):
	var x=sin(PI*t)
	return start+offset+pivot_run*x+pivot_out*(x*x*cos(PI*t))


func _init(points,style,actual,velocity,ticks,speed):
	start=points.front()
	finish=points.back()
	offset=actual-start
	var path=[start]
	for p in points:
		if p.distance_to(path.back())>.00001:path.append(p)
	if path.size()<2:return
	var first=path[1]
	var last=path[-2]
	incoming=start.direction_to(first)
	outgoing=last.direction_to(finish)
	redirect=ticks>0
	pivot_ticks=ticks
	if ticks>0:
		pivot_run=velocity*minf(.31,speed*ticks/(60.*PI))
		pivot_out=Vector3.UP.cross(velocity)*minf(.165,pivot_run.length()*.54)
	if absf(incoming.y)<.001:
		lead=minf(first.distance_to(start)*.43,Pace.pace(start,first,style)*.215)
	if absf(outgoing.y)<.001:
		tail=minf(last.distance_to(finish)*.43,Pace.pace(last,finish,style)*.26)
	for i in range(1,path.size()):
		var a=path[i-1]
		var b=path[i]
		total+=a.distance_to(b)
		if i+1==path.size():break
		var c=path[i+1]
		if absf(a.y-b.y)>.0001 or absf(c.y-b.y)>.0001:continue
		var v=Pace.pace(a,b,style)
		var w=Pace.pace(b,c,style)
		var axis=a.direction_to(b)
		var after=b.direction_to(c)
		var strength=clampf(1.-axis.dot(after),0.,1.)
		if strength<.002 and is_equal_approx(v,w):continue
		# Equal transit times on either side also smooth the transition
		# from the slower landing to the level corridor.
		var window=minf(.26,minf(.48*a.distance_to(b)/v,.48*b.distance_to(c)/w))
		if window<.002:continue
		bends.append([total,v*window,w*window,b-axis*v*window,b,b+after*w*window,strength])

func sample(raw:Vector3,at:float)->Vector3:
	if at>=total-.00001:return finish
	if at<lead:
		var t=clampf(at/lead,0.,1.)
		var eased=t-(.32 if redirect else .55)*t*(1.-t)*(1.-t)
		return start+offset*(1.-smoothstep(0.,1.,t))+incoming*lead*eased
	if at>total-tail:
		var t=(total-at)/tail
		return finish-outgoing*tail*(t-.75*t*(1.-t)*(1.-t))
	for bend in bends:
		var d=at-bend[0]
		if d< -bend[1] or d>bend[2]:continue
		var t=.5+.5*d/(bend[1] if d<0. else bend[2])
		# A small extra compression around the apex, unit tangent at
		# both ends. The boot forecast reads exactly the same arc.
		t+=2.2*bend[6]*t*t*(1.-t)*(1.-t)*(.5-t)
		return bend[3].lerp(bend[4],t).lerp(bend[4].lerp(bend[5],t),t)
	return raw
