extends RefCounted
## Hinged inspection glass, open across the outer edge of the stair lane.
## Its polygon cells, event and clock are independent of the south window.
const G=preload("res://hold/night/ground.gd")
const S=G.S
const FACE=Rect2(1.137,3.475,.346,.246)
const Z=-1.595
const THICK=.0036
const LIMIT=30
const LIP=.0024
const HEIGHT=.00046
const MAX_LOG=384
var previous={}
var awaiting={}
var held={}
var event={}
var chips=[]
var age=0.
var tick_id=0
var logbook=[]
var kicks=[]
var active=0
var first_rest=-1
var contacts=0

func inspect(m,skin,now):
	if not event.is_empty() or m.stage!="stairs" or m.hp<=0.:return
	var p=m.point
	if absf(p.z-Z)>.74 or p.x<FACE.position.x-.73:return
	var samples=previous.get(m.id,{}) if now-awaiting.get(m.id,-10.)<.018 else {}
	awaiting[m.id]=now
	var current={}
	var best=1.01
	var vertex=-1
	var impact=Vector3.ZERO
	var velocity=Vector3.ZERO
	skin.pose()
	for i in skin.samples:
		var q=skin.vertex(i)
		if q.x<FACE.position.x-.11 or q.y<FACE.position.y-.14 or q.y>FACE.end.y+.14 or absf(q.z-Z)>.18:continue
		current[i]=q
		if not samples.has(i):continue
		var a:Vector3=samples[i]
		var dz=a.z-q.z
		if dz<.003 or a.z<Z or q.z>Z:continue
		var t=(a.z-Z)/dz
		if t>=best:continue
		var point=a.lerp(q,t)
		if not FACE.has_point(Vector2(point.x,point.y)):continue
		vertex=i
		best=t
		impact=point
		velocity=(q-a)*60.
	previous[m.id]=current
	if vertex<0:return
	event={"time":now,"id":m.id,"kind":m.kind,"bone":skin.label(vertex)[0],"index":vertex,
		"from":samples[vertex],"to":current[vertex],"hit":impact,"direction":velocity,"fraction":best}
	previous.clear()
	awaiting.clear()
	fracture(impact,velocity)

func fracture(hit:Vector3,v:Vector3):
	if not chips.is_empty():return
	var rng=RandomNumberGenerator.new()
	rng.seed=70459
	var cols=[0.,.124,.306,.418,.691,.836,1.]
	var rows=[0.,.142,.417,.551,.777,1.]
	var corners=[]
	for j in 6:
		for i in 7:
			var u=cols[i]+(rng.randf_range(-.037,.037) if i>0 and i<6 else 0.)
			var w=rows[j]+(rng.randf_range(-.038,.038) if j>0 and j<5 else 0.)
			corners.append(FACE.position+Vector2(u,w)*FACE.size)
	for j in 5:
		for i in 6:
			var n=i+j*7
			var poly=PackedVector2Array([corners[n],corners[n+1],corners[n+8],corners[n+7]])
			var center=(poly[0]+poly[1]+poly[2]+poly[3])*.25
			var origin=Vector3(center.x,center.y,Z)
			var radius=0.
			for k in 4:
				poly[k]-=center
				radius=maxf(radius,poly[k].length())
			var big=radius>.046
			var radial=(origin-hit).normalized()
			# A trailing fragment can rebound forwards off the metal return.
			var speed=clampf(-v.z,.52,2.9)
			var impulse=Vector3(rng.randf_range(-2.36,-.14)+.28*radial.x,
				rng.randf_range(-.55,.48)+.32*radial.y,
				rng.randf_range(-1.35,2.91)-.37*speed)
			impulse+=Vector3(clampf(v.x,-1.2,1.2),clampf(v.y,-1.,1.),0.)*.15
			chips.append({"id":chips.size(),"source":origin,"p":origin,"poly":poly,"large":big,"thick":THICK,
				"radius":radius,"v":impulse,"basis":Basis.IDENTITY,"spin":rng.randf_range(-7.,7.),
				"roll":PI*.5,"yaw":0.,"omega":rng.randf_range(-12.,-5.),"rest":false,"level":0,
				"contact":0,"drops":0,"hits":0,"wall":0,"last":-60,"air":0.})
	active=chips.size()

static func tread(z:float)->int:
	return clampi(ceili((S.LOWER+LIP-z)/G.RUN),0,S.STEPS)

