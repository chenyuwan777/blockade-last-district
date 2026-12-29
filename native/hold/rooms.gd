extends RefCounted
## Fine detail is geometry, including tableware, desk fan, upholstery and cabinet hardware.
const OAK="926743"
const WALNUT="5c3c2d"
const LINEN="e6dac0"
const JADE="668273"
const BLACK="273235"
const RED="af503e"

static func furnish(f,cut):
	lounge(f.group("LivingRoom"),cut.group("Gallery"))
	bedroom(f.group("Bedroom"))
	dining(f.group("DiningRoom"))
	kitchen(f.group("Kitchen"))
	washroom(f.group("Bathroom"),cut.group("BathroomFittings"))
	preload("res://hold/household.gd").build(f,cut)
	var hall=f.group("HallDetails")
	plant(hall,-1.15,0,-5.17,1.05)
	plant(hall,1.25,0,5.46,.64)
	for i in 3:
		hall.box(-1.53,1.195,1.24+.32*i,.13,.055,.055,"936939",1)
		hall.soft(-1.43,.86,1.24+.32*i,.16,.67,.25,["716353","8e5845","455966"][i])
	hall.box(-1.35,.18,1.53,.36,.36,1.14,OAK,1)
	for i in 3:
		hall.soft(-1.34,.412,1.2+i*.28,.28,.10,.13,"665e56",-.1)

static func plant(f,x,y,z,s):
	f.form("urn",x,y,z,.394*s,.32*s,.394*s,"9f593b")
	f.cyl(x,y+s*.302,z,.27*s,.014*s,"3e2d22")
	f.hoop(x,y+.28*s,z,.382*s,"c29164")
	for k in 19:
		var a=k*2.4
		var base=Vector3(x,y+.296*s,z)
		var tip=base+Vector3(cos(a)*.191,.085+.024*k,sin(a)*.191)*s
		f.rod(base,tip,.008*s,"486334",0)
		var rot=Basis(Vector3.UP,-a)*Basis(Vector3.FORWARD,1.49-.049*k)*Basis(Vector3.UP,1.33)
		f.add_piece("leaf",tip,Vector3(.119,.27+.03*(k%4),.23)*s,["385a3c","808c4b","426447","53723a"][k%4],0,rot)

static func light_stand(f,x,y,z):
	f.cyl(x,y+.026,z,.22,.052,WALNUT)
	f.cyl(x,y+.21,z,.052,.38,f.BRASS,3)
	f.form("pitcher",x,y+.047,z,.157,.226,.157,"8e7342",3)
	f.form("shade",x,y+.331,z,.43,.29,.43,"ffb960",5)
	f.ball(x,y+.451,z,.087,.153,.087,"fff4cf",5)
	for end in [0,1]:
		f.hoop(x,y+.331+end*.29,z,.431-.179*end,f.BRASS)
	f.light(Vector3(x,y+.547,z),"ffb569",1.68,3.65,true)

static func four_legs(f,x,z,w,h,d,c):
	for dx in [-1,1]:
		for dz in [-1,1]:
			f.box(x+dx*(w*.5-.075),h*.5,z+dz*(d*.5-.075),.071,h,.071,c,1)

static func cupboard(f,x,z,w,h,d,c):
	f.box(x,h*.5,z,w,h,d,c,1)
	f.trim(x,h+.025,z,w+.043,.055,d+.045,WALNUT,1)
	for side in [-1,1]:
		f.trim(x+side*w*.246,h*.52,z+d*.5+.012,w*.477,h*.86,.032,OAK,1)
		f.trim(x+side*w*.246,h*.52,z+d*.5+.031,w*.39,h*.78,.012,c,1)
		f.cyl(x+side*.06,h*.53,z+d*.5+.059,.032,minf(h*.12,.21),f.BRASS,3)

