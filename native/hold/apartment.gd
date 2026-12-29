extends Node3D
const S=preload("res://hold/defense.gd")
const CareSpace=preload("res://hold/night/care_space.gd")
const Rail=preload("res://hold/night/stair_rail.gd")
const Solids=preload("res://hold/solids.gd")
const Rooms=preload("res://hold/rooms.gd")
const H=S.H
const CHALK="d1c8af"
const MOSS="718879"
const STEEL="474f4d"
const OAK="865f42"
const CREAM="dfd8bf"
var installed_rails=[]
var scenery
var upstairs
var gate
var gate_light
var shutter_flex=PackedFloat32Array()
var last_strike=-1
var wood_flex=PackedFloat32Array()
const SLATS=22
const SPANS=S.GateSkin.SPANS
const HALF_GATE=S.GateSkin.METAL
var boards=[]
var facades=[]
var ceiling
var ceiling_lights=[]
var crosswall
var interior
var light_rig
var key_light
var shop_front
var lintel
var frame_count=0
# The same partitions are used by cutaways, picking and surface impacts.
var barriers=[]
# Solid above head height. Do not change command picking or ballistics.
var light_headers=[]
func header(node,p,size,color):
	light_headers.append([node,AABB(p-size*.5,size)])
	node.box(p.x,p.y,p.z,size.x,size.y,size.z,color,7)

func barrier(node,p,size):
	barriers.append([node,AABB(p-size*.5,size)])

func screened(a,b):
	for item in barriers:
		var wall=item[0]
		if wall.is_visible_in_tree() and item[1].intersects_segment(wall.to_local(a),wall.to_local(b))!=null:return true
	return false

func build():
	scenery=Solids.new()
	add_child(scenery)
	scenery.name="RiversideApartments"
	shop(scenery.group("GroundFloor"))
	upstairs=scenery.group("SecondFloor",Vector3.UP*H)
	stairs(scenery.group("StairFlight"))
	floorboards(upstairs.group("Slabs"))
	crosswall=upstairs.group("Crosswall")
	interior=upstairs.group("InteriorWalls")
	partitions(upstairs)
	Rooms.furnish(upstairs,crosswall)
	ceiling=upstairs.group("Ceiling")
	ceiling.box(0,3.087,0,12.24,.147,12.24,"ddd1b5",7)
	for x in [-3.85,.137,3.96]:
		ceiling.cyl(x,2.974,2.38,.263,.081,"6c6157",3)
		ceiling.cyl(x,2.912,2.38,.036,.112,STEEL,3)
		ceiling.form("shade",x,2.714,2.38,.377,.168,.377,"fcd39a",5)
	ceiling.light(Vector3(-3.85,2.594,2.38),"ffdda9",1.28,4.65)
	ceiling.light(Vector3(.13,2.576,2.38),"ffe8bb",.89,4.365)
	ceiling.light(Vector3(-4.63,2.678,-3.37),"fbd7ad",.79,4.19)
	for i in 4:
		var side=upstairs.group(["South","West","North","East"][i],Vector3(0,0,6).rotated(Vector3.UP,-PI*.5*i),-PI*.5*i)
		var upper=side.group("UpperWall")
		facades.append(upper)
		var opening=S.SOUTH_OPEN if i==0 else S.WEST_OPEN if i==1 else Vector2(1.6,4.65)
		window_wall(side,upper,opening,true)
		window_wall(side,upper,Vector2(-4.96,-2.14),false)
		barrier(side,Vector3(0,.368,0),Vector3(12.1,.735,.22))
		barrier(upper,Vector3(0,2.79,0),Vector3(12.1,.535,.22))
		side.box(0,.368,0,12.1,.735,.22,CHALK,13)
		side.box(0,.735,0,12.1,.057,.325,CREAM)
		upper.box(0,2.79,0,12.1,.535,.22,CHALK,13)
		upper.box(0,2.79,-.124,12.03,.532,.032,"c4b8a2",7)
		side.box(0,.369,-.121,12.03,.725,.031,"b8ad92",7)
		side.box(0,.086,-.148,12.028,.158,.057,"635241",1)
		for area in [Vector2(-6.,-4.96),Vector2(-2.14,opening.x),Vector2(opening.y,6.)]:
			barrier(upper,Vector3((area.x+area.y)*.5,1.637,0),Vector3(area.y-area.x,1.78,.22))
			upper.box((area.x+area.y)/2.,1.637,0,area.y-area.x,1.78,.22,CHALK,13)
			upper.box((area.x+area.y)/2.,1.637,-.124,area.y-area.x,1.78,.032,"c4b8a2",7)
		if i==0 or i==1:
			ac_unit(side,-1.08,-.29)
			drain(side,5.708)
			Rooms.plant(side,-3.9,.772,-.076,.48)
		if i==2:
			var panel=upper.group("MeterPanel",Vector3(0,0,-6),PI)
			preload("res://hold/household.gd").utility(panel)
			panel.box(.69,2.398,-5.789,1.344,.091,.121,"ffdb9f",5)
			side.light(Vector3(-.69,2.25,-.89),"ffe2bb",1.18,4.8)
			# The north service window has a frosted upper pane behind the high cupboards.
			upper.box(-3.55,2.105,-.11,2.849,.855,.043,"7d9388",8)
			upper.rod(Vector3(1.39,2.65,-.208),Vector3(4.892,2.65,-.208),.034,OAK,1)
			for x in [1.851,4.396]:
				upper.form("curtain",x,1.651,-.211,.804,1.912,.17,"d5c3a0",6)
				for j in 6:upper.hoop(x-.286+j*.105,2.624,-.21,.082,"8a714c",Vector3(0,0,PI/2))
		if i==3:
			upper.rod(Vector3(-5.14,2.65,-.23),Vector3(-1.94,2.65,-.23),.038,OAK,1)
			for x in [-4.69,-2.41]:
				upper.form("curtain",x,1.664,-.247,.77,1.92,.192,"abc0b2",6)
				for j in 6:upper.hoop(x-.28+j*.107,2.624,-.23,.086,"8a714c",Vector3(0,0,PI/2))
		side.box(0,-.155,.105,12.196,.136,.144,"827d6e",7)
		side.box(0,-.065,.137,12.209,.054,.16,"c9bfaa",7)
		for x in [-5.65, -.23, 5.65]:side.box(x,.418,.119,.16,.72,.053,"ada691",7)
	street(scenery.group("Street"))
	scenery.finish()
	lighting()

