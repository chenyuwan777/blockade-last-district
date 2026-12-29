extends RefCounted
## Coordinates in the dining room relative to the finished floor.
const X0=3.70
const X1=5.30
const Y0=.84
const Y1=2.40
const Z=5.97
const H=3.24
const AIM=Vector2(4.055,1.193)
const TABLE=Rect2(3.17,1.935,1.56,1.05)
const SILL=Rect2(2.03,5.793,3.34,.414)
const BOARD=Rect2(3.65,1.002,1.70,.35)
const CLEAR=Rect2(X0,Y0,X1-X0,Y1-Y0)
const CASING=Rect2(3.647,.79,1.707,1.66)
const LABEL=["完整","初裂","破口","脱落"]
var phase=0
var boarded=false
var point=AIM
var cells=[]
var chips=[]
var marks=[]
var events=[]
var revision=0
var jolted=0.
var age=0.
const INITIAL_SEED=27311
var rng=RandomNumberGenerator.new()
var processed={}
const Dining=preload("res://hold/night/dining_surface.gd")
const Ground=preload("res://hold/night/ground.gd")
const WOOD_TOP=H+.009
static var steps:TriangleMesh

static func stair_hit(a:Vector3,b:Vector3):
	if minf(a.x,b.x)>1.62 or maxf(a.x,b.x)<-.1 or minf(a.z,b.z)>Ground.S.LOWER+.005 or maxf(a.z,b.z)<Ground.S.UPPER-.005 or minf(a.y,b.y)>H+.001:return {}
	if steps==null:
		var f=Dining.Solids.new()
		Dining.Rooms.treads(f,Ground.S)
		var soup=PackedVector3Array()
		var faces=Dining.Solids.shape("box").get_faces()
		for group in f.parts.values():
			for item in group.instances:
				soup.append_array(item[0]*faces)
		f.free()
		steps=TriangleMesh.new()
		steps.create_from_faces(soup)
	var result=steps.intersect_segment(a,b)
	if result==null or result.is_empty():return {}
	var n:Vector3=result.normal
	if (b-a).dot(n)>0.:n=-n
	return {"p":result.position,"normal":n,"part":"step" if n.y>.95 else "riser"}
const SILL_TOP=H+.7865
const LIMIT=48
var contacts={}
var swept=0
var last_kick={}
var slide_count=0
var stair=preload("res://hold/night/stair_glass.gd").new()
var breeze=Vector2.ZERO


func _init():
	rng.seed=INITIAL_SEED
	_split(AIM)

func _split(center):
	# The same irregular central polygon is subtracted for rendering and for LOS.
	point=center
	cells.clear()
	var corners=[Vector2(X0,Y0),Vector2(X1,Y0),Vector2(X1,Y1),Vector2(X0,Y1)]
	var rim=[]
	var inner=[]
	for j in 4:
		var a=corners[j]
		var b=corners[(j+1)%4]
		for f in [0.,.208,.471,.774]:
			var p=a.lerp(b,f)
			rim.append(p)
			var d=p.distance_to(center)
			inner.append(center.move_toward(p,minf(d*.885,rng.randf_range(.306,.511))))
	for k in rim.size():
		var next=(k+1)%rim.size()
		cells.append({"points":PackedVector2Array([center,inner[k],inner[next]]),"core":true,"id":k})
		cells.append({"points":PackedVector2Array([inner[k],rim[k],rim[next],inner[next]]),"core":false,"id":k})

func kept(c):
	return phase<2 or (phase==2 and not c.core)

func material_at(p:Vector2,include_board=true):
	if include_board and boarded and BOARD.has_point(p):return "board"
	if not CASING.has_point(p):return "open"
	if not CLEAR.has_point(p):return "frame"
	if phase<2:return "glass"
	if phase==3:return "open"
	for c in cells:
		if kept(c) and Geometry2D.is_point_in_polygon(p,c.points):return "glass"
	return "open"

func ray(a:Vector3,b:Vector3):
	if (a.z-Z)*(b.z-Z)>0 or is_equal_approx(a.z,b.z):return "open"
	var p=a.lerp(b,(Z-a.z)/(b.z-a.z))
	return material_at(Vector2(p.x,p.y-H))

func hit(p:Vector2,event_id:String,from_street=true,incidence=Vector3.FORWARD):
	if processed.has(event_id):return "repeat"
	processed[event_id]=true
	var mat=material_at(p)
	if mat=="open":return mat
	revision+=1
	if mat!="board":jolted=.156
	events.append({"time":age,"point":p,"material":mat,"id":event_id,"incoming":from_street,"seed":rng.state})
	if mat!="glass":
		marks.append([p,mat])
		if marks.size()>12:marks.pop_front()
		return mat
	if phase==0:_split(p.clamp(CLEAR.position+Vector2.ONE*.013,CLEAR.end-Vector2.ONE*.013))
	phase+=1
	if phase>=2:
		for c in cells:
			if (phase==2)!=c.core:continue
			var mid=Vector2.ZERO
			for vertex in c.points:mid+=vertex
			mid/=c.points.size()
			_emit(mid,c.id,from_street,c.id%4==0,p,incidence)
			if c.id%2==0:_emit(mid.lerp(c.points[1],.46),c.id+16,from_street,false,p,incidence)
	return mat

