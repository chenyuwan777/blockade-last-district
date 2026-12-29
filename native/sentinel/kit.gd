extends "res://hold/solids.gd"
const NIGHT="282c29"
const WEB="5b5b40"
const TAN="847855"
const EDGE="a29774"
const BLACK="161c1c"
const ALLOY="5d6159"
const OPTIC="233d42"
const STRAP="494a32"
const GRAY="73705b"
static var finishes={}
var pivot

func finish():
	super.finish()
	for node in get_children():
		if node is MultiMeshInstance3D:
			var code=node.material_override.get_shader_parameter("finish")
			if not finishes.has(code):
				var mat=ShaderMaterial.new()
				mat.shader=preload("res://sentinel/kit.gdshader")
				mat.set_shader_parameter("type_id",code)
				finishes[code]=mat
			node.material_override=finishes[code]

func band(points:Array,width:float,thick:float,axis:Vector3,tint:String):
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		var y=a.direction_to(b)
		var z=axis.cross(y).normalized()
		var x=y.cross(z)
		add_piece("bevel",(a+b)*.5,Vector3(width,a.distance_to(b)+.002,thick),tint,6,Basis(x,y,z))
		for s in [-1,1]:
			var d=x*(width*.393*s)+z*thick*.51
			rod(a+d,b+d,.00086,EDGE,6)

func wire(points:Array,width:float,tint:String):
	for j in range(1,points.size()):
		rod(points[j-1],points[j],width,tint,0)
		ball(points[j].x,points[j].y,points[j].z,width,width,width,tint)

func fastener(pos:Vector3,axis:Vector3,d:float):
	rod(pos-axis*.001,pos+axis*.001,d,NIGHT)
	rod(pos+axis*.001,pos+axis*.0016,d*.69,ALLOY)
	rod(pos+axis*.0016,pos+axis*.002,d*.34,BLACK)

