extends Node3D
## The runners are fixed to the masonry. The boards, straps and plungers
## move as one cassette, including on cancellation.
const Solids=preload("res://hold/solids.gd")
const WindowPanel=preload("res://hold/night/window_panel.gd")
var timber=Solids.new()
var catches=[]
var dents
var locked=Solids.new()
var film_map
var film_revision=0

func screw(x,y,z,angle):
	timber.rod(Vector3(x,y,z),Vector3(x,y,z+.004),.018,"645949")
	timber.rod(Vector3(x,y,z-.003),Vector3(x,y,z+.001),.012,"a59983")
	timber.add_piece("box",Vector3(x,y,z-.003),Vector3(.008,.0017,.0006),"2f302e",3,Basis(Vector3.BACK,angle))

func edge_fibres():
	# Broken, tapering slivers along the sawn end and the joint, clear of
	# the two bearing pads. Use local coordinates so they travel with the wood.
	for i in 21:
		var edge=1. if i%2==0 else -1.
		var x=edge*(.796-.037*(i%9)+.014*sin(1.3*i))
		var y=[-.174,.001,.174][i%3]+.001*sin(4.7*i)
		var root=Vector3(x,y,-.023)
		var tip=root+Vector3(-edge*(.016+.029*absf(sin(4.3*i))),.004*sin(2.1*i),-.005-.005*absf(cos(i)))
		var axis=Basis(Quaternion(Vector3.UP,root.direction_to(tip)))
		timber.add_piece("cone",(root+tip)*.5,Vector3(.003,root.distance_to(tip),.0023),"c4955c" if i%3 else "b37a43",1,axis)

func build():
	name="SouthWindowLift"
	var guides=Solids.new()
	add_child(guides)
	add_child(timber)
	timber.name="JoinedPlanks"
	add_child(locked)
	locked.name="LockDogs"
	var extent=WindowPanel.HALF
	for j in [-1,1]:
		timber.trim(0.,extent.y*.5*j,0.,2.*extent.x,extent.y-.001,2.*extent.z,"986437" if j<0 else "79513a",1)
	timber.box(0.,0.,0.,2.*extent.x-.004,.004,.041,"573724",1)
	edge_fibres()
	for s in [-1,1]:
		var pos=WindowPanel.SEAT.x+s*(extent.x+.022)
		var floor_y=WindowPanel.Pane.H
		guides.trim(pos,floor_y+.757,5.812,.032,1.226,.193,"4a5350",3)
		guides.trim(pos,floor_y+.757,5.714,.026,1.208,.006,"262e2d",3)
		guides.trim(pos,floor_y+.757,5.707,.009,1.198,.009,"787a70",3)
		for y in [.18,1.312]:
			guides.ball(pos,floor_y+y,5.699,.019,.019,.009,"998b72",3)
		# Shoes capture both ends in the guides. Two through-straps join
		# the planks, with a steel backing plate behind each travelling pin.
		timber.trim(s*(extent.x+.003),0.,0.,.012,.215,.052,"6b6e66",3)
		var x=s*WindowPanel.PIN_X
		timber.trim(x,0.,-.029,.056,.327,.008,"625947",3)
		timber.trim(x,0.,.027,.045,.325,.004,"494c49",3)
		for y in [-.135,-.069,.081,.139]:
			screw(x,y,-.037,s*y*24.)
		timber.trim(x,.012,-.038,.079,.086,.014,"484e4b",3)
		timber.rod(Vector3(x,.012,-.059),Vector3(x,.012,-.042),.067,"918573",3)
		timber.rod(Vector3(x,.012,-.060),Vector3(x,.012,-.057),.052,"282825",3)
		var button=Solids.new()
		add_child(button)
		button.rod(Vector3.ZERO,Vector3.BACK*.012,WindowPanel.PIN_RADIUS*2.,"be8c52",3)
		button.rod(Vector3.BACK*.012,Vector3.BACK*.043,.029,"666864",3)
		button.finish()
		catches.append(button)
		locked.trim(pos-s*.034,WindowPanel.SEAT.y+.012,5.832,.083,.037,.015,"626e64",3)
		locked.trim(pos-s*.062,WindowPanel.SEAT.y+.012,5.822,.013,.028,.007,"beb084",3)
	for item in [timber,guides,locked]:item.finish()

func rebuild_dents(marks):
	if is_instance_valid(dents):dents.free()
	dents=Solids.new()
	dents.name="ImpactSplinters"
	timber.add_child(dents)
	var limit=Vector2(WindowPanel.HALF.x-.036,WindowPanel.HALF.y-.012)
	for mark in marks:
		if mark[1]!="board":continue
		var p=(mark[0]-WindowPanel.Pane.BOARD.get_center()).clamp(-limit,limit)
		# Entry bruise faces the street. Short lifted fibres on the room
		# side retain their position on the board as the fasteners flex.
		var z=WindowPanel.HALF.z
		dents.ball(p.x,p.y,z,.046,.029,.004,"493321",0)
		dents.ball(p.x,p.y,-z,.032,.012,.002,"634129",0)
		for j in 6:
			var q=Vector3(p.x+.008*sin(j*4.41),p.y+.007*cos(j*2.36),-z)
			var end=q+Vector3((.012+.002*j)*(-1 if j%2 else 1),.003*cos(j),-.003-.004*absf(sin(j)))
			var rot=Basis(Quaternion(Vector3.UP,q.direction_to(end)))
			dents.add_piece("cone",q.lerp(end,.5),Vector3(.003,q.distance_to(end),.002),"c39161" if j%2 else "956538",0,rot)
	dents.finish()

func sync(state,film):
	timber.move_assembly(state.beam)
	if film_revision!=film.revision:
		film_revision=film.revision
		if film_map==null:
			film_map=ImageTexture.create_from_image(film.image())
			var rect=film.area
			var half=WindowPanel.HALF
			var wood=timber.moving_finishes[Solids.surfaces[Solids.WOOD]]
			wood.set_shader_parameter("rain_film",film_map)
			wood.set_shader_parameter("rain_bounds",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
			wood.set_shader_parameter("rain_band",Vector2(half.y,half.z))
		else:film_map.update(film.image())
	locked.visible=state.secured
	for i in 2:catches[i].position=state.pin(2.*i-1.)