func floorboards(f):
	# The stair opening and volumetric stair flight share exact landing coordinates.
	for span in [Vector4(-6.,-.1,-6.,6.),Vector4(1.62,6.,-6.,6.),Vector4(-.1,1.62,-6.,S.UPPER),Vector4(-.1,1.62,S.LOWER,6.)]:
		f.box((span.x+span.y)/2.,-.122,(span.z+span.w)/2.,span.y-span.x,.224,span.w-span.z,"a8a390",7)
	f.box(-.879,-.00015,0,1.546,.018,11.94,"aca795",2)
	for z in [-4.316,4.195]:
		f.box(.763,-.00015,z,1.73,.018,3.352 if z<0 else 3.59,"ada994",2)
	f.box(1.767,-.00015,0,.29,.018,11.94,"b5ad94",2)
	Rooms.planks(f)
	f.box(3.95,.012,-4.35,3.965,.012,3.26,"a5aa96",2)

func partitions(f):
	# Baseboards stay visible while upper sections lift away for command view.
	var cut=interior
	for x in [CareSpace.LEFT,CareSpace.RIGHT]:
		var spans=CareSpace.WEST if x<0 else CareSpace.EAST
		for area in spans:
			var z=(area[0]+area[1])*.5
			var d=area[1]-area[0]
			barrier(f,Vector3(x,.615,z),Vector3(.14,1.23,d))
			barrier(cut,Vector3(x,2.116,z),Vector3(.14,1.77,d))
			f.box(x,.48,z,.14,.96,d,MOSS,7)
			f.box(x,.095,z,.177,.19,d,"52493c",1)
			f.box(x,1.096,z,.141,.275,d,CHALK,7)
			f.box(x,.965,z,.158,.044,d,"526256")
			cut.box(x,2.116,z,.14,1.77,d,CHALK,7)
			for end in area:
				f.box(x,.614,end,.193,1.228,.072,OAK,1)
				cut.box(x,1.74,end,.193,1.035,.072,OAK,1)
	for sp in [Vector3(-3.815,.32,4.31),Vector3(3.946,.32,4.),Vector3(3.946,-2.775,4.)]:
		f.box(sp.x,.65,sp.y,sp.z,1.3,.146,CHALK,7)
		f.box(sp.x,.08,sp.y,sp.z,.16,.174,OAK,1)
		var cap=3.017 if sp.x<0 else 2.393
		barrier(f,Vector3(sp.x,.65,sp.y),Vector3(sp.z,1.3,.146))
		barrier(crosswall,Vector3(sp.x,(cap+1.297)*.5,sp.y),Vector3(sp.z,cap-1.297,.146))
		crosswall.box(sp.x,(cap+1.297)*.5,sp.y,sp.z,cap-1.297,.146,CHALK,7)
		if sp.x>0:
			header(cut,Vector3(sp.x,(cap+3.017)*.5,sp.y),Vector3(sp.z,3.017-cap,.146),CHALK)
			cut.box(sp.x,2.795,sp.y+.109,3.931,.089,.125,"79634e",1)
	for x in [-1.65,1.91]:
		header(cut,Vector3(x,2.62,4.315),Vector3(.146,.767,1.604),CHALK)
		cut.box(x,2.219,4.315,.191,.081,1.604,OAK,1)
	f.box(-1.535,1.15,-.812,.071,.17,.116,CREAM)


