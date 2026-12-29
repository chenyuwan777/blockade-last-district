extends RefCounted
## One fixed-clock pair of boots per guard. The same transforms drive the
## metatarsal and heel probes, the skeleton and every visible footprint.
const Tracks=preload("res://hold/night/tracks.gd")
const G=Tracks.Ground
const S=Tracks.S
const Pace=preload("res://hold/night/stair_clock.gd")
var transfer=0.
var transfer_time=0.
var stance=-1
var twist=0.
var chest_turn=0.
var check_stride=0.
var poise=0.
var lateral=0.
var facing_last=0.
var balance=0.
var incline=0.
var stair_mix=0.
var cushion=0.
var effort=0.
var crossing=false
var direction=0.
var brake=0.
var lean=Vector2.ZERO
var lag=Vector2.ZERO
var sling=Vector3.ZERO
var velocity=Vector3.ZERO
var impact=0.

const PAD=[-.142,.133]
const STANCE=.107
# Time between alternate load transfers, in seconds, on open level ground.
const CADENCE={"rush":.300,"walk":.4,"crouch":.4167,"back":.3833,"limp":.448}
var push=false
var coast=Transform3D.IDENTITY
var propulsion=Vector3.ZERO
var flight=0.
var toe_off=.59
var sprinting=false
var rebound=0.
var last_style=""
var shoulder=0.

class Boot:
	var frame=Transform3D.IDENTITY
	var previous=Transform3D.IDENTITY
	var start=Transform3D.IDENTITY
	var target=Transform3D.IDENTITY
	var strike={}
	var loaded=[true,true]
	var planted=true
	var lifts=0
	var contacts=0

var boots=[Boot.new(),Boot.new()]
var sampled_film=-1
var swing=-1
var next=0
var elapsed=0.
var period=0.
var facing=0.
var moving=false
var style="rush"
var phase=0.
var settling=false
var rest_yaw=0.
var last_move=Vector3.ZERO

func place(p:Vector3,yaw:float,side:int)->Transform3D:
	var sign_x=1. if side==0 else -1.
	var on_steps=p.x>-.1 and p.x<1.62 and p.z>S.UPPER-.19 and p.z<S.LOWER+.18 and (p.y<S.H or p.z<S.UPPER+.25)
	if on_steps:yaw=0. if cos(yaw)>0. else PI
	var center=p+Vector3(cos(yaw),0.,-sin(yaw))*(sign_x*STANCE)
	center=G.sole_center(center)
	if not on_steps:yaw+=sign_x*.039
	center.y=maxf(center.y,G.clearance(center,yaw))
	return Transform3D(Basis(Vector3.UP,yaw),center)

func _init(p:Vector3,yaw:float):
	facing=yaw
	facing_last=yaw
	for side in 2:
		var b=boots[side]
		b.frame=place(p,yaw,side)
		b.previous=b.frame
		b.target=b.frame

# Forecast along the commanded polyline, including the common junction on
# a redirect. This never advances the route or claims stair ownership.
func _future(man,d:float):
	if man.get("pivot_left",0)>0:
		var t=1.-float(man.pivot_left)/man.course.pivot_ticks
		return man.course.pivot(minf(1.,t+d/.96))
	var raw=_point_ahead(man,d)
	if man.has("course"):return man.course.sample(raw,man.progress+d)
	return raw

func _point_ahead(man,d:float):
	if man.line!=man.destination:
		var remain=maxf(0.,man.meter-man.turn)
		if d<=remain:return S.along(man.line,man.meter-d)
		return S.along(man.destination,man.turn+d-remain)
	return S.along(man.destination,man.meter+d)

