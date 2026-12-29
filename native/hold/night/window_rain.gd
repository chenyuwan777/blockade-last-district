extends RefCounted
## Field coordinates are world X,Z. Only the aperture uses floor-relative X,Y.
## Never touch the shard RNG, combat clock or camera from here.
const Pane=preload("res://hold/night/pane.gd")
const Board=preload("res://hold/night/window_panel.gd")
const Ground=preload("res://hold/night/ground.gd")
const Dining=preload("res://hold/night/dining_surface.gd")
const GRAVITY=9.81
const GRID=20
const PERIOD=.1
const CHAIR=Rect2(3.92,3.03,.52,.52)
const ROOM=Rect2(2.005,.52,3.88,5.295)
const SILL_TOP=Pane.H+.7865
const CLOTH_TOP=Pane.H+.851
const SEAT_TOP=Pane.H+.4925
const FLOOR_TOP=Ground.WOOD_TOP

# The renderer and contact probes read the same field. Only cells carrying
# water decay. Each splash wets the core, then spreads out in three rings.
class Film:
	var area:Rect2
	var height:float
	var size:Vector2i
	var cells=PackedFloat32Array()
	var wet={}
	var spreading=[]
	var revision=0
	var hits=0
	var radius:float
	var loss:float
	var excluded={}
	var scale:Vector2
	func _init(bounds:Rect2,y:float,pitch:float,width:float,dry:float):
		area=bounds
		height=y
		size=Vector2i((area.size/pitch).ceil())
		scale=Vector2(size)/area.size
		cells.resize(size.x*size.y)
		radius=width
		loss=dry

	func value(at:Vector2)->float:
		if not area.has_point(at) or wet.is_empty():return 0.
		var uv=((at-area.position)*scale-Vector2.ONE*.5).clamp(Vector2.ZERO,Vector2(size)-Vector2.ONE)
		var a=Vector2i(uv)
		var b=(a+Vector2i.ONE).min(size-Vector2i.ONE)
		var f=uv-Vector2(a)
		var top=lerpf(cells[a.y*size.x+a.x],cells[a.y*size.x+b.x],f.x)
		var bottom=lerpf(cells[b.y*size.x+a.x],cells[b.y*size.x+b.x],f.x)
		return lerpf(top,bottom,f.y)

	func exclude_feet():
		Dining.prepare()
		for point in Dining.legs:
			var cell=Vector2i((point-area.position)*scale)
			for y in range(cell.y-2,cell.y+3):
				for x in range(cell.x-2,cell.x+3):
					var p=area.position+(Vector2(x,y)+Vector2(.5,.5))/scale
					if maxf(absf(p.x-point.x),absf(p.y-point.y))<.058:excluded[y*size.x+x]=true

	func land(at:Vector2):
		hits+=1
		spreading.append([at,0])

	func advance(dt:float):
		if spreading.is_empty() and wet.is_empty():return
		for index in wet.keys():
			cells[index]=maxf(0.,cells[index]-dt*(loss+cells[index]*.024))
			if cells[index]<=0.:wet.erase(index)
		for i in range(spreading.size()-1,-1,-1):
			var splash=spreading[i]
			var phase=splash[1]
			var reach=radius*(.37+.21*phase)
			var center=(splash[0]-area.position)*scale-Vector2.ONE*.5
			var lo=Vector2i((center-scale*reach).ceil()).max(Vector2i.ZERO)
			var hi=Vector2i((center+scale*reach).floor()).min(size-Vector2i.ONE)
			for y in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var d=((Vector2(x,y)-center)/scale).length()
					if d>=reach or phase>0 and d<reach-.21*radius:continue
					var k=y*size.x+x
					if excluded.has(k):continue
					cells[k]=minf(1.,cells[k]+.43*(1.-smoothstep(.16,1.,d/radius)))
					wet[k]=true
			splash[1]+=1
			if phase==3:spreading.remove_at(i)
		revision+=1

	func image():
		var result=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RF,cells.to_byte_array())
		result.convert(Image.FORMAT_R8)
		return result

var films={
	"sill":Film.new(Pane.SILL,SILL_TOP,.014,.058,.014),
	"table":Film.new(Pane.TABLE,CLOTH_TOP,.02,.079,.009),
	"chair":Film.new(Rect2(3.3,1.23,1.24,2.45),SEAT_TOP,.018,.067,.011),
	"ware":Film.new(Pane.TABLE.grow(.08),Pane.H+.91,.011,.029,.033),
	"back":Film.new(Rect2(3.28,-.05,1.31,2.3),Pane.H+.51,.015,.039,.021),
	"wall":Film.new(Rect2(-4.2,-.04,16.45,1.5),Pane.H+.7,.026,.059,.017),
	"joinery":Film.new(Rect2(3.1,-.08,2.65,3.6),Pane.H+.57,.016,.046,.017),
	"trim":Film.new(Pane.SILL,Pane.H+.817,.009,.032,.028),
	"wood":Film.new(ROOM,FLOOR_TOP,.038,.106,.021)}