func window_wall(low,high,span,opening):
	var x=(span.x+span.y)*.5
	var width=span.y-span.x
	for edge in [span.x,span.y]:
		high.box(edge,1.65,0,.076,1.784,.157,STEEL,3)
		low.box(edge,1.009,0,.095,.512,.181,STEEL,3)
	for y in [.804,2.48]:
		high.box(x,y,0,width,.066,.16,STEEL,3)
	low.box(x,.757,0,width+.175,.059,.414,"b4af9e")
	low.box(x,.786,.089,width,.043,.072,MOSS,3)
	# The two firing apertures are open casements. Other windows have steel grilles.
	if opening:
		for s in [-1,1]:
			var pane=low.group("Casement",Vector3(x+s*width*.5,.82,.045),s*1.425)
			for j in [0,.665]:pane.box(-s*j,.80,0,.046,1.595,.047,MOSS,3)
			for j in [0,.8,1.587]:pane.box(-s*.333,j,0,.675,.048,.048,MOSS,3)
			pane.box(-s*.333,1.34,0,.674,.027,.037,STEEL,3)
			pane.cyl(-s*.615,.719,.051,.021,.126,"a8936a",3)
			for level in [.21,1.37]:pane.cyl(0,level,.042,.046,.106,"90826a",3)
			low.box(x+s*(width*.5+.064),1.53,0,.114,1.546,.216,"bdb39d",13)
			low.box(x+s*width*.5,1.53,-.019,.078,1.546,.234,STEEL,3)
	else:
		for j in 12:
			high.cyl(span.x+.09+j*(width-.18)/11.,1.63,.163,.023,1.705,STEEL,3)
		for j in [1.22,2.23]:high.box(x,j,.161,width,.036,.033,STEEL,3)
		high.box(x,1.655,0,.075,1.7,.062,MOSS,3)
	frame_count+=1

func stairs(f):
	Rooms.treads(f,S)
	Rooms.worn_stairs(f,S)
	for x in Rail.AXES:
		var rail=f.group("LeftBalustrade" if x<0. else "RightBalustrade")
		for j in 19:
			var pos=Vector3(x,H*j/18.,S.LOWER-S.RUN*j/18.)
			rail.rod(pos,pos+Vector3.UP*.936,.037,STEEL)
			if j%2==0:upstairs.rod(Vector3(x,0,S.LOWER-S.RUN*j/18.),Vector3(x,.875,S.LOWER-S.RUN*j/18.),.032,STEEL)
		rail.rod(Rail.bottom(x),Rail.top(x),Rail.DIAMETER,OAK,1)
		for k in 5:
			var collar=Rail.bottom(x).lerp(Rail.top(x),(.5+float(k))/5.)
			var axis=Rail.bottom(x).direction_to(Rail.top(x))
			rail.rod(collar-axis*.0045,collar+axis*.0045,.0745,"9d8764",3)
		installed_rails.append(x)
		uprail(upstairs,x)
	for i in 7:
		upstairs.cyl(.02+.24*i,.45,S.LOWER,.037,.9,STEEL,3)
	upstairs.rod(Vector3(-.119,.89,S.LOWER),Vector3(1.63,.89,S.LOWER),.061,OAK,1)

func uprail(f,x):
	f.rod(Vector3(x,.88,S.LOWER),Vector3(x,.88,S.UPPER),.059,OAK,1)
	f.rod(Vector3(x,.22,S.LOWER),Vector3(x,.22,S.UPPER),.037,STEEL)