func headwear(gunner=false,engineer=false,medic=false):
	# Binding follows the same physical rim as the measured shell.
	for side in [-1,1]:
		var s=float(side)
		for i in 12:
			var a=s*(.35+i*.185)
			var x=.105*sin(a)
			var z=.134*cos(a)-.022
			var y=1.722+.026*cos(a)+.014*sin(a)*sin(a)+.007*cos(2*a)
			fastener(Vector3(x,y+.012,z),Vector3(sin(a),0,cos(a)),.0082)
		var rail=group("SideRail",Vector3(.103*s,1.748,-.019))
		rail.trim(0,0,0,.012,.026,.118,WEB,0)
		rail.trim(s*.005,.001,-.002,.008,.015,.111,NIGHT,3)
		for k in 10:rail.box(.011*s,.002,-.043+k*.0095,.006,.014,.0059,GRAY,3)
		for z in [-.051,.05]:rail.fastener(Vector3(.012*s,0,z),Vector3(s,0,0),.011)
		if gunner or engineer or medic:
			# Individual identification tape wrapped across each rail keeper.
			var tab=rail.group("MedicTape" if medic else "EngineerTape" if engineer else "GunnerTape",Vector3(.015*s,.001,-.018))
			tab.trim(0,0,0,.005,.029,.039,"898c60" if medic else "a4704d" if engineer else "677e81",6)
			for z in [-.016,.016]:tab.trim(.0027*s,0,z,.001,.028,.0012,"9aa5a0",6)
		# Acoustic cup, foam pad, yoke, independent hinge screws.
		var can=group("EarSeal",Vector3((.106 if gunner else .101)*s,1.673,-.027),-.09*s)
		can.add_piece("round",Vector3.ZERO,Vector3(.042,.105,.087),BLACK,0,Basis.IDENTITY)
		can.add_piece("round",Vector3(s*.016,.0,-.004),Vector3(.025,.096,.077),WEB,0,Basis.IDENTITY)
		can.add_piece("round",Vector3(s*.029,.0,-.002),Vector3(.012,.067,.061),STRAP,0,Basis.IDENTITY)
		for z in [-.029,.023]:
			can.wire([Vector3(.012*s,.069,z*.45),Vector3(.033*s,.045,z),Vector3(.035*s,.0,z)],.0036,"727267")
			can.fastener(Vector3(.035*s,.0,z),Vector3(s,0,0),.012)
		for j in 6:can.box(.036*s,.014-.005*j,-.006,.002,.002,.025,NIGHT,3)
		# Flexible harness routed outside the cheek and the jaw.
		var strap=[Vector3(s*.088,1.749,.036),Vector3(s*.074,1.699,.031),Vector3(s*.070,1.639,.034),Vector3(s*.062,1.611,.035),Vector3(s*.055,1.598,.036),Vector3(s*.041,1.579,.038),Vector3(s*.021,1.564,.049)]
		if gunner:
			# Chen has a shorter chin. Follow the jaw at the rear edge
			# of the 16 mm strap, with room for the beard and jaw motion.
			strap[1]=Vector3(s*.070,1.699,.031)
			strap[2]=Vector3(s*.066,1.639,.034)
			strap[4]=Vector3(s*.052,1.599,.036)
			strap[5]=Vector3(s*.041,1.591,.038)
			strap[6]=Vector3(s*.021,1.577,.049)
		band(strap,.016,.004,Vector3(0,0,s),WEB)
		band([Vector3(s*.061,1.607,.029),Vector3(s*.079,1.625,-.035),Vector3(s*.077,1.671,-.088),Vector3(s*.073,1.708,-.102)],.013,.004,Vector3.UP,STRAP)
		trim(s*.063,1.614,.032,.012,.023,.027,NIGHT,3)
		trim(s*.069,1.614,.032,.003,.014,.017,TAN,0)
		wire([Vector3(s*.133,1.683,-.043),Vector3(s*.139,1.71,-.067),Vector3(s*.123,1.752,-.081),Vector3(s*.09,1.76,-.103)],.004,BLACK)
	var cup_lift=.013 if gunner else .005 if engineer else .007 if medic else 0.
	soft(0,1.561+cup_lift,.048,.051,.012,.026,STRAP)
	for i in 7:
		var a=(i-3)*.19
		add_piece("round",Vector3(.051*sin(a),1.611+cup_lift-.051*cos(a),.053),Vector3(.011,.011,.027),STRAP,6,Basis(Vector3.BACK,a))
	wire([Vector3(-.136,1.671,-.02),Vector3(-.133,1.653,.049),Vector3(-.107,1.63,.098),Vector3(-.054,1.621,.118)],.0045,NIGHT)
	add_piece("round",Vector3(-.046,1.621,.118),Vector3(.035,.017,.018),BLACK,6,Basis(Vector3.UP,-.24))
	# Back ballast, retention laces and bridge mounting block.
	soft(0,1.736,-.15,.112,.069,.036,STRAP)
	for s in [-1,1]:
		trim(s*.036,1.737,-.169,.018,.071,.004,TAN,6)
		var line=[]
		for j in 27:
			var a=.16+j/26.*(PI-.239)
			line.append(Vector3(s*(.049+.018*sin(a)),1.744+.09*sin(a)-.014*(1.-cos(a)),.117*cos(a)-.02))
		wire(line,.0032,"4e503c")
	trim(0,1.776,.103,.067,.058,.017,TAN,3)
	trim(0,1.777,.114,.048,.042,.012,ALLOY,3)
	for x in [-.025,.025]:
		for y in [1.755,1.794]:fastener(Vector3(x,y,.112),Vector3.BACK,.007)
	trim(0,1.779,.135,.034,.026,.036,NIGHT,3)
	rod(Vector3(-.026,1.773,.154),Vector3(.026,1.773,.154),.019,ALLOY)
	pivot=group("OpticalBridge",Vector3(0,1.773,.154))
	pivot.optics()
	for side in [-1,1]:
		# The visible underside is lined with a fitted foam brow pad.
		for j in 9:
			var a=side*(.075+j*.134)
			var y=1.722+.026*cos(a)+.014*sin(a)*sin(a)+.007*cos(2*a)
			add_piece("round",Vector3(.085*sin(a),y+.007,.114*cos(a)-.022),Vector3(.019,.026,.024),NIGHT,6,Basis(Vector3.UP,a))
		fastener(Vector3(.026*side,1.773,.154),Vector3(side,0,0),.014)
		for i in 4:trim(side*.019,1.762+i*.009,.123,.005,.003,.006,TAN,3)

