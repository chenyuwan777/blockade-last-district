extends RefCounted
const Assets=preload("res://scripts/asset_library.gd")

static func floor_finish(v,room,b,layout):
	for area in layout.rooms:
		var rect:Rect2=area.rect
		rect.position-=b.pos
		var p=rect.get_center()
		var wet=area.kind in ["kitchen","bathroom","washer","folding"] or b.id=="clinic"
		var color=Color("687d7e") if wet else Color("695347") if b.id=="apartments" else Color("827767") if b.id=="market" else Color("5a6465")
		var surface=preload("res://scripts/surface_library.gd").get_surface("floor_tiles_06" if wet else "wood_floor_worn" if b.id in ["apartments","market"] else "concrete_pavement",2.4)
		v.box(room,Vector3(p.x,0.018,p.y),Vector3(rect.size.x-0.15,0.016,rect.size.y-0.15),surface)
		# Each room gets low skirting and an actual purpose sign beside its entrance.
		v.text3d(room,area.name,Vector3(p.x,0.04,rect.get_center().y-signf(p.y)*rect.size.y*0.35),Color("afa996"),0.006).rotation.x=-PI/2

static func furniture(v,room,b,item) -> bool:
	var p:Vector2=item.pos-b.pos
	var at=Vector3(p.x,0,p.y)
	var size:Vector2=item.size
	var steel=v.mat("stainless",Color("969d99"),0.35,0.6)
	match item.kind:
		"workbench":
			v.box(room,at+Vector3(0,0.86,0),Vector3(size.x,0.10,size.y*0.75),v.mats.wood)
			for side in [-1,1]:
				v.box(room,at+Vector3(side*size.x*0.42,0.4,0),Vector3(0.09,0.8,size.y*0.65),steel)
			v.box(room,at+Vector3(0,1.30,-size.y*0.33),Vector3(size.x,0.85,0.06),v.mats.trim)
			for i in range(7):
				var x=(i-3)*size.x*0.12
				v.box(room,at+Vector3(x,1.35,-size.y*0.28),Vector3(0.035,0.24+0.04*(i%3),0.04),steel)
				v.box(room,at+Vector3(x,1.48,-size.y*0.28),Vector3(0.10,0.035,0.045),steel)
			v.box(room,at+Vector3(-size.x*0.27,1.04,0),Vector3(0.48,0.25,0.32),v.mats.red)
			for i in range(3):v.cylinder(room,at+Vector3(size.x*0.27,0.99+i*0.16,0),0.22,0.14,v.mats.rubber)
			v.text3d(room,"工具归位 / SERVICE",at+Vector3(0,1.68,-size.y*0.27),Color("b5b5a2"),0.0035)
		"washer":
			var count=maxi(1,int(size.x/0.8))
			for i in range(count):
				var pos=at+Vector3((i-(count-1)/2.0)*0.82,0,0)
				v.box(room,pos+Vector3(0,0.49,0),Vector3(0.76,0.96,0.74),v.mats.white)
				var ring=v.cylinder(room,pos+Vector3(0,0.48,0.385),0.27,0.035,steel);ring.rotation.x=PI/2
				var glass=v.cylinder(room,pos+Vector3(0,0.48,0.41),0.215,0.04,v.mats.glass);glass.rotation.x=PI/2
				v.box(room,pos+Vector3(0,0.84,0.385),Vector3(0.66,0.14,0.035),v.mats.trim)
				for j in range(3):v.box(room,pos+Vector3(-0.20+j*0.18,0.86,0.415),Vector3(0.04,0.035,0.01),v.mats.lamp)
				v.box(room,pos+Vector3(0.17,1.05,-0.1),Vector3(0.14,0.19,0.15),v.mat("soap",Color("789e9c")))
		"dining":
			v.box(room,at+Vector3(0,0.77,0),Vector3(size.x*0.55,0.10,size.y*0.65),v.mats.wood)
			v.box(room,at+Vector3(0,0.38,0),Vector3(0.12,0.76,0.12),steel)
			for side in [-1,1]:
				Assets.fitted(room,"Chair_2",at+Vector3(side*size.x*0.38,0,0),Vector2(size.y*0.4,size.x*0.24),side*PI/2,true,0.95)
				v.cylinder(room,at+Vector3(side*size.x*0.15,0.83,0),0.14,0.025,v.mats.white)
				v.cylinder(room,at+Vector3(side*size.x*0.15,0.9,-0.22),0.055,0.14,v.mats.white)
				if size.y>1.5:
					Assets.fitted(room,"Chair_2",at+Vector3(0,0,side*size.y*0.38),Vector2(0.5,0.42),PI if side>0 else 0,true,0.95)
					v.cylinder(room,at+Vector3(0,0.83,side*size.y*0.21),0.13,0.025,v.mats.white)
			v.box(room,at+Vector3(0,0.84,0.15),Vector3(0.15,0.04,0.22),v.mat("menus",Color("8e7357")))
		"folding":
			v.box(room,at+Vector3(0,0.9,0),Vector3(size.x,0.08,size.y),v.mats.wood)
			for side in [-1,1]:v.box(room,at+Vector3(side*size.x*0.4,0.45,0),Vector3(0.08,0.9,size.y*0.8),steel)
			for i in range(6):
				v.box(room,at+Vector3((i%3-1)*size.x*0.28,0.99+int(i/3)*0.08,0),Vector3(size.x*0.22,0.07,size.y*0.65),v.mat("towel%d"%(i%3),[Color("acb9b6"),Color("8a9eaf"),Color("b8a88e")][i%3]))
		"bench":
			v.box(room,at+Vector3(0,0.46,0),Vector3(size.x,0.15,size.y*0.7),v.mat("seat",Color("5e7873")))
			v.box(room,at+Vector3(0,0.8,-size.y*0.3),Vector3(size.x,0.5,0.1),v.mat("seat",Color("5e7873")))
			for side in [-1,1]:v.box(room,at+Vector3(side*size.x*0.38,0.2,0),Vector3(0.08,0.4,size.y*0.7),steel)
		_:return false
	return true