static func tableware(f,x,y,z):
	for side in [-1,1]:
		var a=x+side*.35
		f.form("bowl",a,y,z,.248,.036,.248,LINEN)
		f.form("bowl",a,y+.018,z,.152,.077,.152,"9bb5ad")
		f.hoop(a,y+.094,z,.151,"3f6574")
		for k in 9:
			f.ball(a+.036*cos(k*2.4),y+.089+.011*sin(k*1.2),z+.035*sin(k*2.4),.048,.032,.046,"e0d7b5")
		for j in 2:f.box(a+.125+j*.021,y+.007,z,.012,.014,.218,WALNUT,1,.18)
	f.form("bowl",x,y,z,.316,.061,.316,"a2b2a4")
	for i in 6:
		f.ball(x+.092*cos(i*2.4),y+.059+(i%2)*.028,z+.085*sin(i*2.4),.085,.079,.083,[RED,"d59a49","a58b4d"][i%3])
	f.form("cup",x-.09,y,z-.21,.099,.116,.099,LINEN)
	f.cyl(x-.09,y+.093,z-.21,.073,.003,"81491e")
	f.hoop(x-.032,y+.065,z-.201,.057,LINEN,Vector3(PI/2,0,0))

static func lounge(f,cut):
	# Sofa, tufted seat and piping under the window sightline.
	f.box(-3.49,.174,3.19,2.23,.25,.84,WALNUT,1)
	f.soft(-3.49,.63,3.54,2.26,.81,.22,"91705c")
	for dx in [-1,1]:
		f.soft(-3.49+dx*1.045,.5,3.17,.23,.58,.87,"a28268")
		f.form("seatLeft" if dx<0 else "seatRight",-3.49+dx*.45,.39,3.11,1.,1.,1.,"c6a98a",f.CLOTH)
		f.add_piece("tuft",Vector3(-3.49+dx*.45,.718,3.393),Vector3.ONE,"b39577",f.CLOTH,Basis(Vector3.RIGHT,-PI*.5))
		var pose=Basis(Vector3.UP,dx*.34)*Basis(Vector3.RIGHT,.28)*Basis(Vector3.FORWARD,dx*.16)
		f.add_piece("pillow",Vector3(-3.49+dx*.68,.73,3.098),Vector3(.421,.435,.23),"a8996b" if dx<0 else "bc694e",6,pose)
		f.trim(-3.49+dx*1.046,.8,3.17,.242,.038,.853,WALNUT,1)
		for z in [2.92,3.43]:
			f.cyl(-3.49+dx*.97,.091,z,.096,.16,OAK,1,true)
		for i in 3:f.ball(-3.49+dx*.45+.22*(i-1),.74,3.315,.034,.033,.023,"7d5b45")
	f.box(-3.64,.021,2.01,2.48,.025,1.64,"873e32",f.RUG)
	for d in [-1,1]:
		for j in 39:
			f.box(-3.64+d*1.274,.023,1.26+j*.039,.088+.014*sin(j),.007,.017,"ceb58a",6,.06*sin(j))
	four_legs(f,-3.64,2.05,1.3,.445,.68,WALNUT)
	f.trim(-3.64,.47,2.05,1.3,.064,.68,OAK,1)
	tableware(f,-3.64,.504,2.05)
	# Red vacuum flask with handle, rim and cap.
	f.cyl(-4.15,.675,1.85,.138,.34,RED,3)
	f.cyl(-4.15,.86,1.85,.135,.052,LINEN,3,true)
	f.cyl(-4.15,.92,1.85,.073,.082,RED)
	f.hoop(-4.24,.719,1.85,.152,RED,Vector3(PI/2,0,0))
	cupboard(f,-3.96,.747,2.56,.54,.58,"714b31")
	f.trim(-4.02,1.022,.75,1.12,.815,.51,"412f26",1)
	f.trim(-4.02,1.022,1.001,1.1,.785,.064,BLACK,3)
	f.add_piece("round",Vector3(-4.112,1.04,1.031),Vector3(.848,.648,.082),"42534e",8,Basis.IDENTITY)
	for i in 2:
		var y=1.262-i*.127
		f.rod(Vector3(-3.574,y,1.026),Vector3(-3.574,y,1.073),.093,"826849")
		f.box(-3.574,y,1.074,.011,.068,.009,LINEN)
	for i in 12:f.box(-3.57,.751+i*.02,1.037,.136,.009,.014,"121718")
	for i in 16:f.box(-4.365+i*.043,1.431,.75,.016,.007,.197,BLACK)
	f.ball(-3.57,.687,1.043,.015,.015,.01,"ff4736",5)
	for side in [-1,1]:f.rod(Vector3(-4.,1.43,.745),Vector3(-4.+side*.29,1.8,.688),.009,BLACK)
	light_stand(f,-2.99,.593,.739)
	plant(f,-5.49,0,1.,1.02)
	# Standing fan, cage ribs, blades and motor.
	var center=Vector3(-2.22,1.17,1.02)
	f.cyl(-2.22,.046,1.02,.405,.081,JADE)
	f.cyl(-2.22,.586,1.02,.045,1.09,"a2b7ab",3)
	f.hoop(center.x,center.y,center.z,.61,JADE,Vector3(PI/2,0,0))
	for i in 16:
		var r=Vector3(cos(i*PI/8),sin(i*PI/8),0)
		f.rod(center+Vector3.BACK*.065,center+r*.287,.008,"9baa96")
		if i%4==0:f.ball(center.x+r.x*.147,center.y+r.y*.147,center.z,.115+absf(r.x)*.12,.115+absf(r.y)*.12,.03,JADE)
	f.ball(-2.22,1.17,1.09,.132,.132,.083,"c9c0a3")
	for i in 3:
		cut.trim(-4.48+i*.56,2.18,.434,.45,.54,.056,WALNUT,1)
		cut.trim(-4.48+i*.56,2.18,.466,.381,.461,.016,LINEN)
		cut.trim(-4.48+i*.56,2.18,.481,.30,.352,.018,["8b806b","647775","926451"][i])