static func contour(chip):
	if chip.has("poly"):return chip.poly
	var poly=PackedVector2Array()
	var sides=3+chip.id%3
	for i in sides:
		var angle=TAU*i/sides
		poly.append(Vector2(cos(angle),sin(angle))*(.71+.26*cos(3.*i+chip.id))*chip.radius)
	return poly

func _emit(mid,id,inward,large,impact,incidence):
	if chips.size()>=LIMIT:return
	# Splinters carry more normal impulse than the heavy perimeter pieces.
	# Their origin, radial fan and incoming tangent all come from this hit.
	var radial=(mid-impact).normalized()
	var pressure=1.-.38*smoothstep(.0,1.48,mid.distance_to(impact))
	var speed=rng.randf_range(1.11,3.56)*pressure
	var vy=rng.randf_range(-.35,.88)+.5*radial.y
	var vx=rng.randf_range(-.98,.98)+radial.x*1.4
	if id%8==0:
		speed=rng.randf_range(.09,.21)
		vy*=.23
		vx*=.27
	elif id%4==1 or id%8==6:
		speed=(8.8+rng.randf_range(-1.58,2.48))*pressure
		vx*=.84
		vy+=.49
	var r=rng.randf_range(.042,.074) if large else rng.randf_range(.007,.027)
	var v=Vector3(vx,vy,-speed if inward else speed)
	v.x+=incidence.x*speed*.62
	v.y+=clampf(incidence.y,-.85,.85)*speed*.093
	var c={"p":Vector3(mid.x,mid.y+H,Z-.018 if inward else Z+.018),"v":v,
		"radius":r,"angle":rng.randf_range(-PI,PI),"spin":rng.randf_range(3.,9.),"floor":"","part":"","settled":false,"bounces":0,"large":large,"id":chips.size(),
		"thick":.0045 if large else .0022,"source":mid,"impulse":v,"air":0.}
	c.poly=contour(c)
	chips.append(c)

static func surface(part):
	match part:
		"wood","street","step":return part
		"rail","frame","stone":return "sill"
		"seat","back","chair_leg":return "chair"
		"cabinet":return "cabinet"
		_:return "table"

static func crossing(a,b):
	var hit=Dining.trace(a,b)
	var stair=stair_hit(a,b)
	if not stair.is_empty() and (hit.is_empty() or a.distance_squared_to(stair.p)<a.distance_squared_to(hit.p)):hit=stair
	if b.y>=a.y:return hit
	for plane in [[SILL_TOP,"stone"],[WOOD_TOP,"wood"],[0.,"street"]]:
		var h=plane[0]
		if a.y<h or b.y>h:continue
		var p=a.lerp(b,(a.y-h)/(a.y-b.y))
		if plane[1]=="stone" and not SILL.has_point(Vector2(p.x,p.z)):continue
		if plane[1]=="wood" and (p.z>=Z or Ground.on_flight(p)):continue
		if hit.is_empty() or p.y>hit.p.y:hit={"p":p,"normal":Vector3.UP,"part":plane[1]}
		break
	return hit

static func footprint(c):
	var points=PackedVector3Array([Vector3.ZERO])
	var turn=Basis(Vector3.UP,c.angle)
	var poly=c.get("poly",[])
	for i in poly.size():
		var v=poly[i]
		var w=poly[(i+1)%poly.size()]
		points.append(turn*Vector3(v.x,0.,-v.y))
		points.append(turn*Vector3(v.x+w.x,0.,-v.y-w.y)*.5)
	return points

func _settle(c,hit):
	# Rest on the uppermost point under the footprint. A centre off
	# the edge cannot carry the fragment. Let it continue past the lip.
	var support=hit
	var center={}
	var offsets=footprint(c)
	for i in offsets.size():
		var q=c.p+offsets[i]
		var probe=crossing(q+Vector3.UP*.024,q-Vector3.UP*.025)
		if i==0:center=probe
		if not probe.is_empty() and probe.p.y>support.p.y:support=probe
	if center.is_empty() or support.p.y-center.p.y>.006:
		slide_count+=1
		var slide=Vector3(c.p.x-support.p.x,0,c.p.z-support.p.z)
		if slide.length_squared()<.000001:slide=Vector3.FORWARD
		c.v=c.v.slide(Vector3.UP)*.54+slide.normalized()*.58+Vector3.UP*.39
		return
	c.p.y=support.p.y+c.get("thick",.0045)*.5+.00016
	for other in chips:
		if not other.settled or absf(other.p.y-c.p.y)>.005:continue
		var away=c.p-other.p
		away.y=0.
		if away.length()>=c.radius+other.radius:continue
		if away.is_zero_approx():away=Vector3.FORWARD
		c.v=away.normalized()*.76+Vector3.UP*.34
		return
	c.settled=true
	c.part=support.part
	c.floor=surface(c.part)
	c.v=Vector3.ZERO

