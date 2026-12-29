extends Node3D
## A pelvic belt supports the load independently of the chest and arm IK.
## The pouch faces backward (+Z in bag coordinates). Units are metres.
const Kit=preload("res://sentinel/kit.gd")
const HOME=Vector3(0.,.995,-.238)
const HALF=Vector3(.137,.092,.081)
const CANVAS="60644a"
const EDGE="8a885f"
const WEB="4a503d"
const DARK="32362c"
const THREAD="b0a17f"
var body=Kit.new()
var rolls=[]
var seats=[]
var releases=[]
var swing=0.
var straps=[]
var anchors=[]
var loops=[]
var previous=Vector3.ZERO
var previous_velocity=Vector3.ZERO
var shift=Vector3.ZERO
var velocity=Vector3.ZERO
var initialized=false

func build():
	name="FieldDressing"
	var seat=Kit.new()
	seat.name="LumbarPad"
	add_child(seat)
	seat.soft(0,1.,-.16,.261,.121,.052,WEB)
	for s in [-1,1]:
		seat.soft(.109*s,1.,-.147,.085,.084,.043,DARK)
		seat.band([Vector3(.078*s,1.042,-.175),Vector3(.136*s,1.041,-.155),Vector3(.179*s,1.023,-.097),Vector3(.184*s,1.018,-.008)],.052,.008,Vector3.UP,WEB)
		seat.trim(s*.084,1.044,-.187,.042,.075,.012,CANVAS,6)
		seat.buckle(s*.084,1.064,-.193,.043,.031)
	seat.finish()
	body.name="MedicalPouch"
	add_child(body)
	# Four independent padded walls and a gusseted floor. The rolls are
	# seated inside the cavity, with the winding visible at the open top.
	body.soft(0.,-.005,-.046,.248,.135,.017,WEB)
	body.soft(0.,-.066,0.,.25,.023,.108,WEB)
	body.soft(0.,-.018,.045,.254,.117,.021,CANVAS)
	for s in [-1,1]:
		body.soft(s*.119,-.006,0.,.019,.138,.101,CANVAS)
		body.trim(s*.126,-.009,.002,.006,.109,.073,WEB,6)
		body.trim(s*.126,.041,.001,.009,.012,.084,EDGE,6)
		body.trim(s*.108,-.016,.057,.009,.104,.007,WEB,6)
		for j in 16:
			var y=-.061+j*.006
			body.rod(Vector3(.108*s,y,.061),Vector3(.108*s,y+.003,.061),.00095,THREAD,6)
		# The two vertical tapes are passed through the release buckles.
		var x=.074*s
		var tape=body.group("ReleaseTape",Vector3(x,.058,-.047))
		releases.append(tape)
		tape.band([Vector3.ZERO,Vector3(0,.023,.022),Vector3(0,.023,.071),Vector3(0,-.015,.102),Vector3(0,-.066,.106)],.025,.005,Vector3.RIGHT,WEB)
		body.band([Vector3(x,-.01,.059),Vector3(x,-.069,.055),Vector3(x,-.077,.023)],.025,.005,Vector3.RIGHT,WEB)
		body.buckle(x,-.008,.065,.037,.032)
		body.trim(x,-.009,.07,.022,.017,.005,"626756",6)
		for i in 4:body.trim(x,-.015+.004*i,.073,.017,.0015,.002,DARK,3)
		body.trim(x,-.044,.064,.021,.034,.005,EDGE,6)
		body.ball(x,-.045,.068,.008,.008,.003,DARK,3)
		# A short attached tether adjusts to the moving loop.
		var tether=Kit.new()
		tether.name="LoadTape"
		add_child(tether)
		tether.trim(0.,.5,0.,.026,1.,.005,WEB,6)
		for edge in [-.01,.01]:tether.trim(edge,.5,-.003,.0012,1.,.001,EDGE,6)
		tether.finish()
		straps.append(tether)
		anchors.append(Vector3(.084*s,1.064,-.2))
		loops.append(Vector3(-x,.079,-.017))
	body.trim(0.,.034,.058,.21,.009,.006,DARK,6)
	for i in 31:
		body.trim((i-15)*.006,.034+.001*(i%2),.062,.0032,.0047,.003,"797359",3)
	body.trim(.023,.035,.065,.016,.009,.005,"827c62",3)
	body.wire([Vector3(.023,.034,.069),Vector3(.011,.012,.072),Vector3(.019,.01,.073),Vector3(.027,.033,.069)],.0024,"a9986c")
	# Woven first-aid patch and bound edge. No shared per-frame material.
	body.soft(0.,-.025,.06,.086,.058,.007,"464e41")
	body.trim(0.,-.025,.065,.045,.013,.003,"d6d0ad",6)
	body.trim(0.,-.025,.065,.013,.045,.0033,"d6d0ad",6)
	for j in 11:
		for s in [-1,1]:
			var x=-.036+j*.007
			body.rod(Vector3(x,-.025+s*.025,.064),Vector3(x+.0035,-.025+s*.025,.064),.0009,THREAD,6)
	for j in 3:
		var h=.123 if j!=1 else .131
		var gauze=body.group("DressingRoll",Vector3((j-1)*.072,h*.5-.0545,0.))
		_roll(gauze,h,j)
		rolls.append(gauze)
		seats.append(gauze.transform)
	body.finish()
	_fit()