# Unfold the exposed top edge above the street-facing wood. Coordinates
# stay in the carriage's frame even when the latches flex under a hit.
var timber=Film.new(Rect2(-Board.HALF.x,-Board.HALF.y,2.*Board.HALF.x,2.*(Board.HALF.y+Board.HALF.z)),0.,.009,.041,.012)
var wind=Vector2(.24,-2.48)
var clock=0.
var accumulator=0.
var pulses=0.
var cursor=0
var admitted=0
var blocked=0
var flights=[]
var impacts=[]
var openings=[]
var revision=-1
var film_tick=0
var gear=[]
var caught=0

func _init():
	films.wood.exclude_feet()

func rebuild(pane):
	revision=pane.revision
	openings.clear()
	if pane.phase<2:return
	# Keep blocked cells in the sequence. Closing half an opening must
	# not double the rain rate through the remaining half.
	for i in GRID*GRID:
		var jitter=Vector2(sin(i*38.731),cos(i*11.917))*.37
		var uv=(Vector2(i%GRID,i/GRID)+Vector2(.5,.5)+jitter)/GRID
		var p=Pane.CLEAR.position+uv*Pane.CLEAR.size
		openings.append(p if pane.material_at(p,false)=="open" else Vector2.ZERO)

static func position_at(origin:Vector3,velocity:Vector3,t:float)->Vector3:
	return origin+velocity*t+Vector3.DOWN*(.5*GRAVITY*t*t)

static func time_to(origin:Vector3,velocity:Vector3,y:float)->float:
	if origin.y<y:return -1.
	return (velocity.y+sqrt(velocity.y*velocity.y+2.*GRAVITY*(origin.y-y)))/GRAVITY

static func board_time(origin:Vector3,velocity:Vector3)->float:
	if velocity.z>=0. or velocity.y>=0.:return -1.
	# Resolve slab entry/exit in X and Z, then the falling arc in Y.
	var face=Board.SEAT
	var half=Board.HALF
	var enter=(face.z+half.z-origin.z)/velocity.z
	var leave=(face.z-half.z-origin.z)/velocity.z
	if absf(velocity.x)>.00001:
		var a=(face.x-half.x-origin.x)/velocity.x
		var b=(face.x+half.x-origin.x)/velocity.x
		enter=maxf(enter,minf(a,b))
		leave=minf(leave,maxf(a,b))
	elif absf(origin.x-face.x)>half.x:return -1.
	enter=maxf(0.,enter)
	if enter>leave or position_at(origin,velocity,enter).y<face.y-half.y:return -1.
	if position_at(origin,velocity,enter).y<=face.y+half.y:return enter
	var top=time_to(origin,velocity,face.y+half.y)
	return top if top<=leave else -1.

static func hits_board(origin:Vector3,velocity:Vector3)->bool:
	return board_time(origin,velocity)>=0.

func wet_board(origin:Vector3,velocity:Vector3):
	var time=board_time(origin,velocity)
	if time<0.:return false
	var point=position_at(origin,velocity,time)-Board.SEAT
	var y=minf(point.y,Board.HALF.y)
	if y>=Board.HALF.y-.00001:y+=Board.HALF.z-point.z
	timber.land(Vector2(point.x,y))
	return true

# Matching unfolded wood surfaces in moisture.gdshaderinc. The front of
# the sideboard wraps onto its top, and each row of legs has its own strip.
static func coordinates(surface:String,p:Vector3)->Vector2:
	var h=p.y-Pane.H
	if surface=="wall":
		if p.z<.42:return Vector2(p.x,h)
		return Vector2(6.+p.z if p.x>4. else 2.-p.z,h)
	if surface=="joinery":
		if p.z<1.25:return Vector2(p.x,h+maxf(0.,1.0535-p.z))
		return Vector2(p.x,h+(1.67 if p.z<2.46 else 2.63))
	if surface=="back":return Vector2(p.x,h+(0. if p.z<2.46 else 1.14))
	return Vector2(p.x,p.z)