static func bedroom(f):
	cupboard(f,-2.605,-5.47,1.42,2.19,.72,"80563a")
	f.box(-4.535,.235,-4.13,2.03,.395,2.68,WALNUT,1)
	f.soft(-4.535,.5,-4.13,2.02,.32,2.64,LINEN)
	f.box(-4.535,.632,-5.5,2.06,1.20,.106,OAK,1)
	for dx in [-1,1]:
		f.form("pillow",-4.535+dx*.46,.764,-5.108,.872,.262,.538,"eee3c9",6,dx*.079)
		f.trim(-4.535+dx*.5,.968,-5.43,.926,.419,.045,WALNUT,1)
		f.trim(-4.535+dx*.5,.968,-5.401,.86,.354,.02,OAK,1)
	for x in [-5.55,-3.52]:
		f.cyl(x,.649,-5.51,.11,1.293,WALNUT,1)
		f.ball(x,1.327,-5.51,.143,.147,.143,OAK,1)
	f.form("quilt",-4.54,0.,-3.614,1.,1.,1.,"d5b894",f.BROCADE)
	cupboard(f,-3.08,-4.604,.62,.53,.62,OAK)
	light_stand(f,-3.08,.59,-4.604)
	cupboard(f,-4.9,-.436,1.54,.895,.49,WALNUT)
	plant(f,-5.3,.95,-.43,.58)
	for i in 4:f.box(-4.55,.98+i*.047,-.44,.36,.046,.245,["a0704c","557575","b3a588","89554e"][i],0,i*.071)
	f.soft(-3.,.06,-3.47,.23,.12,.38,"ae916d",.32)
	f.soft(-2.7,.06,-3.27,.23,.12,.38,"ae916d",.22)

static func treads(f,S):
	for j in S.STEPS:
		var h=S.H/S.STEPS
		var run=S.RUN/S.STEPS
		var z=S.LOWER-(j+.5)*run
		f.box(.76,h*(j+.5),z,1.718,h,run+.002,"aaa594",7)
		f.box(.76,h*(j+1)-.022,z+run*.43,1.713,.044,.044,"cdc5ad")
		f.box(.76,h*(j+.5)-.056,z,1.64,.194,run-.006,"827e71")

