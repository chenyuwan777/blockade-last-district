extends RefCounted
## Lived-in details. Wall fixtures belong to the same cutaway as their supports.
const WOOD="6a442f"
const CREAM="e0d0ad"
const COPPER="a06b45"
const BLACK="303732"
const JADE="56756a"
const PALETTE=["82362f","b18c56","496c68","4b5960","947459","7e6647","a19977"]

static func build(f,wall):
	var home=f.group("Household")
	books(home,-5.155,.597,.742,5)
	books(home,-2.847,2.25,-5.44,4)
	vase(home,-2.186,2.25,-5.48,"adc4b1",.42)
	alarm(home,-3.063,.583,-4.376)
	console(home)
	storage(home)
	art(wall)
	cooking(home)
	washing(home,wall)
	defense(f.group("PostSupplies"))

static func books(f,x,y,z,count):
	for i in count:
		var h=.251+.031*cos(i*1.57)
		f.trim(x+i*.057,y+h*.5,z,.052,h,.196,PALETTE[i%7],6)
		for t in [.15,.21,.82]:f.box(x+i*.057,y+t*h,z+.099,.049,.007,.004,CREAM)
		f.box(x+i*.057,y+h-.018,z-.012,.038,.031,.155,"ccc0a3")

static func vase(f,x,y,z,color,h):
	f.form("pitcher",x,y,z,h*.62,h,h*.62,color)
	for j in 9:
		var tip=Vector3(x+.153*sin(j*4.),y+h+.24+.163*sin(j*1.17),z+.128*cos(j*4.))
		f.rod(Vector3(x,y+.84*h,z),tip,.007,"6d7244",1)
		for k in 4:
			var a=k*1.57+j*.28
			f.ball(tip.x+.019*cos(a),tip.y+.006*sin(k),tip.z+.019*sin(a),.036,.029,.035,["deb466","c8764e","ede1b6"][j%3])

static func alarm(f,x,y,z):
	for k in [-1,1]:
		f.rod(Vector3(x+.073*k,y+.008,z),Vector3(x+.035*k,y+.056,z),.017,BLACK)
		f.ball(x+.079*k,y+.206,z,.085,.053,.067,COPPER,3)
	clock(f,x,y+.122,z,.21)

static func clock(f,x,y,z,d):
	f.rod(Vector3(x,y,z-.045),Vector3(x,y,z),d,WOOD,1)
	f.rod(Vector3(x,y,z),Vector3(x,y,z+.008),d*.88,CREAM,0)
	f.hoop(x,y,z+.008,d*.96,"917245",Vector3(PI/2.,0,0))
	for i in 12:
		var dir=Vector3(sin(i*PI/6),cos(i*PI/6),0.)
		var p=Vector3(x,y,z+.016)
		f.rod(p+dir*d*.329,p+dir*d*.388,d*.021,BLACK)
	f.rod(Vector3(x,y,z+.017),Vector3(x+.248*d,y+.174*d,z+.017),d*.026,BLACK)
	f.rod(Vector3(x,y,z+.019),Vector3(x-.114*d,y-.145*d,z+.019),d*.043,BLACK)

static func console(f):
	# Books, a spare battery and a radio on the lower shelf.
	f.trim(-3.64,.157,2.05,1.242,.044,.61,WOOD)
	for i in 3:
		f.trim(-3.71,.205+i*.044,2.05,.392,.041,.269,PALETTE[i+2],6,.056*i)
		f.box(-3.71,.205+i*.044,2.063,.372,.03,.263,CREAM,0,.056*i)
	f.trim(-3.273,.264,2.04,.225,.16,.163,BLACK,3)
	for i in 9:f.box(-3.358+i*.014,.266,2.124,.006,.116,.006,"8b8b79",3)
	for i in 2:f.ball(-3.201,.24+i*.058,2.124,.035,.035,.018,"b5ae95",3)
	f.rod(Vector3(-3.222,.319,2.01),Vector3(-3.059,.416,2.01),.006,CREAM)
	# A short tea tray beside the chairs.
	f.trim(4.67,.97,.71,.443,.046,.372,WOOD)
	f.form("pitcher",4.68,.993,.71,.17,.204,.17,"bd7547")
	f.hoop(4.779,1.105,.71,.105,COPPER,Vector3(PI*.5,0,0))
	f.rod(Vector3(4.612,1.084,.71),Vector3(4.533,1.176,.71),.033,COPPER,8)
	f.cyl(4.68,1.211,.71,.103,.021,WOOD)
	for x in [4.56,4.764]:f.form("cup",x,.994,.839,.071,.069,.071,CREAM)
	vase(f,3.826,.95,.725,"809c90",.313)