static func top(n:int)->float:
	return n*G.RISE

static func nose(n:int)->float:
	return S.LOWER-(n-1)*G.RUN+LIP

static func orientation(c):
	return Basis(Vector3.RIGHT,c.roll)*Basis(Vector3.UP,c.yaw)*Basis(Vector3.RIGHT,-PI*.5)

static func envelope(c):
	var a:Basis=c.basis
	var lo=Vector3.ONE*INF
	var hi=-lo
	for p in c.poly:
		var v=a.x*p.x+a.y*p.y
		lo=lo.min(v)
		hi=hi.max(v)
	var d=a.z.abs()*THICK*.5
	return AABB(lo-d,hi-lo+d*2.)

func note(c,action,level):
	if logbook.size()<MAX_LOG:logbook.append([tick_id,c.id,action,level,c.p,c.v,c.roll])

func seat(c,n):
	# Solve a flat last pose before freezing. Do not slide the mesh through
	# the uphill riser, nor let an overhanging centre balance on a nose.
	c.spin=0.
	c.basis=orientation(c)
	var box=envelope(c)
	var low=nose(n+1) if n<S.STEPS else S.UPPER
	var high=nose(n) if n>0 else S.LOWER+.67
	c.p.y=top(n)+HEIGHT+THICK*.5
	if n>0 and c.p.z>=high-.008:
		c.v.z=maxf(c.v.z,.62)
		return
	var end=clampf(c.p.z,low+.003-box.position.z,high-.004-box.end.z)
	c.p.z=move_toward(c.p.z,end,.0021)
	if absf(c.p.z-end)>.000001:return
	c.p.x=clampf(c.p.x,-.068-box.position.x,1.571-box.end.x)
	# Separate settling plates along the step instead of stacking
	# coplanar polygons. Each neighbour enlarges a forbidden interval.
	var blocked=[]
	for other in chips:
		if not other.rest or other.level!=n:continue
		var dz=c.p.z-other.p.z
		var span=pow(c.radius+other.radius+.002,2.)-dz*dz
		if span>0.:blocked.append(Vector2(other.p.x-sqrt(span),other.p.x+sqrt(span)))
	var left=c.p.x
	var right=left
	for pass_id in blocked.size():
		var changed=false
		for band in blocked:
			if band.x<left and left<band.y:
				left=band.x-.0003
				changed=true
			if band.x<right and right<band.y:
				right=band.y+.0003
				changed=true
		if not changed:break
	if right>left:
		var goal=left if (c.p.x-left<right-c.p.x and left+box.position.x>-.068) or right+box.end.x>1.571 else right
		c.p.x=move_toward(c.p.x,goal,.0038)
		if absf(c.p.x-goal)>.00001:return
	c.v=Vector3.ZERO
	c.rest=true
	c.level=n
	active-=1
	note(c,"rest",n)

func advance(c,dt):
	var box=envelope(c)
	var old=tread(c.p.z+box.position.z)
	c.air+=dt
	c.v.y-=9.81*dt
	c.p+=c.v*dt
	c.roll+=c.omega*dt
	c.yaw+=c.spin*dt
	c.basis=orientation(c)
	box=envelope(c)
	if c.p.x+box.position.x<-.068 or c.p.x+box.end.x>1.571:
		c.p.x=clampf(c.p.x,-.068-box.position.x,1.571-box.end.x)
		c.v.x*=-.39
		c.spin*=-.44
	if c.p.z+box.position.z<S.UPPER:
		c.p.z=S.UPPER+.001-box.position.z
		c.v.z=absf(c.v.z)*.43
	var n=tread(c.p.z+box.position.z)
	var y=c.p.y+box.position.y
	if n>old and y<top(n)+HEIGHT:
		# Hit the exposed vertical face. Stop before the projecting nosing.
		c.p.z=nose(n)+.00042-box.position.z
		c.v.z=absf(c.v.z)*.54+.043
		c.omega*=.43
		c.wall+=1
		note(c,"riser",n)
		n=old
	if n<old and c.contact==old and old>0:
		c.drops+=1
		c.contact=0
		c.omega=clampf(c.v.z*10.,10.,16.)
		c.air=0.
		note(c,"drop",n)
	var d=top(n)+HEIGHT-y
	if d<0.:return
	c.p.y+=d
	if c.contact!=n or c.air>.033:
		c.hits+=1
		contacts+=1
		note(c,"land",n)
	c.contact=n
	c.air=0.
	var impact=maxf(0.,-c.v.y)
	if impact>1.12:
		c.v.y=impact*(.225 if c.large else .17)
		c.v.x*=.73
		c.v.z*=.78
		c.spin*=.63
		c.omega=clampf(c.omega*-.45,-7.,7.)
		return
	c.v.y=0.
	c.v.x=move_toward(c.v.x,0.,dt*3.5)
	c.v.z=move_toward(c.v.z,0.,dt*(2.05 if c.large else 3.25))
	c.spin=move_toward(c.spin,0.,dt*18.)
	c.omega=0.
	# Settle onto the nearer broad face without teleporting the far corner.
	var flip=roundf(c.roll/PI)*PI
	c.roll=move_toward(c.roll,flip,dt*14.)
	c.basis=orientation(c)
	box=envelope(c)
	c.p.y=top(n)+HEIGHT-box.position.y
	if n<S.STEPS:c.p.z=maxf(c.p.z,nose(n+1)+.00045-box.position.z)
	if absf(c.roll-flip)<.00001 and c.v.length()<.065:
		seat(c,n)