static func worn_stairs(f,S):
	# Missing paint and exposed aggregate sit on the vertical nosing,
	# never on top of the horizontal contact patch.
	var run=S.RUN/S.STEPS
	var rise=S.H/S.STEPS
	var scuffs=f.group("WornNosing")
	for j in S.STEPS:
		var z=S.LOWER-j*run+.0024
		var y=rise*(j+1)
		for i in 5:
			var t=(j+4)*31+i*73
			var x=.81+.586*sin(t*1.47)
			var back=y-.013-.008*cos(t*.2)
			var width=.021+.036*absf(sin(t*.589))
			scuffs.trim(x,back,z+.0005,width,.008,.0015,"827769",0,.009)
			scuffs.trim(x-width*.14,back+.003,z+.0013,width*.51,.005,.0012,"b5aa92",0)
			scuffs.ball(x+width*.6,back-.004,z+.0009,.008,.006,.0014,"74675a")
		for edge in [-.028,1.549]:
			scuffs.rod(Vector3(edge,y-.021,z),Vector3(edge,y-.021,z+.0034),.012,"686659",3)
		# Short scuffed arcs on the riser, broken where the heel missed.
		if j%3!=1:
			var start=.24+.86*fmod(j*.618,.93)
			for k in 4:
				var p=Vector3(start+k*.027,y-.102+sin(j+k*.4)*.015,z-.0008)
				scuffs.rod(p,p+Vector3(.023,.005*cos(j+k*.4),0.),.003+.002*(k%2),"7a7469")

static func planks(f):
	for j in 52:
		for side in [-1,1]:
			var w=4.316 if side<0 else 4.012
			var cx=-3.811 if side<0 else 3.907
			var d=w*(.26+.49*float((j*11+5)%17)/17.)
			var z=-5.88+j*.23
			var colors=["76503b","906547","81563d","8c5e41","956b4d","734f3a"]
			f.box(cx-w*.5+d*.5,0,z,d-.005,.018,.226,colors[j%6],1)
			f.box(cx+d*.5,0,z,w-d-.004,.018,.226,colors[(j+3)%6],1)

static func dining(f):
	cupboard(f,4.6,.736,2.05,.89,.59,"714836")
	plant(f,5.2,.945,.75,.75)
	f.cyl(4.18,1.085,.76,.235,.28,"a9b8a4")
	f.cyl(4.18,1.242,.76,.25,.052,f.BRASS,3)
	setting(f)

static func rails(f):
	for j in 3:f.trim(3.71,.802,5.829+.049*j,3.318,.019,.016,"666055",3)

static func setting(f):
	four_legs(f,3.95,2.46,1.55,.78,1.04,WALNUT)
	# Recessed aprons tenon into the inner faces of the four legs.
	for side in [-1,1]:
		f.trim(3.95,.721,2.46+side*.445,1.331,.097,.031,WALNUT,1)
		f.trim(3.95+side*.70,.721,2.46,.031,.097,.821,WALNUT,1)
		for across in [-1,1]:
			f.rod(Vector3(3.95+across*.7,.721,2.46+side*.479),Vector3(3.95+across*.7,.721,2.46+side*.481),.014,OAK,1)
	f.trim(3.95,.8085,2.46,1.56,.079,1.05,OAK,1)
	f.form("linen",3.95,.851,2.46,1.,1.,1.,"eedabe",f.CHECK)
	tableware(f,3.95,.8534,2.46)
	# A teaspoon, its hollow end and crumbs left at the used place setting.
	f.rod(Vector3(3.447,.858,2.681),Vector3(3.599,.858,2.73),.008,"acaba2",3)
	f.form("bowl",3.427,.853,2.674,.059,.013,.037,"9a9da0",3,.31)
	for i in 14:
		var uv=Vector2(3.72+.063*cos(i*2.73),2.701+.041*sin(i*.7))
		var y=.851+.0024*sin(24.*(uv.x-3.95)+12.*(uv.y-2.46))
		f.ball(uv.x,y+.0013,uv.y,.003+i%4*.001,.003,.005,"c79b66")
	for sign in [-1,1]:
		var chair=f.group("DiningChair",Vector3(3.93+.25*sign,0,2.46+sign*.83),(.16 if sign==1 else PI-.12))
		four_legs(chair,0,0,.49,.445,.49,WALNUT)
		chair.soft(0,.454,0,.52,.077,.52,"957352")
		for j in 5:chair.cyl(-.2+j*.1,.717,.214,.036,.539,WALNUT,1)
		chair.box(0,.965,.214,.483,.087,.065,OAK,1)