static func clutter(v,room,b,item):
	var p:Vector2=item.pos-b.pos
	var at=Vector3(p.x,0,p.y)
	if item.kind in ["cabinet","shelf"]:
		if item.kind=="cabinet":Assets.fitted(room,"Houseplant_1",at+Vector3(0,1.7,0),Vector2(item.size.x*0.7,item.size.y*0.4),0,true,0.45)
		for row in range(3):
			for col in range(4):
				var pos=at+Vector3((col-1.5)*item.size.x*0.2,0.3+row*0.42,0.0)
				v.box(room,pos,Vector3(item.size.x*0.14,0.23,item.size.y*0.55),v.mat("stock%d"%((col+row)%4),[Color("8c6954"),Color("687d7b"),Color("b2a98f"),Color("535c70")][(col+row)%4]))
	elif item.kind=="bed":
		v.box(room,at+Vector3(-item.size.x*0.1,0.60,item.size.y*0.15),Vector3(item.size.x*0.56,0.06,item.size.y*0.40),v.mat("blanket_"+b.id,Color("697f83") if b.id=="clinic" else Color("817058")))
	elif item.kind in ["desk","counter"]:
		for i in range(3):v.box(room,at+Vector3(-item.size.x*0.25,0.88+i*0.035,item.size.y*0.12),Vector3(item.size.x*0.20,0.03,0.28),v.mat("folder",Color("81918c")))
		v.cylinder(room,at+Vector3(item.size.x*0.27,0.96,0),0.055,0.16,v.mats.white)
		if b.id=="clinic":
			for i in range(4):
				var pos=at+Vector3((i-1.5)*0.23,1.04,-item.size.y*0.22)
				v.box(room,pos,Vector3(0.17,0.23,0.12),v.mats.white)
				v.box(room,pos+Vector3(0,0,0.065),Vector3(0.15,0.045,0.01),v.mats.green)
	elif item.kind=="kitchen":
		Assets.fitted(room,"Kitchen_Oven",at+Vector3(item.size.x*0.27,0,item.size.y*0.25),Vector2(item.size.x*0.38,item.size.y*0.35),0,true,0.9)
		v.cylinder(room,at+Vector3(item.size.x*0.27,1.05,item.size.y*0.25),0.15,0.17,v.mats.metal)
	elif item.kind=="sofa":
		v.box(room,at+Vector3(0,0.48,item.size.y*0.35),Vector3(item.size.x*0.5,0.08,item.size.y*0.24),v.mats.wood)