func ac_unit(f,x,y):
	f.box(x,y,.353,.98,.608,.415,"c3bda8")
	f.box(x+.342,y,.573,.20,.454,.027,"ada997",3)
	f.rod(Vector3(x-.1,y,.563),Vector3(x-.1,y,.579),.486,STEEL)
	for i in 9:
		f.box(x+.341,y-.179+i*.043,.59,.143,.009,.014,"5f665a",3)
	for i in 12:
		var a=TAU*i/12.
		f.rod(Vector3(x-.1,y,.597),Vector3(x-.1+.233*cos(a),y+.233*sin(a),.597),.009,"c1bdac")
	for j in 6:f.hoop(x-.1,y,.592,.084+j*.073,"a5a591",Vector3(PI/2,0,0))
	for j in [-1,1]:f.box(x+j*.339,y-.336,.331,.045,.059,.574,STEEL,3)
	f.rod(Vector3(x+.44,y,.292),Vector3(x+.75,y-.159,.18),.049,"bbb296")
	f.cyl(x+.75,y-.511,.18,.043,.736,"bbb296")

func drain(f,x):
	f.cyl(x,-.995,.184,.11,4.427,"989882",3)
	for i in 5:f.cyl(x,-2.99+i*.94,.184,.14,.056,STEEL,3)

