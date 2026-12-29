extends RefCounted
## The same sloped path is used by the ETA, the moving root, the queue,
## and the next weight transfer. The level approach ends at the nosing.
const G=preload("res://hold/night/ground.gd")
const S=G.S
const TOP=Vector3(.412,S.H,S.UPPER)
const BASE=Vector3(.412,0.,S.LOWER)
const LOW_TURN=Vector3(.17,0.,5.73)
const APPROACH=.75
const RUNOUT=1.18
const LEVEL={"walk":2.14,"rush":4.42,"crouch":1.47,"back":1.67,"limp":1.38}
# Seconds per tread, stated as 60 Hz intervals for ascending / descending.
const INTERVAL={"walk":[31,29],"rush":[19,18],"crouch":[34,33],"back":[36,35],"limp":[39,38]}
const LANDING={"walk":1.43,"rush":1.94,"crouch":1.21,"back":1.16,"limp":1.02}

static func interval(style,up):
	return INTERVAL[style][0 if up else 1]/60.

static func flight(style,up):
	return Vector2(G.RUN,G.RISE).length()/interval(style,up)

static func near_edge(p):
	if p.y>S.H-.0001:return p.distance_to(TOP)<APPROACH+.0001
	if p.y<.0001:return p.distance_to(BASE)<RUNOUT+.0001
	return false

static func landing(p):
	if near_edge(p):return true
	# One slow pivot between the top step and the corridor.
	return p.y>S.H-.001 and p.z>=S.UPPER-APPROACH-.0001 and p.z<S.UPPER-.57 and p.x>=-.8401 and p.x<1.19 and (p.x>.40 or p.z<S.UPPER-.74)

static func pace(a,b,style):
	if absf(b.y-a.y)>.00001:return flight(style,b.y>a.y)
	if landing(a) and landing(b):return LANDING[style]
	return LEVEL[style]

# Consume a partial time slice on each side of a speed change. Test the
# candidate before claiming the flight so a waiting actor never enters it.
static func advance(line,start,goal,style,dt):
	return traverse(line,start,goal,style,dt)[0]

# Time until an intended footfall on the current branch. Route changes
# at a junction may reverse the direction along the old branch.
static func approach(man,meters,style):
	var old=man.line!=man.destination
	var away=minf(meters,maxf(0.,man.meter-man.turn)) if old else 0.
	var t=traverse(man.line,man.meter,man.meter-away,style,INF)[1] if away>0. else 0.
	if meters<=away:return t
	var pos=man.turn if old else man.meter
	return t+traverse(man.destination,pos,pos+meters-away,style,INF)[1]

static func traverse(line,start,goal,style,dt):
	var distance=0.
	var pos=start
	var reverse=start>goal
	var elapsed=0.
	if reverse:
		for j in range(1,line.size()):distance+=line[j-1].distance_to(line[j])
	for j in range(1,line.size()):
		var i=line.size()-j if reverse else j
		var a=line[i] if reverse else line[i-1]
		var b=line[i-1] if reverse else line[i]
		var sign_dir=-1. if reverse else 1.
		distance+=sign_dir*a.distance_to(b)
		if (distance-pos)*sign_dir<=.0000001:continue
		var stop=move_toward(pos,goal,absf(distance-pos))
		var rate=pace(a,b,style)
		var travel=absf(stop-pos)/rate
		if elapsed+travel>=dt:return [move_toward(pos,stop,rate*(dt-elapsed)),dt]
		elapsed+=travel
		if stop==goal:return [stop,elapsed]
		pos=stop
	return [goal,elapsed+absf(goal-pos)/LEVEL[style]]