func optics():
	# All parts are cosmetic and move together about one physical hinge.
	trim(0,-.028,.004,.026,.062,.017,"595c4e",3)
	trim(0,-.052,.006,.081,.017,.026,NIGHT,3)
	for i in 6:box(0,-.009*i,.013,.023,.003,.004,BLACK,3)
	for x in [-.009,.009]:
		fastener(Vector3(x,-.024,-.006),Vector3.FORWARD,.007)
	for side in [-1,1]:
		var x=side*.032
		trim(x,-.059,.006,.019,.019,.033,WEB,3)
		var pod=group("OpticPod",Vector3(x,-.077,.012))
		for step in [[-.052,-.038,.039,BLACK],[-.038,-.027,.034,GRAY],[-.027,.012,.046,NIGHT],[.012,.028,.042,WEB],[.028,.057,.044,BLACK],[.057,.065,.048,NIGHT]]:
			pod.rod(Vector3(0,0,step[0]),Vector3(0,0,step[1]),step[2],step[3],0)
		for z in [-.048,-.042,-.032,-.013,.011,.024,.049,.06]:
			pod.hoop(0,0,z,.049 if z>.0 else .044,ALLOY,Vector3(PI/2.,0,0))
		for k in 32:
			var a=TAU*k/32.
			pod.capsule_ridge(a)
		for r in [.035,.039,.042]:pod.hoop(0,0,.066,r,NIGHT,Vector3(PI*.5,0,0))
		pod.rod(Vector3(0,0,.065),Vector3(0,0,.066),.036,OPTIC,8)
		pod.ball(0,0,.066,.035,.035,.012,"294758",8)
		pod.rod(Vector3(0,0,-.053),Vector3(0,0,-.052),.029,BLACK,3)
		pod.hoop(0,0,-.053,.033,GRAY,Vector3(PI*.5,0,0))
		pod.hoop(0,0,-.054,.028,NIGHT,Vector3(PI*.5,0,0))
		pod.ball(0,0,-.053,.025,.025,.012,"173438",8)
		pod.rod(Vector3(0,0,-.009),Vector3(.034*side,0,-.009),.024,STRAP)
		pod.fastener(Vector3(.034*side,0,-.009),Vector3(side,0,0),.016)

func capsule_ridge(a):
	var pt=Vector3(cos(a)*.0226,sin(a)*.0226,0)
	rod(pt+Vector3.BACK*.03,pt+Vector3.BACK*.049,.0018,GRAY,0)

func buckle(x,y,z,w,h):
	for s in [-1,1]:
		trim(x+w*.421*s,y,z,.005,h,.006,NIGHT,3)
		trim(x,y+h*.415*s,z,w,.006,.006,NIGHT,3)
	trim(x,y,z,w,.006,.007,BLACK,3)

func engineer_kit():
	var bag=group("EngineerTools",Vector3(.168,.996,-.033),1.38)
	bag.soft(0,0,0,.177,.145,.067,STRAP)
	for x in [-.066,-.014,.045]:
		bag.trim(x,.021,.038,.029,.125,.014,WEB,6)
		bag.ball(x,-.009,.049,.008,.008,.005,ALLOY,3)
	# Folding rule, looped hammer and short pliers in individual keepers.
	for i in 5:
		bag.trim(-.068+i*.006,.054,.029,.005,.135,.013,"aa905c",6)
		bag.ball(-.068+i*.006,.112,.037,.003,.003,.001,NIGHT,3)
	bag.rod(Vector3(.051,-.104,.034),Vector3(.051,.106,.034),.021,"866446",1)
	bag.trim(.052,.104,.034,.109,.029,.028,"454e4c",3)
	bag.trim(.002,.104,.034,.013,.034,.033,ALLOY,3)
	for side in [-1,1]:
		bag.rod(Vector3(-.014,.025,.03),Vector3(-.014+.018*side,.119,.03),.012,"995c36",6)
		bag.trim(.068*side,.01,-.031,.024,.172,.024,TAN,6)
	bag.buckle(-.014,-.033,.043,.031,.024)
	return bag