func _level(man,speed,dt):
	var period_goal=.36 if style=="rush" and speed<3. else CADENCE[style]
	if style=="limp":period_goal*=.82 if next==1 else 1.08
	var fast=style=="rush" and speed>3.
	var stride=period_goal*speed
	var support=boots[1-next].frame.origin
	var first=not moving or last_style!=style
	var travel=_future(man,.13)-man.point
	var front=travel.normalized() if travel.length_squared()>.00001 else last_move
	var lag=(man.point-support).dot(front)
	var lead=.394 if fast else minf(.368,stride*.46)
	var ahead=_future(man,stride+lead)
	var direct=ahead-man.point
	var straight=direct.dot(front)>stride*.86
	var full=fast and straight and not first and lag<-.16
	# Reserve a short step after a stop or an abrupt change in direction.
	if not full:
		var room=.432 if not fast else .409
		if first:room=.305 if style=="walk" else .32
		stride=minf(stride,maxf(.25,room-lag))
		if fast or first:lead=minf(lead,.285)
		if first and style=="walk":lead=.226
	if first and fast:stride=maxf(stride,.52)
	var actual=Pace.approach(man,stride,style)
	period=maxf(.084,roundf(actual/dt)*dt)
	var reach=stride-speed*dt if absf(actual-stride/speed)>.001 else speed*(period-dt)
	var goal=_future(man,reach+lead)
	var look=goal-_future(man,reach)
	var yaw=man.heading
	if look.length_squared()>.0001:yaw=atan2(look.x,look.z)+(PI if style=="back" else 0.)
	if style=="back" and man.get("close_watch",0.)>0.:
		yaw=rotate_toward(yaw,man.threat_heading,.68*man.close_watch)
	if goal.is_equal_approx(man.destination.back()):yaw=-PI*.5 if man.goal==0 else 0.
	var last_yaw=atan2(boots[next].frame.basis.z.x,boots[next].frame.basis.z.z)
	var twist_limit=clampf(period*9.8,1.1,2.36)
	yaw=rotate_toward(last_yaw,yaw,twist_limit)
	sprinting=full
	toe_off=clampf((.405-lag)/(period*speed),.50,.64)
	_begin(next,place(goal,yaw,next))

func _plan(man,speed:float,blocked:bool,dt:float):
	sprinting=false
	crossing=false
	var p=man.point
	if man.get("pivot_left",0)>0:
		_replant(man,next)
		return
	var on_stair=p.y>.0001 and p.y<S.H-.0001
	var radius=CADENCE[style]*speed+.54
	var forecast=_future(man,radius)
	var entering=not on_stair and absf(forecast.y-p.y)>.0001
	if not on_stair and not entering:
		if Pace.landing(p):speed=Pace.LANDING[style]
		_level(man,speed,dt)
		return
	direction=signf(forecast.y-p.y)
	if direction==0.:direction=signf(p.z-forecast.z)
	var up=direction>0.
	var edge=Pace.BASE if up else Pace.TOP
	var align=(PI if up else 0.)+(PI if style=="back" else 0.)
	var approach=maxf(0.,radius-forecast.distance_to(edge)) if entering else 0.
	var footing=boots[1-next].frame.origin
	var beat=Pace.interval(style,up)
	var platform=Pace.LANDING[style]
	var span=Vector2(G.RUN,G.RISE).length()
	# Plant on the flat lip before stepping onto the first tread. While
	# someone else owns the flight no shoe is allowed past the lip.
	if not on_stair and (approach>.52 or blocked):
		if approach>1.07:
			var advance=minf(approach-.82,.74 if style=="rush" else .56)
			period=maxf(.12,Pace.approach(man,advance,style))
			var goal=_future(man,advance+.27)
			var look=_future(man,advance).direction_to(goal)
			_begin(next,place(goal,atan2(look.x,look.z)+(PI if style=="back" else 0.),next))
		else:
			period=maxf(.13,Pace.approach(man,maxf(0.,approach-.24),style))
			_begin(next,place(edge+Vector3.BACK*G.DEPTH*direction,align,next))
		return
	crossing=true
	var n=G.stair(footing) if G.on_flight(footing) else (0 if footing.y<1. else S.STEPS+1)
	n+=int(direction)
	var goal
	if n>=1 and n<=S.STEPS:
		goal=Vector3(.412,G.RISE*(n-.5),S.LOWER-G.RUN*(n-.5))
		# The load transfers while the hips cross the previous nosing.
		# Recompute from distance after the double support interval.
		var progress=(S.LOWER-p.z)/G.RUN if on_stair else 0. if up else float(S.STEPS)
		var when=n-(.72 if up else .28)
		period=clampf((when-progress)*direction*beat+approach/platform+dt,.48*beat,1.45*beat)
	else:
		goal=(Pace.TOP if up else Pace.BASE)+Vector3.FORWARD*.245*direction
		var left=p.distance_to(Pace.TOP if up else Pace.BASE)
		period=clampf(left*beat/span+.08,.46*beat,1.3*beat)
	period=maxf(dt,roundf(period/dt)*dt)
	_begin(next,place(goal,align,next))