func tick(dt):
	if event.is_empty():return
	tick_id+=1
	age+=dt
	if active==0:return
	for c in chips:
		if c.rest:continue
		# Microsteps cap translational travel and the angular arc at an edge.
		var steps=clampi(ceili((c.v.length()+c.radius*(absf(c.omega)+absf(c.spin)))*dt/.012),2,14)
		for j in steps:
			advance(c,dt/steps)
			if c.rest:break
	if active==0 and first_rest<0:first_rest=tick_id

func sweep(a:Transform3D,b:Transform3D,dt,actor,side):
	if chips.is_empty():return
	var owner=actor*2+side
	if held.has(owner):
		for id in held[owner].keys():
			if b.origin.distance_to(chips[id].p)>.24:held[owner].erase(id)
	if b.origin.y<-.04 or b.origin.z<S.UPPER-.21 or b.origin.z>S.LOWER+.29 or b.origin.x<-.21 or b.origin.x>1.75:return
	for c in chips:
		if not c.rest or c.large or tick_id-c.last<12 or (held.has(owner) and held[owner].has(c.id)):continue
		var dist=c.p-b.origin
		if absf(dist.x)>.28 or absf(dist.z)>.34 or absf(dist.y)>.085:continue
		for j in 12:
			var local=Vector3(0.,0.,G.row_z(j))
			var start=a*local
			var end=b*local
			var motion=(end-start)/dt
			if motion.length_squared()<.0009:continue
			var h=top(c.level)
			if minf(start.y,end.y)>h+.0055 or maxf(start.y,end.y)<h-.0015:continue
			var nearest=Geometry3D.get_closest_point_to_segment(c.p,start,end)
			if nearest.y<h-.0015 or nearest.y>h+.0055 or tread(nearest.z)!=c.level:continue
			var shift=c.p-nearest
			var across=clampf(shift.dot(b.basis.x),-.051,.051)
			nearest+=b.basis.x*across
			if nearest.y<h-.0015 or nearest.y>h+.0055 or tread(nearest.z)!=c.level:continue
			var contact=c.basis.inverse()*(nearest-c.p)
			var point=Vector2(contact.x,contact.y)
			if not Geometry2D.is_point_in_polygon(point,c.poly):
				var gap=INF
				for k in 4:
					gap=minf(gap,point.distance_to(Geometry2D.get_closest_point_to_segment(point,c.poly[k],c.poly[(k+1)%4])))
				if gap>.006:continue
			var travel=Vector3(motion.x,0.,motion.z)
			var push=Vector3(c.p.x-nearest.x,0.,c.p.z-nearest.z)
			var slide=travel.limit_length(3.)*.52+push.normalized()*minf(.52,.48*absf(motion.y))
			if slide.length()<.032:continue
			c.v=slide+Vector3.UP*clampf(.16*motion.length(),.12,.62)
			c.omega=clampf(slide.z*9.,-11.,11.)
			c.spin=clampf(push.cross(slide).y*145.,-8.,8.)
			c.last=tick_id
			if not held.has(owner):held[owner]={}
			held[owner][c.id]=true
			c.rest=false
			c.air=0.
			active+=1
			if kicks.size()<MAX_LOG:kicks.append([tick_id,c.id,actor,side,c.level,j,nearest,c.p,motion,c.v])
			note(c,"sweep",c.level)
			break