func shop(f):
	f.box(0,-.088,0,12.3,.176,12.1,"949080",2)
	# Continue the shop floor under the threshold mat and wet entry.
	f.box(0,-.045,6.85,1.97,.09,1.6,"797c72",2)
	f.box(0,1.52,-6.,12.08,3.04,.24,"b2afa0",2)
	for sign in [-1,1]:
		var wall=f.group("StoreWall",Vector3(sign*6,0,0),sign*PI/2)
		wall.box(0,.467,0,12.,.934,.221,"bcbba9",13)
		wall.box(0,2.737,0,12.,.608,.221,"bcbba9",13)
		wall.box(0,.22,.121,12.,.442,.052,"63685c",7)
		var prev=-6.
		for j in 4:
			var x=-4.62+j*3.08
			var left=x-.939
			wall.box((prev+left)*.5,1.683,0,left-prev,1.499,.221,"bcbba9",13)
			prev=x+.939
			for k in 11:wall.cyl(x-.91+k*.182,1.68,.257,.022,1.513,STEEL,3)
			for y in [1.129,1.68,2.317]:wall.box(x,y,.258,1.954,.029,.038,STEEL,3)
			for y in [1.007,2.057,2.416]:wall.box(x,y,0,1.899,.059,.143,OAK,1)
			for dx in [-.909,-.311,.311,.909]:wall.box(x+dx,1.68,0,.054,1.5,.134,OAK,1)
			wall.box(x,.934,.166,2.,.082,.417,CREAM)
			if (j+sign)%3==0:Rooms.plant(wall,x+.499,.976,.103,.728)
		wall.box((prev+6.)*.5,1.683,0,6.-prev,1.499,.221,"bcbba9",13)
		wall.cable(Vector3(-5.86,2.757,.18),Vector3(5.86,2.89,.18),.392,.028,"343737")
		var rack=f.group("StoreShelves",Vector3(sign*4.45,0,-.33),-sign*PI/2)
		for j in 4:
			rack.box(0,.18+.417*j,0,6.,.049,.61,OAK,1)
			for k in 23:
				var x=-2.83+k*.25
				var y=.205+.417*j
				var c=["905a40","918565","6f8d72","b09b75","994534","57676b"][(int(k/4)+j*2+sign+1)%6]
				if (k+j+sign)%11==0:continue
				if (int(k/5)+j)%2==0:
					rack.cyl(x,y+.137,.08,.161,.274,c)
					rack.cyl(x,y+.286,.08,.177,.024,"beaf8c",3)
					rack.cyl(x,y+.148,.08,.163,.081,"d5c6a0")
				else:
					rack.box(x,y+.154,.08,.207,.308,.342,c)
					rack.box(x,y+.22,.252,.172,.073,.006,"c8b98e")
		for j in [-2.95,0,2.95]:rack.box(j,.848,0,.061,1.698,.6,STEEL,3)
		f.light(Vector3(sign*2.6,2.44,3.46),"ffbd73",2.,5.78)
		f.light(Vector3(sign*3.77,2.33,-2.72),"fbd59c",1.48,5.23)
		lamp_strip(f,sign)
		counter(f,sign)
	shop_front=f.group("ShopFront")
	lintel=f.group("Canopy")
	for sign in [-1,1]:
		var cx=sign*3.55
		shop_front.box(cx,.419,6.,4.95,.838,.228,"afab99",13)
		lintel.box(cx,2.723,6.,4.95,.623,.231,"b4b39f",13)
		for h in [.863,2.04,2.408]:shop_front.box(cx,h,6.,4.869,.059,.114,STEEL,3)
		lintel.box(cx,2.282,6.154,2.571,.062,.062,"ffd192",5)
		lintel.light(Vector3(cx,1.965,6.38),"ffb96c",1.12,3.65)
		for i in 6:shop_front.box(cx-2.36+.945*i,1.636,6.,.06,1.64,.108,STEEL,3)
		for i in 15:
			var p=cx-2.254+i*.322
			lintel.form("awning",p,2.671,5.982,1.,1.,1.,MOSS if i%2==0 else CREAM,6)
		lintel.rod(Vector3(cx-2.42,2.409,7.211),Vector3(cx+2.42,2.409,7.211),.043,STEEL)
		for dx in [-2.274,2.274]:
			lintel.rod(Vector3(cx+dx,1.914,6.),Vector3(cx+dx,2.409,7.211),.033,STEEL)
		shop_front.box(sign*1.064,1.523,6.796,.161,3.046,1.846,STEEL,3)
		shop_front.box(cx,.818,5.316,4.353,.066,.511,OAK,1)
		for j in 10:
			var x=cx-1.883+.409*j
			shop_front.cyl(x,1.05,5.376,.174,.4,["985e41","848b67","d1ac70"][j%3])
			shop_front.cyl(x,1.277,5.376,.1,.06,"dac998")
	lintel.box(0,2.714,6.822,2.22,.44,1.845,"545f4e",3)
	lintel.box(0,2.442,7.64,1.698,.08,.116,"ffc17d",5)
	gate=f.group("RollerGate",Vector3(0,0,S.GATE))
	# Adjacent slat segments share endpoints. Only the roller is flexed.
	shutter_flex.resize(SLATS*SPANS)
	wood_flex.resize(3*SPANS)
	for i in SLATS:
		for j in SPANS:
			var x=HALF_GATE*(float(2*j+1)/SPANS-1.)
			gate.box(x,.056+i*.111,0,2.*HALF_GATE/SPANS,.108,.092,"677774" if i%2 else "758681",3)
	for x in [-.958,.958]:
		for j in 11:
			gate.rod(Vector3(x,.07+j*.222,-.047),Vector3(x,.07+j*.222,-.052),.013,"98a09a",3)
	for i in 3:
		var plank=f.group("Brace",Vector3(0,.486+i*.638,S.GATE+.078))
		for j in SPANS:
			plank.box(1.02*((j+.5)/7.-1.),0,0,2.04/SPANS,.181,.076,OAK,1)
		for x in [-.9,.9]:
			plank.rod(Vector3(x,0,.037),Vector3(x,0,.041),.074,"554637",3)
			plank.ball(x,0,.046,.049,.049,.031,STEEL,3)
		boards.append(plank)
	# Captive guides, backing plates and paired fasteners seen from the street.
	for side in [-1,1]:
		var x=side*1.017
		shop_front.trim(x,1.228,7.704,.063,2.439,.036,"495552",3)
		for i in 3:
			var y=.486+i*.638
			shop_front.trim(x,y,7.72,.087,.248,.018,"535c56",3)
			for sign in [-1,1]:shop_front.ball(x,y+sign*.106,7.735,.022,.022,.018,"85857c",3)
	gate_light=f.light(Vector3(.12,2.09,7.98),"ffbc7a",.61,3.2)

func lamp_strip(f,sign):
	for z in [-2.578,3.556]:
		var x=sign*3.067
		var frame=f.group("TubeLamp",Vector3(x,2.768,z))
		frame.box(0,0,0,1.517,.087,.146,"6a7169",3)
		frame.box(0,-.063,0,1.381,.059,.101,"f3deab",5)
		for dx in [-.584,.584]:frame.cyl(dx,.131,0,.02,.245,STEEL,3)
		ceiling_lights.append(frame)