func trace(p:Vector2,velocity:Vector3,boarded:bool):
	if velocity.z>=0. or velocity.y>=0.:return null
	var origin=Vector3(p.x,Pane.H+p.y,Pane.Z)
	if boarded and hits_board(origin,velocity):return null
	var t=time_to(origin,velocity,FLOOR_TOP)
	var label="wood"
	var part="wood"
	var normal=Vector3.UP
	var sill=time_to(origin,velocity,SILL_TOP)
	if sill>0.:
		var q=position_at(origin,velocity,sill)
		if Pane.SILL.has_point(Vector2(q.x,q.z)):
			t=sill
			label="sill"
			part="stone"
	# Short chords for the curved path, then intersect the local triangle
	# plane with the actual parabola to recover the arrival time.
	var start=maxf(0.,time_to(origin,velocity,Pane.H+1.04))
	var at=position_at(origin,velocity,start)
	while start<t:
		var finish=minf(t,start+.016)
		var next=position_at(origin,velocity,finish)
		var hit=Dining.trace(at,next)
		if not hit.is_empty():
			part=hit.part
			normal=hit.normal
			var when=lerpf(start,finish,at.distance_to(hit.p)/at.distance_to(next))
			for i in 2:
				var slope=normal.dot(velocity+Vector3.DOWN*GRAVITY*when)
				if absf(slope)>.00001:when=clampf(when-normal.dot(position_at(origin,velocity,when)-hit.p)/slope,start,finish)
			t=when
			match part:
				"linen","edge":label="table"
				"rail","frame":label="trim"
				"seat":label="chair"
				"back","chair_leg":label="back"
				"cabinet","leg":label="joinery"
				"wall":label="wall"
				_:label="ware"
			break
		start=finish
		at=next
	if label=="wood":
		Dining.prepare()
		var finish=time_to(origin,velocity,Pane.H-.01)
		var hit=Dining.planks.intersect_segment(position_at(origin,velocity,maxf(0.,t-.0004)),position_at(origin,velocity,finish))
		if hit==null or hit.is_empty():
			t=finish
			part="underlay"
		elif absf(hit.normal.y)<.5:
			# Vertical edge of the first plank struck below the walking plane.
			normal=hit.normal
			t=clampf(normal.dot(hit.position-origin)/normal.dot(velocity),t,finish)
			part="seam"
	var end=position_at(origin,velocity,t)
	if label=="wood" and not ROOM.has_point(Vector2(end.x,end.z)):return null
	return {"origin":origin,"velocity":velocity,"end":end,"duration":t,"age":0.,"surface":label,"part":part,"normal":normal}

func emit(pane):
	var idx=(cursor*151)%(GRID*GRID)
	cursor+=1
	var p=openings[idx]
	if p==Vector2.ZERO:return
	# Large drops settle close to the sill. A smaller fraction is fine
	# spray carried deeper into the room by gusts.
	var gust=.88+.12*sin(clock*3.17)
	var mist=cursor%11==0
	var factor=(4.65+.82*sin(cursor*1.334)) if mist else (.94+.64*sin(cursor*2.113))
	var fall=(1.04+.41*cos(cursor*1.693)) if mist else (4.81+1.91*cos(cursor*1.321))
	var v=Vector3(wind.x*factor,-fall,wind.y*factor*gust)
	# A projected board cell remains closed to indoor rain. Only drops
	# actually touching timber behind missing glass can wet that timber.
	if pane.boarded and (wet_board(Vector3(p.x,Pane.H+p.y,Pane.Z),v) or Pane.BOARD.has_point(p)):
		blocked+=1
		return
	var drop=trace(p,v,false)
	if drop==null:
		blocked+=1
		return
	flights.append(drop)
	admitted+=1

func intercept(drop,dt):
	var a=position_at(drop.origin,drop.velocity,drop.age)
	var b=position_at(drop.origin,drop.velocity,minf(drop.duration,drop.age+dt))
	if a.y<Pane.H+.66:return false
	var best={"fraction":1.000001}
	for receiver in gear:receiver.intersect(a,b,best)
	if not best.has("receiver"):return false
	best.position=a.lerp(b,best.fraction)
	best.receiver.deposit(best,drop)
	caught+=1
	return true

func tick(pane,dt,team=[]):
	clock+=dt
	for receiver in gear:receiver.advance(team[receiver.id],dt,pane.phase>=2)
	var changed=pane.revision!=revision
	if changed:rebuild(pane)
	for i in range(impacts.size()-1,-1,-1):
		impacts[i].age+=dt
		if impacts[i].age>.126:impacts.remove_at(i)
	for i in range(flights.size()-1,-1,-1):
		var drop=flights[i]
		if changed and pane.boarded and position_at(drop.origin,drop.velocity,drop.age).z>Board.SEAT.z-Board.HALF.z and wet_board(drop.origin,drop.velocity):
			flights.remove_at(i)
			continue
		if not gear.is_empty() and intercept(drop,dt):
			flights.remove_at(i)
			continue
		drop.age+=dt
		if drop.age<drop.duration:continue
		flights.remove_at(i)
		films[drop.surface].land(coordinates(drop.surface,drop.end))
		drop.age=0.
		impacts.append(drop)
	if not openings.is_empty() and wind.y<0.:
		pulses+=dt*minf(360.,-wind.y*97.)
		while pulses>=1.:
			pulses-=1.
			emit(pane)
	accumulator+=dt
	while accumulator>=PERIOD-.000001:
		accumulator-=PERIOD
		for film in films.values():film.advance(PERIOD)
		timber.advance(PERIOD)
		film_tick+=1
