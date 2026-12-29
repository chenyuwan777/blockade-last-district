extends RefCounted
## Door-local dimensions in metres. The sliding rail, both hands, the camera
## and the inspection tests all use the same world-space carriage position.
const SEAT=Vector3(0.,1.252,7.472)
const PICKUP=Vector3(0.,1.135,7.492)
const STORE=Vector3(0.,2.203,7.492)
const HALF=Vector3(.9865,.107,.0405)
const LATCH_X=.854
const PIN_RADIUS=.022
const PIN_REST_Z=7.347
const TRAVEL=.024
const WAIT=1.35
const FINISH=1.6
var beam=Transform3D(Basis.IDENTITY,STORE)
var location=0.
var lift=0.
var pushed=0.
var secured=false
var active=false
var elapsed=0.
var side=-1.

static func label(t):
	if t<.24:return "接梁"
	if t<.71:return "托起横梁"
	if t<.94:return "对齐导槽"
	if t<WAIT:return "对准锁销"
	return "压紧锁销"

func pin(sign_x):
	return Vector3(sign_x*LATCH_X,SEAT.y,PIN_REST_Z+TRAVEL*pushed)

func update(sim,dt):
	if sim.door<=0.:secured=false
	var worker=sim.team[sim.door_worker] if sim.door_worker>=0 else null
	active=worker!=null and worker.interacting and worker.job=="gate"
	elapsed=worker.elapsed if active else 0.
	var ready=worker!=null and worker.point.distance_to(Vector3(0,0,7.07))<3.6
	if worker!=null:side=-1. if worker.slot==0 else 1.
	# A counterweighted carriage returns the unlatched beam to its upper stop.
	# A subsequent repair of the same door tightens the existing installation.
	if secured:
		location=1.
		lift=1.
		pushed=1.
	elif active:
		location=minf(1.,location+dt/.235)
		lift=smoothstep(.26,.74,elapsed)
		pushed=smoothstep(WAIT,1.56,elapsed)
	else:
		if lift<=0.:location=move_toward(location,1. if ready else 0.,dt/.71)
		lift=move_toward(lift,0.,dt/.24)
		pushed=move_toward(pushed,0.,dt/.1)
	var p=STORE.lerp(PICKUP,smoothstep(0.,1.,location))
	p.y=lerpf(p.y,SEAT.y,lift)
	var align=1. if secured else smoothstep(.67,.925,elapsed) if active else lift
	p.z=lerpf(p.z,SEAT.z,align)
	var roll=-side*.026*sin(lift*PI)
	beam=Transform3D(Basis(Vector3.BACK,roll),p)

func support(sign_x):
	# Left hand is on the actor's +X side. Both contacts are on the
	# underside of the actual timber, inside the two steel runners.
	# Reference the outer finger pad on the flat, clear of the edge bevel.
	return beam*Vector3(side*.365+.13735*sign_x,-HALF.y,.02434)