static func storage(f):
	var desk=f.group("WritingDesk",Vector3(-5.32,0,5.476),PI)
	desk.trim(0,.759,0,1.032,.071,.563,WOOD)
	for x in [-.441,.441]:
		for z in [-.206,.206]:desk.trim(x,.388,z,.065,.766,.068,WOOD)
	desk.trim(0,.636,0,.843,.173,.441,"84573a")
	desk.ball(0,.638,.241,.048,.046,.041,"b49657",3)
	books(desk,-.446,.799,-.12,5)
	for i in 4:desk.box(.045,.801+i*.003,.079,.225,.003,.291,CREAM,0,.061*i)
	desk.rod(Vector3(-.08,.826,.17),Vector3(.133,.826,.084),.009,"7b432c",1)
	desk.form("cup",.308,.799,.031,.092,.111,.092,"889d89")
	for i in 4:desk.rod(Vector3(.308,.83,.031),Vector3(.262+.029*i,1.043+.027*sin(i),.051),.012,PALETTE[i],1)
	# A small chest and folded laundry below the bedroom window.
	f.trim(-4.218,.237,-2.023,1.274,.407,.519,"826040")
	f.trim(-4.218,.459,-2.023,1.299,.067,.54,WOOD)
	for x in [-4.7,-3.763]:
		f.box(x,.238,-1.754,.069,.409,.023,"5f5747",3)
		f.trim(x,.418,-1.735,.097,.133,.022,"b19762",3)
	for i in 3:f.soft(-4.493,.53+i*.076,-2.033,.535,.082,.385,["af8678","868d7e","d4c9ad"][i],.04*i)
	f.form("pillow",-3.936,.55,-2.037,.364,.15,.343,"c5b59c",6,.23)

static func art(wall):
	wall.box(-3.761,2.795,.429,4.122,.089,.125,"79634e",1)
	clock(wall,-2.427,2.141,.451,.489)
	# Small relief landscapes framed above the TV.
	for i in 3:
		var x=-4.48+i*.56
		wall.ball(x+.074,2.275,.491,.069,.069,.009,"eac790")
		for k in 3:
			wall.ball(x-.076+.07*k,2.134-.029*k,.495+k*.006,.136,.071+.12*sin(i+k+1.)*.31,.013,["b3a486","8c8c70","484c3b"][k])
		for k in 4:
			var px=x-.102+.046*k
			wall.rod(Vector3(px,2.039,.514),Vector3(px,2.119+.027*sin(k),.514),.007,"574d35",1)
	wall.box(3.956,1.814,.403,3.915,1.04,.028,"c2b9a2",7)
	wall.trim(4.688,1.688,.597,1.722,.072,.376,WOOD)
	for x in [4.024,5.327]:
		wall.rod(Vector3(x,1.389,.426),Vector3(x,1.663,.741),.025,BLACK)
	books(wall,4.13,1.725,.594,8)
	for x in [4.881,5.172]:
		wall.form("urn",x,1.724,.629,.193,.248,.193,"aeb5a2")
		wall.cyl(x,1.98,.629,.168,.027,WOOD,1)
		wall.ball(x,2.01,.629,.052,.058,.052,WOOD,1)
	clock(wall,3.013,2.026,.475,.446)

static func cooking(f):
	# Enamel backsplash and a two-ring hob.
	f.box(3.433,1.336,-5.818,2.757,.758,.075,"c2c9b4",2)
	f.trim(3.508,.98,-5.421,.929,.056,.55,"3b4742",3)
	for x in [3.262,3.718]:
		f.hoop(x,1.038,-5.426,.376,"1b2324")
		for i in 4:
			var dir=Vector3(sin(i*PI/2.),0,cos(i*PI/2.))
			f.rod(Vector3(x,1.049,-5.426)+dir*.107,Vector3(x,1.049,-5.426)+dir*.205,.017,BLACK)
		f.rod(Vector3(x,.986,-5.161),Vector3(x,.986,-5.119),.068,COPPER)
	f.form("bowl",3.241,1.061,-5.424,.347,.118,.347,BLACK,3)
	f.rod(Vector3(3.097,1.143,-5.387),Vector3(2.897,1.186,-5.25),.036,WOOD,1)
	f.box(5.278,1.677,-4.848,.201,.239,.009,CREAM,6,-.075)
	for j in 3:f.ball(5.225+.171*j,1.78-.105*j,-4.821,.056,.053,.016,PALETTE[j])
	f.trim(5.329,2.13,-5.338,.616,.26,.427,"947355",1)
	for j in 6:f.box(5.329,2.031+.041*j,-5.117,.621,.017,.014,"bf9a69",1)
	for j in 4:
		var x=2.27+.159*j
		f.rod(Vector3(x,1.677,-5.718),Vector3(x,1.385,-5.712),.021,WOOD,1)
		f.ball(x,1.339,-5.712,.083,.122,.03,"929489",3)
	f.rod(Vector3(2.62,1.245,-5.498),Vector3(2.62,1.169,-5.498),.04,"aaafa4")
	f.cyl(2.51,.984,-5.46,.094,.015,BLACK,3)