func counter(f,sign):
	var center=CareSpace.COUNTER
	var x=sign*center.x
	var slab=CareSpace.TOP_SIZE
	f.trim(x,.444,center.z,2.24,.877,.802,"7b553a",1)
	f.trim(x,center.y,center.z,slab.x,slab.y,slab.z,"b2a691",8)
	if sign<0:
		f.trim(x,.994,4.194,.435,.113,.41,"49544f",3)
		f.trim(x,1.113,4.293,.405,.185,.175,"b3b8a9")
		f.box(x,1.143,4.383,.281,.083,.016,"324442",3)
		for k in 6:
			for i in 3:f.box(x-.156+k*.058,1.061,4.037+i*.053,.049,.022,.043,STEEL,3)
	else:
		for j in 3:
			f.form("bowl",x-.667+.66*j,.94,4.19,.553,.149,.553,"9d8063",1)
			for i in 13:
				var r=.169 if i<8 else .096
				f.ball(x-.667+.66*j+r*sin(i*2.4),1.074+float(i/8)*.079,4.19+r*cos(i*2.4),.123,.117,.125,["b34833","8b954e","de9d43"][j])
	for k in 2:
		var c=sign*(1.713+3.596*k)
		for j in 1+k:
			var y=.328*j
			f.box(c,y+.044,6.634,.609,.072,.53,OAK,1)
			for dx in [-.262,.262]:
				f.box(c+dx,y+.171,6.634,.081,.307,.492,"6b452e",1)
			for i in 3:
				for dz in [-.257,.257]:f.box(c,y+.1+i*.093,6.634+dz,.621,.076,.037,"976d48",1)
			for t in 5:f.cyl(c-.195+.1*t,y+.188,6.58,.091,.268,"496041",8)

func inspect(lower,angle,close,inside=false):
	ceiling.visible=inside
	upstairs.visible=not lower
	lintel.visible=not lower
	for lamp in ceiling_lights:lamp.visible=not lower
	for i in 4:
		facades[i].visible=inside or cos(angle+PI*.5*i)<(.10 if close else -.2)
	crosswall.visible=close or cos(angle)>.48
	interior.visible=close

func update_door(sim):
	gate.visible=sim.door>0
	var surface=sim.facade
	gate.position.z=S.GATE+surface.ring
	for i in 3:
		boards[i].visible=surface.visible(i,sim.door)
		boards[i].position.z=gate.position.z+.078
	if last_strike!=surface.version:
		last_strike=surface.version
		var batch=gate.get_node("box3").multimesh
		for row in SLATS:
			for j in SPANS:
				var tf=surface.span_pose(row,j,false)
				shutter_flex[row*SPANS+j]=tf.origin.z
				batch.set_instance_transform(row*SPANS+j,tf)
		for i in 3:
			var plank=boards[i].get_node("box1").multimesh
			for j in SPANS:
				var tf=surface.span_pose(i,j,true)
				wood_flex[i*SPANS+j]=tf.origin.z
				plank.set_instance_transform(j,tf)

func street_edges(f):
	# Broken lines of litter follow the gutters and collect behind the drain covers.
	var random=RandomNumberGenerator.new()
	random.seed=8613
	for side in [-1,1]:
		for i in 41:
			var off=random.randf_range(-7.71,7.71)
			var edge=side*(8.02+random.randf_range(.06,.53))
			var p=Vector3(edge,-.002,off) if i%2 else Vector3(off,-.002,edge)
			var basis=Basis(Vector3.UP,random.randf()*TAU)*Basis(Vector3.RIGHT,1.49)
			f.add_piece("leaf",p,Vector3(.056,.114,.034),["9a6e32","a3944b","755328","645c38"][i%4],6,basis)
		for axis in 2:
			var x=side*9.467 if axis else side*2.89
			var z=side*1.52 if axis else side*9.396
			f.cyl(x,-.009,z,.873,.012,"252b2a",3)
			f.cyl(x,.001,z,.748,.011,"53574e",3)
			f.hoop(x,.002,z,.771,"323836")
			for i in 8:
				var a=i*PI/4.
				f.ball(x+.32*cos(a),.009,z+.32*sin(a),.043,.016,.043,"878473",3)
			for i in 7:
				f.box(x,.011,z+.071*(i-3),.559-.018*(i-3)*(i-3),.013,.022,"353c3a",3)
		for k in 3:
			var x=side*6.932
			var z=1.78-k*2.342
			f.cyl(x,.074,z,.213,.147,STEEL,3)
			f.cyl(x,.455,z,.115,.831,STEEL,3)
			for h in [.545,.718]:f.cyl(x,h,z,.119,.078,"d7b365",3)
			f.ball(x,.857,z,.119,.08,.119,STEEL,3)

