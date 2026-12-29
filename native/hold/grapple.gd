extends RefCounted
## One committed swing per opponent. Only the simulation resolves it.
## All clocks are in simulation seconds, including the follow-through.
const DAMAGE=24.
const PERIOD=1.3
const LIMIT=1.
const PAD=.018
var serial
var attacker
var target
var victim
var origin:Vector3
var anchor:Vector3
var forward:Vector3
var arm:String
var side:String
var part:String
var runner:bool
var elapsed=0.
var contact_at:float
var finish:float
var extension=0.
var crouch=0.
var weight=0.
var aim:Vector3
var tip:Vector3
var shoulder:Vector3
var surface:Vector3
var requires_sample=false
var pose_sampled=false
var landing={}
var resolved=false
var hit=false
var reason=""
var result={}

func _init(number,m,team,index):
	serial=number
	attacker=m.id
	target=index
	victim=team[index]
	anchor=victim.point
	origin=m.point
	forward=Vector3(anchor.x-origin.x,0.,anchor.z-origin.z).normalized()
	if forward==Vector3.ZERO:forward=Vector3.BACK.rotated(Vector3.UP,m.heading)
	runner=m.kind=="runner"
	contact_at=(23. if runner else 30.)/60.
	finish=contact_at+(.54 if runner else .41)
	var right=Vector3.RIGHT.rotated(Vector3.UP,victim.heading)
	side="L" if right.dot(-forward)>=0. else "R"
	part="torso" if runner else "shoulder"
	var across=right*(1. if side=="L" else -1.)
	aim=anchor+Vector3.UP*(1.31 if runner else 1.48)+across*(.064 if runner else .253)-forward*(.084 if runner else .018)
	arm="L" if Vector3.UP.cross(forward).dot(aim-origin)>=0. else "R"
	surface=aim
	tip=origin+Vector3.UP*1.13
	shoulder=tip

func advance(dt):
	elapsed+=dt
	var prep=.214 if runner else .137
	var after=elapsed-contact_at
	crouch=smoothstep(0.,prep,elapsed)*(1.-smoothstep(prep,contact_at,elapsed))
	var reach=smoothstep(prep,contact_at,elapsed)
	var hold=.083 if hit else .025
	extension=reach*(1.-smoothstep(hold,finish-contact_at-.058,after))
	weight=smoothstep(0.,.13,elapsed)*(1.-smoothstep(finish-.22,finish,elapsed))
	if not pose_sampled:tip=shoulder.lerp(aim,reach)
	pose_sampled=false

func due():
	return not resolved and elapsed+.000001>=contact_at

func holding():
	return elapsed<finish-.065

func valid_target(team):
	return target<team.size() and is_same(team[target],victim) and victim.hp>0.

func committed():
	var shift=victim.point-anchor
	# Lateral movement across the reach cannot be corrected after launch.
	return shift.length_squared()<.34*.34 and absf(shift.dot(Vector3.UP.cross(forward)))<.24

static func covered(sim,a:Vector3,b:Vector3):
	# Same 18 tread boxes as apartment.gd. Also exclude the slab on each
	# side of the stair opening and the two solid edges of the landing.
	if a.z>sim.LOWER+.05 and b.z>sim.LOWER+.05:return false
	var rise=sim.H/sim.STEPS
	var run=sim.RUN/sim.STEPS
	for j in sim.STEPS:
		var tread=AABB(Vector3(-.099,j*rise,sim.LOWER-(j+1)*run-.001),Vector3(1.718,rise,run+.002))
		if tread.intersects_segment(a,b)!=null:return true
	for block in [Rect2(-6.,-6.,5.901,12.),Rect2(1.619,-6.,4.381,12.),Rect2(-.099,-6.,1.718,6.+sim.UPPER),Rect2(-.099,sim.LOWER,1.718,6.-sim.LOWER)]:
		var slab=AABB(Vector3(block.position.x,sim.H-.18,block.position.y),Vector3(block.size.x,.18,block.size.y))
		if slab.intersects_segment(a,b)!=null:return true
	return false

func adjudicate(sim,m):
	if not valid_target(sim.team):return "target"
	if m.hp<=0. or m.stage not in ["shop","stairs","landing"]:return "interrupted"
	if m.point.distance_to(victim.point)>=LIMIT or absf(m.point.y-victim.point.y)>=.6:return "range"
	if not committed():return "evaded"
	if not pose_sampled:
		if requires_sample:return "miss"
		# Standalone simulations use the committed hand path and body anchor.
		shoulder=m.point+Vector3.UP*1.24
		tip=aim
		surface=aim+victim.point-anchor
	if covered(sim,shoulder,surface):return "blocked"
	if tip.distance_to(surface)>PAD:return "miss"
	return "contact"

func resolve(sim,m,cancel=false):
	if resolved:return
	resolved=true
	reason="interrupted" if cancel else adjudicate(sim,m)
	hit=reason=="contact"
	var damage=minf(DAMAGE,victim.hp) if hit else 0.
	result={"serial":serial,"attacker":attacker,"target":target,"time":sim.time,
		"part":part,"side":side,"kind":m.kind,"hand":arm,"point":surface,"tip":tip,
		"direction":forward,"reason":reason,"damage":damage,"landing":landing}
	if hit:
		victim.hp-=damage
		victim.reaction=result.duplicate()
		victim.reaction.age=0.
	sim.melee_log.append(result)
	if sim.melee_log.size()>32:sim.melee_log.pop_front()