func gunner_pouch():
	# A broad canvas belt pouch with a bound flap and twin pull tabs.
	var bag=group("GunnerPouch",Vector3(0,.977,.168))
	bag.soft(0,0,0,.28,.15,.119,STRAP)
	bag.soft(0,.045,.056,.277,.073,.022,WEB)
	for j in 2:
		var y=.015+j*.004
		bag.rod(Vector3(-.128,y,.067),Vector3(.128,y,.067),.0014,EDGE,6)
	for s in [-1,1]:
		var x=.088*s
		bag.trim(x,.007,.068,.029,.143,.005,"676444",6)
		bag.buckle(x,-.013,.073,.04,.034)
		bag.trim(x,-.046,.073,.023,.032,.005,"677e81",6)
		bag.rod(Vector3(.138*s,-.06,.04),Vector3(.138*s,.062,.04),.0036,TAN,6)
		bag.trim(x,.051,-.057,.036,.121,.021,STRAP,6)
		bag.fastener(Vector3(x,.055,.071),Vector3.BACK,.009)
	return bag

func plate(shoulder_pocket=false):
	var center_pouch
	# Padded carrier with a shaped yoke, split waist and side adjustment.
	for sign in [-1,1]:
		var panel=group("Carrier",Vector3(0,1.287,.127 if sign==1 else -.165),0. if sign==1 else PI)
		panel.soft(0,0,.0,.346,.316,.073,WEB)
		if shoulder_pocket and sign==1:
			# Let the right recoil pad replace the raised top right corner.
			panel.soft(.061,.139,-.006,.155,.089,.069,WEB)
			panel.soft(-.082,.116,-.011,.123,.051,.059,WEB)
		else:panel.soft(0,.139,-.006,.277,.089,.069,WEB)
		for x in [-.136,.136]:panel.trim(x,.018,.037,.008,.241,.006,STRAP,6)
		for i in 7:
			var y=-.12+i*.039
			panel.trim(0,y,.04,.294,.024,.007,STRAP,6)
			for j in 8:
				var x=(j-3.5)*.037
				panel.trim(x,y,.044,.003,.022,.002,GRAY,6)
		for j in [-1,1]:
			panel.trim(j*.122,-.052,.048,.033,.204,.007,TAN,6)
			panel.buckle(j*.122,.039,.057,.043,.034)
		if sign<0:
			panel.soft(0,-.029,.084,.242,.266,.118,"55573d")
			panel.soft(0,-.06,.142,.194,.154,.054,WEB)
			for dx in [-.079,.079]:
				panel.trim(dx,-.017,.17,.021,.22,.009,STRAP,6)
				panel.buckle(dx,-.009,.176,.036,.024)
		else:
			panel.trim(0,.112,.049,.176,.042,.007,"33392a",6)
			for j in 3:
				var pouch=panel.group("UtilityPouch",Vector3((j-1)*.082,-.086,.071))
				if j==1:center_pouch=pouch
				pouch.soft(0,0,0,.081,.154,.068,WEB if j!=1 else "666444")
				pouch.soft(0,.047,.036,.078,.061,.011,TAN)
				pouch.trim(0,-.012,.04,.022,.115,.004,STRAP,6)
				pouch.ball(0,.02,.044,.012,.012,.004,NIGHT,3)
				for k in [-1,1]:
					pouch.box(k*.034,-.017,.035,.002,.106,.002,"908566",6)
	for s in [-1,1]:
		band([Vector3(s*.123,1.405,.151),Vector3(s*.136,1.463,.112),Vector3(s*.146,1.507,.047),Vector3(s*.153,1.522,-.029),Vector3(s*.15,1.517,-.123),Vector3(s*.118,1.384,-.186)],.068,.016,Vector3.RIGHT,WEB)
		band([Vector3(s*.133,1.452,.102),Vector3(s*.142,1.484,.056),Vector3(s*.15,1.501,-.025),Vector3(s*.144,1.478,-.115)],.059,.042,Vector3.RIGHT,STRAP)
		for j in 8:
			var t=j/7.
			for side in [-1,1]:
				var pos=Vector3(s*(.135+t*.011)+side*.025,1.464+t*.044,.119-.067*t)
				rod(pos,pos+Vector3(0,.0032,-.005),.00114,EDGE,6)
		for y in [1.449,1.476,1.49]:
			var z=.165-(y-1.449)*.93
			add_piece("round",Vector3(s*(.158 if s<0 and shoulder_pocket else .13),y,z-.024),Vector3(.073,.016,.012),STRAP,6,Basis(Vector3.RIGHT,-.687))
		var u=-.158 if s<0 and shoulder_pocket else s*.131
		trim(u,1.436,.15,.043,.092,.011,TAN,6)
		buckle(u,1.439,.161,.056,.035)
		soft(s*.157,1.212,-.023,.053,.153,.283,STRAP)
		for i in 3:trim(s*.184,1.171+.04*i,-.023,.009,.022,.233,TAN,6)
	soft(-.151,1.376,.18,.064,.08,.024,NIGHT)
	for i in 6:trim(-.15,1.353+.008*i,.194,.045,.003,.003,GRAY,3)
	wire([Vector3(-.178,1.39,.188),Vector3(-.185,1.445,.152),Vector3(-.161,1.493,.103),Vector3(-.152,1.523,.024),Vector3(-.145,1.53,-.024),Vector3(-.151,1.527,-.103),Vector3(-.136,1.453,-.166),Vector3(-.096,1.395,-.203)],.0057,BLACK)
	for x in [-.145,.145]:
		for j in 6:
			rod(Vector3(x-.019,1.504-j*.003,.054+j*.005),Vector3(x+.019,1.504-j*.003,.054+j*.005),.0017,NIGHT,6)
		add_piece("bevel",Vector3(x,1.501,.076),Vector3(.057,.026,.013),NIGHT,3,Basis(Vector3.RIGHT,-.957))
		add_piece("round",Vector3(x,1.509,.081),Vector3(.041,.014,.008),GRAY,6,Basis(Vector3.RIGHT,-.957))
	# Route the radio lead under the webbing keeper.
	trim(-.153,1.527,.024,.021,.018,.022,STRAP,6)
	# Rounded keeper on the padded right shoulder. The moving loop is
	# 30 mm wide and runs under the bridge with two millimetres of play.
	for x in [-.173,-.133]:
		trim(x,1.534,-.029,.005,.028,.024,BLACK,6)
		rod(Vector3(x,1.545,-.043),Vector3(x,1.545,-.015),.003,EDGE,6)
	trim(-.153,1.548,-.029,.045,.005,.023,STRAP,6)
	for z in [-.038,-.020]:trim(-.153,1.551,z,.036,.0014,.0014,EDGE,6)
	return center_pouch

func pocket(s):
	var panel=group("Cargo",Vector3(s*.186,.761,-.055),s*1.54)
	panel.soft(0,0,0,.151,.173,.052,STRAP)
	panel.soft(0,.067,.03,.154,.061,.013,WEB)
	for x in [-.045,.045]:
		panel.trim(x,.044,.037,.019,.071,.005,TAN,6)
		panel.ball(x,.032,.041,.012,.012,.004,NIGHT,3)

func boot(s):
	var x=s*.091
	var prev=[]
	for k in 7:
		var y=.106+k*.0184
		var z=[.112,.055,.026,.009,.004,-.003,-.011][k]
		var pair=[]
		for j in [-1,1]:
			var p=Vector3(x+.0275*j,y,z)
			pair.append(p)
			hoop(p.x,y,z,.011,BRASS,Vector3(PI*.5,0,0))
			if k:rod(prev[1 if j<0 else 0],p,.0049,NIGHT,6)
		prev=pair
	for j in 12:trim(x,.009,-.142+j*.025,.107,.014,.015,BLACK,0)
