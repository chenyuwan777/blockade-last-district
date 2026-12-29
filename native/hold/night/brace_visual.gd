extends Node3D
## A single beam stays on the tracks through lowering, lift and cancellation.
const Solids=preload("res://hold/solids.gd")
const Brace=preload("res://hold/night/gate_brace.gd")
var timber=Solids.new()
var catches=[]
var locked=Solids.new()
var cables=[]
const AXLE_Y=2.367
const CABLE_X=.923

func build():
	var frame=Solids.new()
	add_child(frame)
	frame.name="DoorRunners"
	add_child(timber)
	timber.name="SlidingTimber"
	timber.trim(0,0,0,Brace.HALF.x*2.,Brace.HALF.y*2.,Brace.HALF.z*2.,"956337",1)
	add_child(locked)
	locked.name="SeatedKeepers"
	for s in [-1,1]:
		var x=s*Brace.LATCH_X
		var end=.954*s
		frame.trim(end,1.65,7.553,.052,1.398,.039,"4a514e",3)
		frame.trim(end,1.65,7.576,.085,1.4,.015,"363936",3)
		frame.trim(.99*s,1.65,7.483,.011,1.402,.14,"505551",3)
		for i in 8:
			frame.ball(end,1.017+.18*i,7.529,.022,.022,.014,"a1a5a2",3)
		frame.rod(Vector3(end-.046,AXLE_Y,7.489),Vector3(end+.046,AXLE_Y,7.489),.074,"6a6861",3)
		frame.trim(end,2.399,7.548,.085,.123,.047,"434947",3)
		for y in [1.16,1.34]:
			frame.trim(.953*s,y,7.405,.124,.044,.032,"484f50",3)
			frame.ball(.961*s,y,7.386,.022,.022,.01,"928978",3)
		# The two cables stay attached to the strap loops even when the
		# worker raises one end slightly higher than the other.
		var line=Solids.new()
		add_child(line)
		line.rod(Vector3.ZERO,Vector3.UP,.006,"848783",3)
		line.finish()
		cables.append(line)
		timber.trim(CABLE_X*s,.109,0.,.024,.021,.017,"62645b",3)
		frame.trim(x,1.253,7.405,.111,.292,.045,"4d4640",3)
		for y in [1.16,1.34]:
			frame.rod(Vector3(x,y,7.368),Vector3(x,y,7.389),.038,"848885",3)
			frame.trim(x,y,7.367,.019,.004,.002,"313432",3)
		frame.trim(x,1.252,7.38,.074,.078,.009,"282e2e",3)
		frame.rod(Vector3(x,1.252,7.376),Vector3(x,1.252,7.397),.067,"807a69",3)
		# A recessed plunger moves axially. Its front face is the finger target.
		var plunger=Solids.new()
		add_child(plunger)
		plunger.rod(Vector3.ZERO,Vector3.BACK*.013,2.*Brace.PIN_RADIUS,"be8951",3)
		plunger.rod(Vector3.BACK*.013,Vector3.BACK*.064,.029,"666764",3)
		plunger.finish()
		catches.append(plunger)
		locked.trim(x+.042*s,1.25,7.379,.012,.084,.012,"9aab78",3)
		timber.trim(s*.923,0.,-.042,.023,.202,.004,"5d5343",3)
		timber.trim(s*.923,.101,0.,.023,.009,.083,"605b51",3)
		for j in 4:
			timber.ball(s*.923,-.072+.048*j,-.044,.009,.009,.005,"96938c",3)
	for part in [frame,timber,locked]:part.finish()

func sync(state):
	timber.move_assembly(state.beam)
	locked.visible=state.secured
	for j in 2:
		var side=2*j-1
		catches[j].position=state.pin(side)
		var p=state.beam*Vector3(side*CABLE_X,.115,0.)
		var length=Vector3(side*CABLE_X,AXLE_Y,7.489)-p
		var rot=Basis(Quaternion(Vector3.UP,length.normalized()))
		cables[j].transform=Transform3D(rot*Basis.from_scale(Vector3(1.,length.length(),1.)),p)