static func washing(f,wall):
	for x in [4.752,5.948]:
		wall.box(x,1.703,-2.687,.042,1.12,.049,"b8beb0",3)
	for y in [1.129,2.235]:wall.box(5.35,y,-2.684,1.229,.042,.058,"b8beb0",3)
	wall.box(5.321,2.31,-2.603,.781,.049,.083,"f6f4dc",5)
	wall.light(Vector3(5.162,2.168,-2.21),"e1f2f6",.67,2.75)
	f.rod(Vector3(5.34,.935,-2.274),Vector3(5.34,1.12,-2.274),.044,CREAM)
	f.rod(Vector3(5.34,1.119,-2.28),Vector3(5.34,1.119,-2.114),.039,CREAM)
	for i in 3:
		f.form("pitcher",5.031+.093*i,.957,-2.227,.087,.187+.029*i,.087,PALETTE[2+i])
		f.cyl(5.031+.093*i,1.151+.029*i,-2.227,.051,.031,"d3c9b3")
	f.box(2.891,.046,-1.105,1.419,.043,2.439,"799696",2)
	f.cyl(2.602,.076,-1.771,.141,.018,"5b655f",3)
	f.cyl(2.8,1.317,-2.548,.037,2.104,"adad9f",3)
	f.rod(Vector3(2.8,2.361,-2.548),Vector3(2.8,2.361,-2.209),.032,"bfc2af")
	f.cyl(2.8,2.333,-2.209,.203,.053,"919892",3,true)
	f.hoop(2.8,2.307,-2.209,.195,CREAM)
	f.cable(Vector3(2.8,1.015,-2.548),Vector3(3.134,1.663,-2.55),.617,.024,"aeb1a4")
	f.rod(Vector3(2.498,1.04,-2.548),Vector3(3.064,1.04,-2.548),.047,BLACK)
	for x in [2.567,2.997]:f.ball(x,1.04,-2.505,.069,.078,.101,CREAM,8)
	f.soft(4.504,.041,-1.063,.62,.043,.943,"777f73",-.035)

static func utility(f):
	f.trim(.44,1.41,-5.802,.983,.672,.154,"677975",3)
	for j in 3:
		var x=.13+.313*j
		f.trim(x,1.461,-5.701,.268,.447,.075,"a09985",3)
		f.rod(Vector3(x,1.505,-5.661),Vector3(x,1.505,-5.648),.157,CREAM)
		f.box(x,1.391,-5.656,.144,.057,.03,BLACK)
		f.cyl(x,.534,-5.74,.028,1.068,"747369",3)
	f.cable(Vector3(-1.451,2.645,-5.766),Vector3(1.767,2.501,-5.784),.096,.019,"423e32")
	for x in [-1.44,1.689]:
		f.cyl(x,1.346,-5.779,.031,2.657,"6e695c",3)
	for k in 2:
		var x=-.012+k*1.373
		f.box(x,2.403,-5.808,.102,.14,.153,BLACK,3)

static func defense(f):
	# Keep open casements, the stair landing and all four support routes clear.
	for spot in [Vector3(-5.431,.01,1.576),Vector3(5.271,.01,5.427),Vector3(.976,.01,-4.944)]:
		for j in 2:
			var x=spot.x+.053*j
			var y=spot.y+.292*j
			f.trim(x,y+.144,spot.z,.66,.28,.423,"566043",3)
			f.trim(x,y+.268,spot.z,.678,.039,.45,"778064",3)
			for dx in [-.224,.224]:
				f.box(x+dx,y+.144,spot.z+.216,.048,.246,.018,BLACK,3)
				f.box(x+dx,y+.194,spot.z+.231,.073,.065,.016,"b3a884",3)
			for k in 5:f.box(x-.121+k*.059,y+.119,spot.z+.214,.015,.121,.011,"747653",3)
		for k in 3:f.trim(spot.x-.153+k*.113,.629,spot.z,.073,.062,.201,BLACK,3,.15)