static func storefront(v,b,shell):
	var front:float=b.door_side
	var z=front*(b.size.y/2+0.35)
	var labels={"market":["桥街餐厅","BRIDGE STREET DINER"],"laundry":["蓝湾自助洗衣","BLUE BAY LAUNDRY"],"apartments":["滨河便利店","RIVERSIDE / APARTMENTS"],"clinic":["圣安药房 · 急诊","PHARMACY / EMERGENCY"],"warehouse":["北岸汽修","NORTHSIDE MOTOR WORKS"],"police":["第七区警署","POLICE / DISTRICT 07"],"power":["北岸变电站","MUNICIPAL POWER"]}
	var palettes={"market":Color("6f3430"),"laundry":Color("396c73"),"apartments":Color("4b634f"),"clinic":Color("557d79"),"warehouse":Color("77634b"),"police":Color("4a5e6b"),"power":Color("5d665d")}
	var paint=v.mat("shop_"+b.id,palettes[b.id])
	var fascia_width=minf(b.size.x-0.6,12)
	v.box(shell,Vector3(0,2.75,z),Vector3(fascia_width,0.7,0.18),paint)
	var title=v.text3d(shell,labels[b.id][0],Vector3(0,2.88,z+front*0.12),Color("d8d4bd"),0.013)
	var subtitle=v.text3d(shell,labels[b.id][1],Vector3(0,2.6,z+front*0.12),Color("bdbba8"),0.0055)
	if front<0:title.rotation.y=PI;subtitle.rotation.y=PI
	if b.id in ["market","laundry","apartments"]:
		for side in [-1,1]:
			var awning=v.box(shell,Vector3(side*b.size.x*0.28,2.4,z+front*0.72),Vector3(b.size.x*0.35,0.12,1.35),paint)
			awning.rotation.x=front*0.14
			for j in range(5):
				v.box(shell,Vector3(side*b.size.x*0.28-b.size.x*0.14+j*b.size.x*0.07,2.43,z+front*0.72),Vector3(b.size.x*0.032,0.025,1.38),v.mats.white)
			v.box(shell,Vector3(side*b.size.x*0.28,1.0,z+front*0.04),Vector3(b.size.x*0.30,0.10,0.24),v.mats.wood)
	if b.id=="market":
		for side in [-1,1]:
			var board=v.box(shell,Vector3(side*2.0,0.72,z+front*0.55),Vector3(0.72,1.35,0.10),v.mats.trim)
			var menu=v.text3d(shell,"今日供应\nSOUP / COFFEE\nOPEN 7–22",board.position+Vector3(0,0.18,front*0.07),Color("c5bea7"),0.005)
			if front<0:menu.rotation.y=PI
	if b.id=="apartments":
		for level in range(1,b.floors):
			var upper=v.floor_shells[b.id][level]
			for side in [-1,1]:
				var bx=side*b.size.x*0.28
				v.box(upper,Vector3(bx,0.1,z+front*0.45),Vector3(3.2,0.14,1.0),v.mats.curb)
				for j in range(7):v.box(upper,Vector3(bx-1.5+j*0.5,0.6,z+front*0.9),Vector3(0.045,1.0,0.045),v.mats.metal)
				v.box(upper,Vector3(bx,1.1,z+front*0.9),Vector3(3.2,0.05,0.05),v.mats.metal)
				Assets.fitted(upper,"Houseplant_1",Vector3(bx+1.0,0.2,z+front*0.45),Vector2(0.4,0.4),0,true,0.65)

static func food_cart(v):
	var p=v.City.food_cart().pos
	var root=Node3D.new();v.add_child(root);root.position=Vector3(p.x,0.05,p.y)
	var red=v.mat("foodtruck",Color("824d3e"),0.5,0.1)
	v.box(root,Vector3(0,0.7,0),Vector3(4.6,1.25,1.9),red)
	v.box(root,Vector3(1.55,1.65,0),Vector3(1.4,1.05,1.75),v.mats.white)
	v.box(root,Vector3(1.55,1.77,-0.89),Vector3(1.18,0.58,0.04),v.mats.glass)
	v.box(root,Vector3(-0.6,2.2,0),Vector3(3.1,0.12,2.1),v.mats.white)
	for x in [-2.15,0.9]:v.box(root,Vector3(x,1.65,0.85),Vector3(0.1,1.1,0.1),v.mats.metal)
	v.box(root,Vector3(-0.6,1.2,1.04),Vector3(3.0,0.13,0.50),v.mats.wood)
	for x in [-1.5,1.45]:
		for side in [-1,1]:
			var wheel=v.cylinder(root,Vector3(x,0.40,side*0.97),0.38,0.16,v.mats.rubber);wheel.rotation.x=PI/2
	var sign=v.text3d(root,"河港热食  /  STREET KITCHEN",Vector3(-0.55,1.92,0.93),Color("ede4c8"),0.007)
	for x in [-1.6,-1.15,-0.7]:v.cylinder(root,Vector3(x,1.37,1.02),0.11,0.23,v.mats.metal)