func _roll(roll,h,index):
	# Open tube with a turned inner wall, concentric seams and an elastic wrap.
	var weave="d9d2b9" if index==1 else "bcb7a1"
	var top=h*.5
	var inner=.0085
	var outer=.032
	var path=[Vector2(inner,-top),Vector2(inner,top-.001),Vector2(inner+.001,top),Vector2(outer-.002,top),Vector2(outer,top-.002),Vector2(outer,-top)]
	_ribbon(roll,"RolledGauze",path,weave)
	# Wrap only the outside of the roll, leaving the central opening clear.
	_ribbon(roll,"Elastic",[Vector2(outer,.0315),Vector2(.0328,.0315),Vector2(.0328,.0185),Vector2(outer,.0185)],"9d9577")
	roll.trim(0.,.025,.033,.022,.014,.002,"c5bb98",6)
	for i in 6:
		var radius=.011+.0036*i
		for k in 32:
			var a=TAU*k/32.
			var b=TAU*(k+1)/32.
			roll.rod(Vector3(cos(a)*radius,top,sin(a)*radius),Vector3(cos(b)*radius,top,sin(b)*radius),.0008,"aaa489",6)

func _ribbon(roll,label,path,tint):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color=Color(tint).srgb_to_linear()
	st.set_color(color)
	for j in range(1,path.size()):
		for k in 48:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
				var r=path[j-1+corner.x]
				var a=TAU*(k+corner.y)/48.
				st.add_vertex(Vector3(r.x*cos(a),r.y,r.x*sin(a)))
	st.generate_normals()
	var sheet=MeshInstance3D.new()
	sheet.name=label
	sheet.mesh=st.commit()
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://sentinel/kit.gdshader")
	cloth.set_shader_parameter("type_id",6)
	sheet.material_override=cloth
	roll.add_child(sheet)

func _fit():
	var tilt=Basis(Vector3.RIGHT,shift.z*3.)*Basis(Vector3.BACK,-shift.x*3.5)
	var turn=Basis(Vector3.UP,swing*1.85)
	body.transform=Transform3D(turn*tilt*Basis(Vector3.UP,PI),turn*HOME+shift)
	for i in 2:
		var d=body.transform*loops[i]-anchors[i]
		var y=d.normalized()
		var z=Vector3.RIGHT.cross(y).normalized()
		straps[i].transform=Transform3D(Basis(y.cross(z),d,z),anchors[i])

func advance(point:Vector3,orientation:Basis,dt:float):
	if not initialized or dt<=0.:
		if not initialized:
			previous=point
			initialized=true
		return
	# Drive from the travelled path, not the camera or the stair mesh's
	# quantized foot height. Integrate the belt response in bounded substeps.
	var movement=point-previous
	previous=point
	var speed=(movement/dt).limit_length(4.5)
	var impulse=orientation.inverse()*(previous_velocity-speed)
	previous_velocity=speed
	velocity+=(impulse*Vector3(.095,.079,.067)).limit_length(.4)
	var steps=maxi(1,ceili(dt*120.))
	var h=dt/steps
	for j in steps:
		velocity-=h*(shift*525.+velocity*28.)
		shift+=h*velocity
		# The padded backing is a unilateral stop, not a free pendulum.
		var restrained=shift.clamp(Vector3(-.011,-.009,-.009),Vector3(.011,.008,.004))
		for axis in 3:
			if restrained[axis]!=shift[axis]:velocity[axis]*=-.09
		shift=restrained
	_fit()

func present(t):
	swing=smoothstep(.02,.5,t)*(1.-smoothstep(1.14,1.7,t))
	for release in releases:
		release.rotation.x=-1.84*smoothstep(.29,.61,t)*(1.-smoothstep(1.07,1.47,t))
	_fit()

func inventory(aid):
	for j in COUNT_ORDER.size():
		var k=COUNT_ORDER[j]
		if j==aid.used-int(aid.opened) and aid.held:continue
		rolls[k].visible=j>=aid.used
		rolls[k].transform=seats[k]

const COUNT_ORDER=[1,2,0]
