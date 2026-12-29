extends RefCounted
## Authored casting order. Never draw from gameplay RNG, the lane or a camera.
## Each block of twelve has all twelve heads. No repeated head / coat pair.
const FACES=[11, 6, 10, 8, 0, 9, 2, 7, 5, 3, 4, 1, 6, 10, 0, 9, 2, 5, 11, 7, 8, 3, 1, 4, 6, 9, 2, 0, 5, 11, 7, 1, 9, 10, 8, 3, 5, 2, 4, 1, 11, 6, 10, 0, 7, 9, 3, 8, 4, 5, 10, 1, 6, 0, 2, 8, 11, 7, 4, 3, 5, 9, 1, 0, 10, 2, 8, 11, 6, 4, 3, 7]
const CUTS=[0, 1, 2, 4, 6, 3, 1, 5, 7, 2, 4, 6, 3, 7, 0, 2, 4, 6, 3, 7, 1, 0, 5, 3, 4, 1, 2, 5, 0, 7, 3, 2, 4, 5, 7, 3, 1, 0, 2, 4, 6, 5, 1, 2, 4, 6, 1, 0, 5, 3, 4, 7, 2, 1, 6, 3, 5, 0, 6, 7, 2, 0, 1, 7, 3, 5, 6, 4, 0, 7, 5, 6]
const TRADES=["仓库装卸工","维修师傅","夜班保安","配送员","后厨帮工","通勤乘客","清洁工","旧货摊主"]
const SKIN=["cbb6a7","dbcebd","d8a580","e5ccc2","bd9f88","edd0b9","c99f82","e4c4ae","d9b19b","bc957f","dbbda2","d0aa86"]
const AGE=[.87,.66,.59,.37,.77,.24,.54,.19,.46,.92,.52,.69]
const BEARD=[.52,.89,.67,.29,.48,.05,.58,.09,.38,.92,.21,.63]
const DYE=["584e40","3d5264","383b45","9c5028","a3987e","544548","65785e","635843"]
const EDGE=["7c6955","967a56","4e5969","c4c6ac","d5c9b5","39323b","c5b772","81715a"]
const LEAD=[-.52,.46,.72,-.35,.63,-.23,.31,.94,-.77,-.91,.15,-.4]

static func describe(serial,rig):
	var i=posmod(serial,FACES.size())
	var face=FACES[i]
	var cut=CUTS[i]
	return {"face":face,"cut":cut,"rig":rig,"name":TRADES[cut],
		"style":face*8+cut,"lead":LEAD[face],"phase":float((serial*17+face*3)%31)*TAU/31.}

# A slight head lead followed by the unloaded shoulder. All offsets are
# applied before the contact solver, never to a wrist or a stance target.
static func bearing(a,person):
	var f=person.lead
	var cycle=a.clock*3.37+person.phase
	var w=1.-(a.swing.weight if a.swing!=null else 0.)
	var yaw=.064*sin(cycle*.78)+.044*f
	var pitch=.043*cos(cycle*.49)+.021*f
	var roll=.053*f
	var load=0.
	if a.ram!=null:
		var r=a.ram
		var sign_x=1. if r.side=="R" else -1.
		var relax=smoothstep(3.,11.,r.age)*(1.-smoothstep(13.,25.,r.age))
		yaw=lerpf(yaw,-.072*sign_x+f*(.099*r.brace-.061*r.drive+.12*relax),r.weight)
		pitch=lerpf(pitch,.077*r.drive+f*(.073*r.brace-.079*relax),r.weight)
		roll+=f*.046*(r.brace-relax)
		load=f*(.124*r.brace-.108*relax)*r.weight
	# Fade during a grab. Its hand, eye and rail constraints take precedence.
	a.turn("Head_2",Vector3.UP,yaw*w)
	a.turn("Head_2",Vector3.RIGHT,pitch*w)
	a.turn("Head_2",Vector3.BACK,roll*w)
	for side in ["Left","Right"]:
		var sign_x=1. if side=="Left" else -1.
		a.turn("mixamorig_"+side+"Shoulder",Vector3.BACK,sign_x*load*w)
