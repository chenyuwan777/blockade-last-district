extends RefCounted
## The sash, hands and camera share this carriage. Only Pane.board() changes
## the firing aperture, the light sample and the inventory transaction.
const Pane=preload("res://hold/night/pane.gd")
const HALF=Vector3(Pane.BOARD.size.x*.5,Pane.BOARD.size.y*.5,.025)
const SEAT=Vector3(Pane.BOARD.position.x+HALF.x,Pane.H+Pane.BOARD.position.y+HALF.y,5.872)
const STORE=Vector3(SEAT.x,Pane.H+.363,5.751)
const PICKUP=Vector3(SEAT.x,Pane.H+1.067,5.80)
const PIN_RADIUS=.022
const TRAVEL=.018
const PIN_X=.754
const side=-1.
var beam=Transform3D(Basis.IDENTITY,STORE)
var active=false
var secured=false
var elapsed=0.
var location=0.
var lift=0.
var seated=0.
var pushed=0.
var release=0.
var struck_at=-INF
var blink=0.

static func label(t):
	if t<.55:return "收枪接板"
	if t<.74:return "托起窗板"
	if t<.92:return "对齐窗框"
	if t<1.24:return "对准锁销"
	if t<1.46:return "压入锁销"
	return "松手检查"

func update(sim,dt):
	var worker=sim.team[sim.board_worker] if sim.board_worker>=0 else null
	active=worker!=null and worker.interacting and worker.job=="panel"
	secured=sim.pane.boarded
	elapsed=worker.elapsed if active else 0.
	release=smoothstep(1.46,1.595,elapsed)
	if secured:
		location=1.
		lift=1.
		seated=1.
		pushed=1.
	elif active:
		# The spring lifts the cassette above the sill. If orders reverse
		# mid-return, pick up here instead of respawning a second panel.
		if elapsed>.251:location=move_toward(location,1.,dt/.219)
		lift=move_toward(lift,smoothstep(.55,.799,elapsed),dt/.225)
		seated=move_toward(seated,smoothstep(.638,.895,elapsed),dt/.15)
		pushed=move_toward(pushed,smoothstep(1.25,1.44,elapsed),dt/.11)
	else:
		pushed=move_toward(pushed,0.,dt/.08)
		if pushed<=0.:seated=move_toward(seated,0.,dt/.14)
		if seated<=0.:lift=move_toward(lift,0.,dt/.19)
		if lift<=0.:location=move_toward(location,0.,dt/.44)
	var p=STORE.lerp(PICKUP,smoothstep(0.,1.,location))
	# First clear the stone ledge, then enter the deeper part of the slot.
	p.z=lerpf(STORE.z,PICKUP.z,smoothstep(.78,1.,location))
	p.y=lerpf(p.y,SEAT.y,lift)
	p.z=lerpf(p.z,SEAT.z,seated)
	# A short elastic displacement and the nearby guard's blink share the
	# impact time. Neither affects the logical hole or combat cooldowns.
	var age=sim.pane.age-struck_at
	blink=0.
	if secured and age<.235:
		p.z-=.0045*sin(age*86.)*exp(-age*20.)*(1.-smoothstep(.12,.18,age))
		blink=smoothstep(.034,.081,age)*(1.-smoothstep(.102,.235,age))
	beam=Transform3D(Basis(Vector3.BACK,.012*sin(PI*lift)),p)

func support(sign_x):
	return beam*Vector3(-.445+.13735*sign_x,-HALF.y,.010)

func pin(sign_x):
	return beam*Vector3(sign_x*PIN_X,.012,-.081+TRAVEL*pushed)

func pressure(sign_x):
	var grip=smoothstep(.523,.552,elapsed)
	var button=0.
	if sign_x==side:
		grip*=1.-smoothstep(.85,.9,elapsed)
		button=smoothstep(1.225,1.365,elapsed)
	return Vector2(grip,button)*(1.-release)
