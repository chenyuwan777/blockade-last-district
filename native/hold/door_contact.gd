extends RefCounted
## Contact in metres. All attackers read one pre-impact surface per fixed step.
## Mutable loads belong to the doorway. Each attacker owns a separate Stroke.
const Z=7.65
const SPANS=14
const METAL=.979
const TIMBER=1.02
const PERIOD=54
var loads=[]
var ring=0.
var tick=0
var version=0
var reveal=[0,0,0]
var slats=PackedFloat32Array()
var wood=PackedFloat32Array()

func _init():
	slats.resize(22*15)
	wood.resize(3*15)

func begin(time):
	tick=roundi(time*60.)
	if loads.is_empty():return
	while not loads.is_empty() and tick-loads.front().tick>=13:loads.pop_front()
	rebuild()

func visible(i,hp):
	return hp>0 and (hp>33*i or tick<reveal[i])

func rebuild():
	version+=1
	ring=0.
	slats.fill(0.)
	wood.fill(0.)
	for h in loads:
		var t=(tick-h.tick)/60.
		ring-=sin(54.*maxf(0.,t-.032))*pow(maxf(0.,1.-t/.21),2.)*.026
		var amp=.032*(1.-smoothstep(.0,.13,t))
		for row in 22:
			var height=exp(-pow((.056+row*.111-h.point.y)/.244,2.))
			if height<.0001:continue
			for j in range(1,SPANS):
				var x=METAL*(j/7.-1.)
				var w=height*exp(-pow((x-h.point.x)/.291,2.))*(1.-smoothstep(.81,METAL,absf(x)))
				var n=row*15+j
				slats[n]=maxf(-.045,slats[n]-amp*w)
		if h.board>=0:
			for j in range(1,SPANS):
				var x=TIMBER*(j/7.-1.)
				var n=h.board*15+j
				wood[n]=maxf(-.018,wood[n]-amp*.42*exp(-pow((x-h.point.x)/.34,2.))*(1.-smoothstep(.74,.9,absf(x))))
	ring=clampf(ring,-.023,.023)

func board_at(y,hp):
	var i=roundi((y-.486)/.638)
	return i if i>=0 and i<3 and visible(i,hp) and absf(y-.486-i*.638)<=.0905 else -1

func face(x,y,i):
	var span=TIMBER if i>=0 else METAL
	var n=(i if i>=0 else clampi(roundi((y-.056)/.111),0,21))*15
	var f=clampf((x/span+1.)*7.,0.,14.)
	var j=mini(13,int(f))
	var arr=wood if i>=0 else slats
	var slope=(arr[n+j+1]-arr[n+j])*7./span
	return Z+ring+lerpf(arr[n+j],arr[n+j+1],f-j)+(.078 if i>=0 else 0.)+(.038 if i>=0 else .046)*sqrt(1.+slope*slope)

func span_pose(row,j,timber):
	var half=TIMBER if timber else METAL
	var y=0. if timber else .056+row*.111
	var arr=wood if timber else slats
	var n=row*15+j
	var a=Vector3(half*(j/7.-1.),y,arr[n])
	var b=Vector3(half*((j+1)/7.-1.),y,arr[n+1])
	var size=Vector3(a.distance_to(b)+.0006,.181 if timber else .108,.076 if timber else .092)
	return Transform3D(Basis(Vector3.UP,-atan2(b.z-a.z,b.x-a.x))*Basis.from_scale(size),(a+b)*.5)

class Stroke:
	var runner=false
	var side="R"
	var age=-30
	var attached=false
	var arrived=false
	var spent=false
	var weight=0.
	var drive=0.
	var brace=0.
	var lift=0.
	var offset=0.
	var anchor=Vector3.ZERO
	var point=Vector3.ZERO
	var gap=INF
	var board=-1
	var loaded=false
	var panel
	var hp=0.
	var sample=-1
	var start_tick=0
	var previous=INF
	var eligible=false

	func _init(m,s):
		runner=m.kind=="runner"
		side="L" if m.slot>.1 else "R" if m.slot<-.1 or runner else "L"
		start_tick=s.tick
		panel=s

	func advance(m,life):
		hp=life
		previous=gap
		gap=INF
		attached=false
		sample=-1
		loaded=false
		eligible=false
		if m.stage=="street":
			age=-1-ceili(m.point.distance_to(m.route.back())*60./m.speed-.0001)
		elif not arrived:
			arrived=true
			age=mini(-1,panel.tick-start_tick-(12 if runner else 17))
		else:
			age+=1
			if age>=27:
				age-=54
				spent=false
		weight=smoothstep(-26.,-10.,age) if not arrived else 1.
		brace=smoothstep(-22.,-10.,age)*(1.-smoothstep(-10.,0.,age))
		drive=smoothstep(-11. if runner else -16.,0.,age)*(1.-smoothstep(5. if runner else 8.,21. if runner else 26.,age))
		lift=smoothstep(-18.,-6.,age)*(1.-smoothstep(9.,24.,age))
		offset=(.078 if runner else .049)*drive-.036*brace-.028*smoothstep(2.,11.,age)*(1.-smoothstep(12.,24.,age))
		# Nominal wrist height only guides the approach. The mesh determines
		# the actual board, point, reach and load for every contact.
		var x=m.point.x+(.124 if runner else .143)*(1. if side=="R" else -1.)
		var y=(1.133 if runner else 1.435)+(.012 if runner else .012)*sin(m.id*1.9)
		anchor=Vector3(x,y,panel.face(x,y,panel.board_at(y,life)))
		eligible=arrived and age>=0 and age<=(5 if runner else 8) and not spent and m.cooldown<=.00001

	func resolve(m):
		if not eligible or m.hp<=0. or m.stage!="gate" or absf(m.point.x)>.84 or absf(m.point.y)>.08:return false
		if not attached:
			# Standalone tactical simulations have no Skeleton3D. Use the
			# same moving contact plane and a reach-limited palm proxy.
			var root=m.point+Vector3(anchor.x-m.point.x,anchor.y+.056,-offset)
			point=root.move_toward(anchor,.54)
			gap=point.z-anchor.z
			loaded=true
			board=panel.board_at(point.y,hp)
		if not loaded or absf(point.x)>.855 or absf(gap)>.0011:return false
		if board<0 and absf(point.y-.056-roundf((point.y-.056)/.111)*.111)>.054:return false
		if absf(point.z-panel.face(point.x,point.y,board))>.0011:return false
		spent=true
		age=0
		return true

func advance(m,life):
	if life<=0 or m.hp<=0 or m.stage not in ["street","gate"]:
		m.erase("ram")
		return
	if m.stage=="street" and (m.node!=m.route.size()-1 or m.point.distance_to(m.route.back())>m.speed*.48):return
	if not m.has("ram"):m.ram=Stroke.new(m,self)
	m.ram.advance(m,life)