static func kitchen(f):
	f.trim(5.322,1.,-5.37,.89,2.,.92,"b0b3a5",8)
	for y in [.686,1.62]:
		f.trim(5.322,y,-4.897,.89,1.28 if y<1 else .532,.083,"c7c8b7",8)
		f.cyl(4.995,y,-4.819,.041,.315,BLACK,3)
	for i in 3:
		var x=2.52+.906*i
		cupboard(f,x,-5.454,.89,.849,.752,"597266")
		f.box(x,.918,-5.451,.905,.069,.774,"c6c8b7",2)
		f.box(x,2.15,-5.676,.892,.823,.429,JADE,1)
		for j in [-1,1]:
			f.box(x+j*.22,2.15,-5.45,.413,.78,.05,"859685",1)
			f.cyl(x+j*.064,2.,-5.403,.021,.162,f.BRASS)
	f.box(2.55,.96,-5.46,.65,.021,.452,BLACK,3)
	f.box(2.55,.966,-5.46,.58,.02,.395,"838f86",3)
	f.rod(Vector3(2.62,.96,-5.73),Vector3(2.62,1.243,-5.73),.042,"a5b5b2")
	f.rod(Vector3(2.62,1.243,-5.73),Vector3(2.62,1.243,-5.49),.042,"a5b5b2")
	f.cyl(3.718,1.156,-5.426,.347,.193,BLACK,3)
	f.cyl(3.718,1.267,-5.426,.37,.04,"99a7a4",3,true)
	f.ball(3.718,1.312,-5.426,.075,.056,.075,BLACK)
	for i in 4:
		f.cyl(4.14+i*.167,1.098,-5.559,.115,.294,[RED,JADE,OAK,"d4ba73"][i])
		f.cyl(4.14+i*.167,1.269,-5.559,.065,.054,WALNUT)
	f.box(3.42,1.726,-5.448,2.56,.039,.06,"f4e4ae",5)
	f.light(Vector3(3.49,1.59,-4.9),"ffe6b1",1.23,3.48)
	f.light(Vector3(4.174,2.463,2.362),"ffd49b",1.45,4.11,true)

static func washroom(f,cut):
	f.box(4.04,.01,-1.22,3.792,.02,2.875,"b0bcb2",2)
	f.box(5.35,.405,-2.02,.78,.805,.671,"a7bdb1")
	f.soft(5.35,.861,-2.014,.85,.186,.72,LINEN)
	f.ball(5.35,.947,-2.,.507,.023,.432,"799290")
	cut.box(5.35,1.66,-2.674,1.217,1.091,.055,"7f9d99",3)
	f.cyl(5.3,.205,-.468,.414,.412,LINEN)
	f.ball(5.3,.417,-.543,.492,.29,.717,LINEN)
	f.hoop(5.3,.56,-.52,.456,LINEN)
	f.soft(5.3,.687,-.087,.599,.688,.24,LINEN)
	f.rod(Vector3(3.667,2.18,-2.56),Vector3(3.667,2.18,.1),.036,BLACK)
	f.form("curtain",3.667,1.225,-1.849,1.58,1.85,.211,"98b5af",6,PI/2.)
	for x in [-2.557,.095]:f.cyl(3.667,1.095,x,.028,2.19,BLACK,3)
	for i in 8:f.hoop(3.667,2.157,-2.473+.162*i,.09,f.BRASS,Vector3(0,0,PI/2.))