func balconies(f,x,index):
	var y=4.087
	var center=x+(2.41 if index%2 else -2.47)
	f.box(center,y,4.05,4.644,.174,1.18,"9b9788",13)
	f.box(center,5.995,4.015,4.651,.085,1.19,"575f5f",3)
	for z in [4.532,4.622]:
		for h in [.187,.942]:f.box(center,y+h,z,4.573,.048,.045,STEEL,3)
	for k in 24:f.box(center-2.24+k*.194,y+.552,4.57,.022,.91,.027,STEEL,3)
	for dx in [-2.255,.0,2.255]:
		f.box(center+dx,5.,4.51,.059,1.863,.064,STEEL,3)
	f.box(center,5.816,4.257,4.519,.021,.021,"363c3b",3)
	for k in 4:
		var dx=center-1.64+.94*k
		if (k+index)%5==0:continue
		f.box(dx,5.438,4.256,.653,.764,.057,["866761","a29c8b","687b81","484d55"][(k+index)%4],6)
		f.box(dx,5.178,4.295,.652,.03,.026,"acac9f",6)
		for pin in [-.236,.236]:f.box(dx+pin,5.822,4.27,.044,.109,.058,OAK,1)
	f.box(x-3.935,3.607,3.805,.957,.597,.423,"a49f8f")
	f.rod(Vector3(x-4.04,3.607,4.007),Vector3(x-4.04,3.607,4.049),.466,STEEL)
	for dx in [-4.51,4.51]:
		f.cyl(x+dx,3.687,3.606,.103,7.32,"7f806e",3)