func _replant(man,side):
	var t=1.-float(man.pivot_left)/man.course.pivot_ticks
	var goal=man.course.pivot(minf(1.,t+.56))
	period=maxf(.15,man.pivot_left/120.)
	var yaw=man.heading
	_begin(side,place(goal,yaw,side))

func _begin(side,target):
	push=false
	swing=side
	next=1-side
	elapsed=0.
	phase=0.
	var b=boots[side]
	b.start=b.frame
	b.target=target
	b.planted=false
	b.lifts+=1
	b.strike={}

func _settle(man):
	# Bring the trailing foot alongside in a second, short step. Never slide
	# the supporting foot or manufacture more contacts while aiming.
	var choice=-1
	var distance=.018
	var aim=rest_yaw
	for side in 2:
		var b=boots[side]
		var goal=place(man.point,aim,side)
		var error=b.frame.origin.distance_to(goal.origin)+.08*b.frame.basis.z.angle_to(goal.basis.z)
		if error>distance:
			distance=error
			choice=side
	if choice>=0:
		period=clampf(distance*.29,.102,.165)
		_begin(choice,place(man.point,aim,choice))

func _swing_frame(b,t:float)->Transform3D:
	var a=b.start.origin
	var z=b.target.origin
	var up=z.y-a.y
	var yaw=lerp_angle(atan2(b.start.basis.z.x,b.start.basis.z.z),atan2(b.target.basis.z.x,b.target.basis.z.z),smoothstep(.02,.966,t) if absf(up)<.07 else smoothstep(.04,.786,t))
	var along=smoothstep(.045,.86,t)
	if sprinting or (b.start.basis.z.y<-.32 and a.y>z.y+.09):
		var q=b.start.interpolate_with(b.target,smoothstep(.01,.972,t))
		# Carry the heel high past the knee, open the shin before impact.
		var angle=lerpf(b.start.basis.get_euler().x,0.,t)+.14*sin(TAU*t)
		q.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,angle)
		q.origin.y=lerpf(a.y,z.y,t)+.146*sin(PI*t)
		q.origin.y=maxf(q.origin.y,G.clearance(q.origin,yaw)+.177*absf(sin(angle)))
		return q
	if a.distance_to(z)>.8 or (period<.17 and a.distance_to(z)>.44):
		var u=minf(1.,t/.96)
		along=lerpf(smoothstep(0.,1.,u),u,.80)
	var rise=along
	if absf(up)>.075:
		# Lead with height on the way up, with horizontal clearance on
		# the way down. Both paths clear the intervening riser.
		along=smoothstep(.285,.945,t) if up>0. else smoothstep(0.,.695,t)
		if a.distance_to(z)>.875 or (up>0. and a.z>S.LOWER+.31) or (up<0. and z.z>S.LOWER+.31):
			var u=clampf((t-.132)/.82 if up>0. else t/.812,0.,1.)
			along=lerpf(smoothstep(0.,1.,u),u,.42)
		rise=smoothstep(0.,.63,t) if up>0. else smoothstep(.28,.972,t)
	var p=a.lerp(z,along)
	var height=.084 if style=="rush" else .031 if style=="limp" else .054
	if absf(up)>.075:height=.074
	var lift=sin(PI*t)
	p.y=lerpf(a.y,z.y,rise)+height*lift*lift
	# Roll off the forefoot, clear both ends, then transfer load from
	# heel to forefoot. Reverse the rocker when walking backwards.
	var roll=(.119 if style!="back" else -.112)*sin(TAU*t)
	var floor_y=G.clearance(p,yaw)
	var clear=smoothstep(.0,.12,t)*(1.-smoothstep(.77,.87,t))
	p.y=maxf(p.y,floor_y+absf(sin(roll))*.15+.006*clear)
	return Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,roll),p)

