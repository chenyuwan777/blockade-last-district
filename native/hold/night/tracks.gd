extends RefCounted
const S=preload("res://hold/defense.gd")
const Ground=preload("res://hold/night/ground.gd")
const MAT=Ground.MAT
const POOL=Ground.POOL
const STRIDE={"walk":.48,"rush":.592,"back":.386,"crouch":.312,"limp":.421}
const LIMIT=164
var rain
var actors={}
var prints=[]
var current=0.
var road_contact=[]
var serial=0
var steps=0
var revision=0

static func surface(p):return Ground.surface(p)

func state(id):
	if not actors.has(id):
		var dry=PackedFloat32Array()
		dry.resize(12)
		actors[id]={"distance":0.,"foot":0,"water":[0.,0.],"counter":0,
			"lugs":[dry,dry.duplicate()],"rain_boot":[false,false]}
	return actors[id]

static func wettest(rows:PackedFloat32Array)->float:
	var high=0.
	for value in rows:high=maxf(high,value)
	return high

func uptake(sole,j):
	if rain==null or rain.films.wood.wet.is_empty():return 0.
	var level=0.
	for x in [-.027,.027]:
		level=maxf(level,Ground.wet_lug(sole*Vector3(x,0.,Ground.row_z(j)),rain))
	return minf(.94,level*1.55) if level>.015 else 0.

func standing(id,boots):
	# Film spreads under stationary feet as well. This does not constitute
	# a new step, and never stamps another print in the same place.
	if rain==null or rain.films.wood.wet.is_empty():return
	for side in 2:
		var b=boots[side]
		if not b.planted or absf(b.frame.origin.y-Ground.WOOD_TOP)>.003:continue
		var st=state(id)
		for j in 12:
			var load=uptake(b.frame,j)
			if load>st.lugs[side][j]:
				st.lugs[side][j]=load
				st.rain_boot[side]=true
		st.water[side]=wettest(st.lugs[side])

# A strike is shared by the heel and forefoot until that boot lifts again.
# Each row corresponds to a real tread lug, in the same local boot frame.
func touch(id:int,side:int,sole:Transform3D,kind:String,contact_data:Dictionary):
	var st=state(id)
	var heading=atan2(sole.basis.z.x,sole.basis.z.z)
	var planted=not contact_data.is_empty()
	var added=false
	for j in 12:
		if planted and contact_data.mask & (1<<j):continue
		var center=sole*Vector3(0.,0.,Ground.row_z(j))
		var hit=Ground.probe(center,.0011)
		if hit.is_empty():continue
		if contact_data.is_empty():
			var p=sole.origin
			p.y=hit[1]
			contact_data.merge({"id":0,"person":id,"foot":side,"p":p,"heading":heading,"time":current,
				"wet":st.water[side],"rows":[],"kind":kind,"support":hit[0],"mask":0,"soaked":false,"mat":false})
			steps+=1
			st.counter+=1
		contact_data.mask|=1<<j
		# Stain with what was already on this bar before absorbing the
		# new moisture. The strike mask prevents a second charge on roll.
		var wet=st.lugs[side][j]
		var intake=0.
		if hit[0]=="water":
			intake=1.
			st.rain_boot[side]=false
		elif hit[0]=="wood":
			intake=uptake(sole,j)
			if intake>0.:st.rain_boot[side]=true
		if hit[0]=="mat":contact_data.mat=true
		if intake>0.:contact_data.soaked=true
		st.lugs[side][j]=maxf(intake,wet-(.31 if hit[0]=="mat" else .158))
		var amount=maxf(wet,.46 if hit[0]=="step" else .075 if hit[0]=="tile" else 0.)
		if kind=="pounce":amount=maxf(amount,.61 if j>=7 else .19)
		if hit[0]=="water":amount=.24
		if amount<.025 or amount<.24 and j%3==1:continue
		if kind=="limp" and side==1:amount*=.57
		elif kind=="crouch":amount*=.84
		elif kind=="rush":amount=minf(1.,amount*1.12)
		var segments=0
		# Never draw a lug across a tread edge or a threshold. Test its
		# four corners before submitting either half to the instance batch.
		for part in 2:
			var x=.027 if part==1 else -.027
			var supported=true
			for dx in [-.024,.024]:
				for dz in [-.006,.006]:
					var q=sole*Vector3(x+dx,0.,Ground.row_z(j)+dz)
					var at=Ground.probe(q,.002)
					if at.is_empty() or at[0]!=hit[0]:supported=false
			if supported:segments|=1<<part
		if segments==0:continue
		contact_data.rows.append([j,hit[1]+.0008,amount,hit[0],segments,center,heading])
		added=true
	if contact_data.is_empty():return
	st.water[side]=wettest(st.lugs[side])
	if not added:return
	if contact_data.id==0:
		serial+=1
		contact_data.id=serial
		prints.append(contact_data)
		if prints.size()>LIMIT:prints.pop_front()
	revision+=1

# Legacy point-contact helper for scripted routes. Live rigs call touch directly.
func contact(id:int,side:int,p:Vector3,heading:float,kind:String,pane,velocity=Vector3.ZERO):
	p.y=surface(p)[1]
	var sole=Transform3D(Basis(Vector3.UP,heading),p)
	touch(id,side,sole,kind,{})
	if velocity.length_squared()>.00001:pane.kick(sole*Vector3(0.,0.,.097),velocity)

func travel(id,before,after,heading,kind,pane):
	var st=state(id)
	var len=Vector2(after.x-before.x,after.z-before.z).length()
	if len<.00001:return
	var on_stair=after.y>.001 and after.y<S.H-.001
	var stride=Ground.RUN if on_stair else STRIDE.get(kind,.54)
	if kind=="limp" and st.foot==1:stride*=.71
	st.distance+=len
	if st.distance<stride:return
	st.distance=fmod(st.distance,stride)
	var lateral=Vector3(cos(heading),0,-sin(heading))*(.101 if st.foot==0 else -.101)
	var p=after+lateral
	if on_stair:p=Ground.sole_center(p)
	contact(id,st.foot,p,heading,kind,pane,before.direction_to(after))
	st.foot=1-st.foot

# Exterior strikes can transfer water to the interior, but get no
# indoor print slot until the foot actually crosses the threshold.
func street_step(id,side,frame):
	var p=frame.origin
	if absf(p.x)>1.09 or p.z<7.94 or p.z>8.86 or absf(p.y)>.002:return
	var st=state(id)
	st.lugs[side].fill(.73)
	st.water[side]=.73
	st.rain_boot[side]=true
	road_contact.append({"time":current,"frame":frame,"id":id,"side":side})
	if road_contact.size()>16:road_contact.pop_front()

func tick(dt):
	current+=dt
	while not road_contact.is_empty() and current-road_contact.front().time>.49:road_contact.pop_front()
	if rain!=null:
		for st in actors.values():
			for side in 2:
				if st.rain_boot[side]:
					for j in 12:st.lugs[side][j]=maxf(0.,st.lugs[side][j]-dt*.035)
					st.water[side]=wettest(st.lugs[side])
					if st.water[side]<=0.:st.rain_boot[side]=false
	while not prints.is_empty() and current-prints[0].time>62.:
		prints.pop_front()
		revision+=1