# Sweep the part of the boot that actually contacts the floor. The sole
# points away from its direction of travel when backpedalling.
func kick(at:Vector3,velocity:Vector3,previous:Vector3=at,actor=-1,side=-1):
	var travel=Vector3(velocity.x,0.,velocity.z)
	var on_steps=Ground.on_flight(at)
	var y=Ground.surface(at)[1] if on_steps else WOOD_TOP
	if travel.length_squared()<.0064 or absf(at.y-y)>.042:return 0
	var count=0
	var finish=at
	var start=previous
	var edge=y+.007
	if minf(start.y,finish.y)>edge:return 0
	if finish.y>edge:finish=start.lerp(finish,(edge-start.y)/(finish.y-start.y))
	elif start.y>edge:start=finish.lerp(start,(edge-finish.y)/(start.y-finish.y))
	for shard in chips:
		if not shard.settled or shard.large or shard.floor!=("step" if on_steps else "wood"):continue
		if absf(shard.p.x-at.x)>.085+absf(at.x-previous.x) or absf(shard.p.z-at.z)>.085+absf(at.z-previous.z):continue
		var nearest=finish if finish.is_equal_approx(start) else Geometry3D.get_closest_point_to_segment(shard.p,start,finish)
		if (on_steps and absf(shard.p.y-y)>.006) or absf(nearest.y-y)>.008 or shard.p.distance_to(nearest)>.049+shard.radius:continue
		shard.settled=false
		shard.v=travel.limit_length(3.)*.43+Vector3.UP*minf(.4,travel.length()*.23)
		shard.bounces=1
		shard.air=0.
		swept+=1
		last_kick={"actor":actor,"side":side,"at":age,"id":shard.id,"sole":nearest,"center":shard.p,"velocity":velocity}
		count+=1
	return count

func tick(dt):
	stair.tick(dt)
	age+=dt
	jolted=maxf(0.,jolted-dt)
	for shard in chips:
		if shard.settled:continue
		var c=shard
		c.air=c.get("air",0.)+dt
		var half=c.get("thick",.0045)*.5
		var a=c.p-Vector3.UP*half
		c.v.y-=9.81*dt
		if not c.large:c.v+=Vector3(breeze.x,0,breeze.y)*dt*.17
		var b=a+c.v*dt
		var old_angle=c.angle
		c.angle+=c.spin*dt
		var hit=crossing(a,b)
		# Swept perimeter catches thin rails and the sides of plates, even
		# when a high speed tip crosses both sides within a single tick.
		var offset=Vector3.ZERO
		if a.y<H+1.38 and a.y>H+.035 and a.z>.3 and a.z<6.1 and c.bounces==0:
			var best=a.distance_squared_to(hit.p) if not hit.is_empty() else INF
			for v in footprint(c):
				if v==Vector3.ZERO:continue
				var edge=Dining.trace(a+v,b+v)
				if edge.is_empty():continue
				var d=(a+v).distance_squared_to(edge.p)
				if d<best:
					offset=v
					hit=edge
					best=d
		if minf(a.y,b.y)<H+.46 and maxf(a.y,b.y)>=H:
			var limit=1.
			if not hit.is_empty() and hit.part!="chair_leg":
				limit=clampf(a.distance_to(hit.p-offset)/maxf(a.distance_to(b),.0000001),0.,1.)
			var leg=Dining.chair_sweep(c,a,b,old_angle,limit)
			if not leg.is_empty():
				c.angle=lerpf(old_angle,c.angle,leg.time)
				hit=leg
				offset=Vector3.ZERO
		if hit.is_empty():
			c.p=b+Vector3.UP*half
			continue
		contacts[hit.part]=contacts.get(hit.part,0)+1
		c.p=hit.p-offset+Vector3.UP*half+hit.normal*.00024
		c.bounces+=1
		var speed=absf(c.v.dot(hit.normal))
		var soft=hit.part in ["linen","seat"]
		var step=c.v.slide(hit.normal)
		if hit.normal.y>.72 and (soft or c.bounces>=2 or speed<.78 or hit.part in ["stone","frame","rail"]):
			_settle(c,hit)
		else:
			c.v=step*(.64 if hit.normal.y<.72 else .24)+hit.normal*maxf(.08,speed*(.24 if not soft else .09))
			c.spin*=-.46

func board():
	if boarded:return
	boarded=true
	revision+=1
	events.append({"time":age,"material":"timber","point":BOARD.get_center()})