func street(f):
	street_edges(f)
	f.box(0,-.161,0,110,.292,110,"47494b",4)
	f.box(0,-.069,0,15.88,.13,15.845,"868273",12)
	# Flush concrete delivery apron, aligned with the door sill and the
	# outsole solver. Stop the raised kerbs at its side returns.
	for i in 3:
		f.box((i-1)*.823,-.025,8.345,.822,.05,1.39,"777976",12)
		for sign in [-1,1]:
			f.trim(sign*1.222,-.001,7.893+.45*i,.013,.002,.358,"656965",3)
	for side in [-1,1]:
		for j in 18:
			f.box(side*7.91,.017,-7.55+.88*j,.2,.09,.85,"999483",7)
			if absf(j-8.5)>1.3:
				var x=-7.5+.88*j
				var short=side>0 and absf(x)<1.56
				f.box(signf(x)*1.487 if short else x,.017,side*7.91,.49 if short else .85,.09,.2,"999483",7)
		for j in 13:
			f.box(-10.+3.611*j,-.012,side*11.796,1.962,.006,.069,"c8ad76",14)
			f.box(side*11.796,-.012,-9.01+3.611*j,.069,.006,1.952,"c8ad76",14)
		for j in 9:f.box(side*(8.61+j*.76),-.012,6.81,.405,.006,1.78,"c5c0a8",14)
		for j in 8:f.box(side*6.42,-.012,8.821+j*.787,1.77,.006,.361,"c5c0a8",14)
		for i in 5:
			var x=side*(2.+i*2.22)
			f.box(x,-.008,8.157,.67,.013,.277,"242a28")
			for j in 9:f.box(x-.29+j*.072,-.001,8.157,.029,.018,.24,"686b63",3)
	for k in 4:
		var x=([-1,1,1,-1][k])*7.27
		var z=-4.75 if k<2 else 4.17
		Rooms.plant(f,x,0,z,1.13+.13*k)
	for i in 4:
		var block=f.group("AcrossStreet",Vector3(0,0,-22.).rotated(Vector3.UP,i*PI*.5),i*PI*.5)
		block.box(0,.015,0,37,.127,12.74,"8e8b7f",12)
		for k in 3:
			var x=(k-1)*10.62
			balconies(block,x,i+k)
			block.box(x,3.69,-1.622,10.53,7.39,10.23,["999783","b4b2a2","858d87"][(i+k)%3],13)
			block.box(x,7.41,-1.622,10.775,.198,10.514,"636963",7)
			for j in 4:
				for h in 2:
					var w=x-3.79+j*2.5
					var y=h*3.26+1.96
					block.box(w,y,3.519,1.683,1.795,.14,"d19450" if (i+j+h+k)%5==0 else "354445",5 if (i+j+h+k)%5==0 else 3)
					block.box(w,y+.518,3.598,1.73,.064,.101,"727566",3)
					block.box(w,y-.91,3.577,1.92,.087,.378,CREAM)
					for dx in [-.8,0,.8]:block.box(w+dx,y,3.597,.048,1.812,.097,"827f6f",3)
			block.box(x,3.3,3.66,10.585,.17,.48,"a7a798",7)
		for j in [-1,1]:
			var pos=Vector3(j*8.,0,5.365)
			preload("res://scripts/urban_trees.gd").spawn(block,pos,i%3)
	for sign in [-1,1]:
		var post=f.group("StreetLamp",Vector3(sign*7.255,0,-6.873))
		post.cyl(0,2.053,0,.101,4.105,STEEL,3)
		post.cyl(0,.316,0,.286,.631,STEEL,3,true)
		post.ball(0,4.15,0,.412,.496,.412,"ffc27f",5)
		post.cyl(0,4.449,0,.52,.154,STEEL,3,true)
		post.light(Vector3(0,4.,0),"ffb16b",1.6,5.2)
		var cycle=f.group("Bicycle",Vector3(sign*4.018,0,6.537),.072)
		for dx in [-.579,.579]:
			cycle.hoop(dx,.345,0,.684,"242824",Vector3(PI*.5,0,0))
			for j in 8:
				cycle.rod(Vector3(dx,.345,0),Vector3(dx+.304*cos(PI*j/4.),.345+.304*sin(PI*j/4.),0),.007,"aaa597")
		for pair in [[-.58,.345,-.16,.771],[-.58,.345,0,.317],[-.16,.771,0,.317],[-.16,.771,.377,.798],[0,.317,.377,.798],[.58,.345,.306,1.056]]:
			cycle.rod(Vector3(pair[0],pair[1],0),Vector3(pair[2],pair[3],0),.036,"536d64")
		cycle.box(-.16,.802,0,.232,.071,.141,"44352e")
		cycle.box(.306,1.056,0,.043,.042,.485,STEEL,3)
		cycle.hoop(0,.317,0,.229,"a5a18f",Vector3(PI*.5,0,0))
		for dz in [-.196,.196]:
			cycle.rod(Vector3(.306,1.056,dz),Vector3(.198,1.056,dz),.039,"262926")
		for h in [.225,.405]:
			cycle.rod(Vector3(-.582,.341,0),Vector3(0,h,0),.011,"313632")

func lighting():
	light_rig=Environment.new()
	var sky=Sky.new()
	var dusk=ProceduralSkyMaterial.new()
	dusk.sky_top_color=Color("597ea7")
	dusk.sky_horizon_color=Color("bbc7d0")
	dusk.ground_horizon_color=Color("818883")
	dusk.ground_bottom_color=Color("50483f")
	dusk.sun_angle_max=3.5
	sky.sky_material=dusk
	var env=light_rig
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.54
	env.ambient_light_sky_contribution=.87
	env.ambient_light_color=Color("abbacc")
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.18
	env.fog_enabled=true
	env.fog_light_color=Color("8396a8")
	env.fog_density=.0026
	env.fog_sky_affect=.12
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled=true
		env.ssao_radius=.72
		env.ssao_intensity=2.55
		env.ssao_detail=.92
		env.ssao_light_affect=.36
		env.glow_enabled=true
		env.glow_intensity=.34
		env.glow_strength=.75
		env.glow_bloom=0.
		env.glow_hdr_threshold=1.13
	var world=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun=DirectionalLight3D.new()
	key_light=sun
	sun.rotation_degrees=Vector3(-42,-49,0)
	sun.light_color=Color("c5daf4")
	sun.light_energy=1.08
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=49.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_normal_bias=.61
	sun.shadow_bias=.048
	sun.light_angular_distance=1.13
	add_child(sun)

func quality(level):
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		light_rig.ssao_enabled=level>0
		light_rig.glow_enabled=level>0
		light_rig.ssr_enabled=level==2
		light_rig.ssr_max_steps=48
	key_light.light_angular_distance=1.13 if level>0 else 0.
	for lamp in scenery.find_children("*","OmniLight3D",true,false):
		if lamp.light_size>0.:lamp.shadow_enabled=level>0