func _sample(man,b,dt,tracks,pane):
	for k in 2:
		var local=Vector3(0.,0.,PAD[k])
		var p=b.frame*local
		var inside=b.frame*Vector3(0.,0.,PAD[k]+(.05 if k==0 else -.05))
		b.loaded[k]=not G.probe(p,.0012).is_empty() or not G.probe(inside,.0012).is_empty()
	if not pane.stair.chips.is_empty():pane.stair.sweep(b.previous,b.frame,dt,man.id,swing)
	if not pane.chips.is_empty() and ((b.frame.origin.x>1.83 and b.frame.origin.y>=S.H-.01) or (G.on_flight(b.frame.origin) and pane.chips.any(func(c):return c.settled and c.floor=="step"))):
		# Sweep the twelve actual tread bars, clipped at sole height.
		for row in 12:
			var lug=Vector3(0.,0.,G.row_z(row))
			var tip=b.frame*lug
			var previous=b.previous*lug
			if minf(tip.y,previous.y)>G.WOOD_TOP+.007:continue
			pane.kick(tip,(tip-previous)/dt,previous,man.id,swing)
	if phase>.5 and (b.loaded[0] or b.loaded[1]):
		var empty=b.strike.is_empty()
		tracks.touch(man.id,swing,b.frame,style,b.strike)
		if empty and not b.strike.is_empty():b.contacts+=1

func _release(t):
	var b=boots[1-swing]
	if not push:
		coast=b.frame
		propulsion=Vector3(last_move.x,0.,last_move.z).normalized()
		b.planted=false
		b.loaded=[false,false]
		b.strike={}
		push=true
	b.previous=b.frame
	var yaw=atan2(coast.basis.z.x,coast.basis.z.z)
	var angle=.62*t
	b.frame=coast
	b.frame.basis=coast.basis*Basis(Vector3.RIGHT,angle)
	b.frame.origin+=propulsion*(.567*pow(t,1.67))+Vector3.UP*(.25*t)
	b.frame.origin.y=maxf(b.frame.origin.y,G.clearance(b.frame.origin,yaw)+.179*absf(sin(angle)))
	flight=sin(PI*t)
	rebound=.04*flight

# The harness and the torso run on the movement clock. Camera changes
# and extra calls to pose() must not integrate either spring twice.
func _carry(dt):
	var aim=Vector2(.12*incline+.082*brake+.041*impact+.05*check_stride,-balance*.053-.048*lateral)
	lag+=((aim-lean)*211.-lag*22.)*dt
	lean=(lean+lag*dt).limit_length(.2)
	var goal=Vector3(.018*balance-.043*chest_turn,-.032*impact+.017*effort,.052*brake-.012*incline+.029*check_stride)
	velocity+=((goal-sling)*142.-velocity*14.)*dt
	sling=(sling+velocity*dt).limit_length(.064)
	if stair_mix==0. and lean.length_squared()+lag.length_squared()+sling.length_squared()+velocity.length_squared()<.0000001:
		lean=Vector2.ZERO
		lag=Vector2.ZERO
		velocity=Vector3.ZERO
		sling=Vector3.ZERO

func update(man,before:Vector3,dt:float,speed:float,blocked:bool,tracks,pane):
	shoulder=lerpf(shoulder,cos(PI*phase)*(1. if swing==0 else -1.) if moving and swing>=0 else 0.,dt*17.)
	flight=0.
	rebound=move_toward(rebound,0.,dt*.63)
	if tracks.rain!=null and sampled_film!=tracks.rain.film_tick:
		sampled_film=tracks.rain.film_tick
		tracks.standing(man.id,boots)
	var walking=man.point.distance_squared_to(before)>.000001
	var on_stair=man.point.y>.0001 and man.point.y<S.H-.0001
	var weight=0.
	if on_stair:weight=1.
	elif Pace.near_edge(man.point):
		weight=1.-smoothstep(.0,.75,man.point.distance_to(Pace.TOP if man.point.y>1. else Pace.BASE))
	stair_mix=move_toward(stair_mix,weight,dt*6.)
	if on_stair:incline=move_toward(incline,signf(man.point.y-before.y),dt*9.)
	else:incline=move_toward(incline,0.,dt*5.)
	cushion=move_toward(cushion,0.,dt*6.)
	brake=move_toward(brake,0.,dt*5.)
	if not walking and moving:brake=stair_mix
	# The newly grounded foot takes the weight before the old leg lifts.
	var blend=1.-smoothstep(0.,maxf(.001,transfer_time),maxf(0.,transfer-dt))
	var side=1. if stance==0 else -1.
	if transfer>0.:side*=2.*blend-1.
	balance=move_toward(balance,side*stair_mix if walking and stance>=0 else 0.,dt*44.)
	effort=move_toward(effort,sin(PI*phase)*stair_mix if swing>=0 else 0.,dt*11.)
	impact=move_toward(impact,cushion*stair_mix,dt*17.)
	# The outside leg resists the turn. Shift towards the inside foot only
	# once its sole has landed. Anticipation reaches the chest before the hips.
	var steer=0.
	var pivot_left=man.get("pivot_left",0)
	var preparing=0.
	if walking and not on_stair and man.has("course"):
		var forward=_future(man,.52)-man.point
		if forward.length_squared()>.002:
			var bearing=atan2(forward.x,forward.z)+(PI if style=="back" else 0.)
			steer=clampf(angle_difference(man.heading,bearing),-.95,.95)
		if pivot_left>0:steer=signf(angle_difference(facing_last,man.heading))
		preparing=1.-smoothstep(.0,maxf(.35,speed*.34),man.course.total-man.progress)
	elif walking and not on_stair:preparing=0.
	poise=move_toward(poise,preparing if walking else (1. if man.station>=0 else 0.),dt*6.)
	facing_last=man.heading
	twist=move_toward(twist,steer,dt*5.5)
	chest_turn=lerpf(chest_turn,twist,1.-exp(-dt*16.))
	check_stride=move_toward(check_stride,maxf(preparing,absf(steer)),dt*7.)
	var inner=0 if twist>0. else 1
	var support=1. if boots[inner].planted else .44
	lateral=lerpf(lateral,twist*support,1.-exp(-dt*18.))
	_carry(dt)
	if not walking and not moving and not settling and swing<0:return
	style="limp" if man.hp<43 else man.gait
	if walking:
		var travel=before.direction_to(man.point)
		# A reversal can arrive halfway through a descent. Redirect the
		# unloaded boot immediately and leave the other one in world space.
		if pivot_left>0 and pivot_left==man.course.pivot_ticks-1:
			sprinting=false
			transfer=0.
			brake=1.
			_replant(man,swing if swing>=0 else next)
		elif moving and travel.dot(last_move)<-.73 and pivot_left==0:
			sprinting=false
			transfer=0.
			brake=stair_mix
			var turning=swing if swing>=0 else next
			var where=_future(man,.274 if man.point.y>0. and man.point.y<S.H else .48)
			if on_stair:
				next=turning
				_plan(man,speed,blocked,dt)
			else:
				_begin(turning,place(where,man.heading,turning))
				period=.14
		last_move=travel
		facing=man.heading
	if not walking:
		transfer=0.
		crossing=false
		sprinting=false
		if moving:rest_yaw=facing if man.waiting else man.heading
	if not walking and moving and swing>=0:
		var b=boots[swing]
		b.start=b.frame
		b.target=place(man.point,man.heading,swing)
		period=.092
		elapsed=0.
	if walking and transfer>dt*.5:
		transfer=maxf(0.,transfer-dt)
		return
	if swing<0:
		if walking:_plan(man,speed,blocked,dt)
		else:_settle(man)
	moving=walking
	last_style=style
	settling=not walking and swing>=0
	if swing<0:return
	var b=boots[swing]
	b.previous=b.frame
	elapsed+=dt
	phase=minf(elapsed/period,1.)
	b.frame=b.target if phase>=.999999 else _swing_frame(b,phase)
	_sample(man,b,dt,tracks,pane)
	if sprinting and phase>toe_off:_release(clampf((phase-toe_off)/(1.-toe_off),0.,1.))
	if phase>=.999999:
		b.planted=true
		stance=swing
		if crossing and walking:
			cushion=1.
			transfer_time=roundf(Pace.interval(style,direction>0.)*(.16 if style=="rush" else .23)/dt)*dt
			transfer=transfer_time
		swing=-1
