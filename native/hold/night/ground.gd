extends RefCounted
## Short vertical probes against the floors of this apartment. Keep identical
## coordinates in the meshes, foot solver, contact sampling and evidence.
const S=preload("res://hold/defense.gd")
const RUN=S.RUN/S.STEPS
const RISE=S.H/S.STEPS
const MAT=Rect2(-.91,5.856,1.82,.764)
const POOL=Rect2(-.75,6.677,1.18,.65)
const MAT_TOP=.0275
const WATER_TOP=.001
const GRIP=.00025
const DEPTH=.184
const WOOD_TOP=S.H+.009
const LUG_Y=.002
const MAT_CLEARANCE=.195

static func row_z(row:int)->float:return -.142+.025*row

static func on_flight(p:Vector3)->bool:
	return p.x>-.1 and p.x<1.62 and p.z>S.UPPER and p.z<S.LOWER

static func stair(p:Vector3)->int:
	return clampi(ceili((S.LOWER-p.z)/RUN),1,S.STEPS)

static func surface(p:Vector3)->Array:
	if on_flight(p):
		return ["step",stair(p)*RISE]
	if p.y>S.H*.5:
		if p.x>=-1.653 and p.x<=1.912:return ["landing",S.H+.00885]
		return ["wood",WOOD_TOP]
	var uv=Vector2(p.x,p.z)
	if MAT.has_point(uv):return ["mat",MAT_TOP]
	if POOL.has_point(uv):return ["water",WATER_TOP]
	return ["tile",0.]

static func probe(at:Vector3,reach=.004)->Array:
	var hit=surface(at)
	if absf(hit[1]-at.y)>reach:return []
	# All horizontal receivers in this flight have a vertical normal.
	return [hit[0],hit[1],Vector3.UP]

# Moisture belongs to the horizontal receiver at the contact point. A wet
# tabletop above the same XZ or a swinging toe must never wet the sole.
static func wet_lug(p:Vector3,rain)->float:
	if rain==null or absf(p.y-WOOD_TOP)>.0011:return 0.
	var film=rain.films.wood
	var uv=Vector2(p.x,p.z)
	if not film.area.has_point(uv) or surface(p)[0]!="wood":return 0.
	return film.value(uv)

static func sole_center(p:Vector3)->Vector3:
	# A 332 mm boot overhangs a 280 mm tread. Leave clearance at the
	# uphill riser, regardless of which way the toes are pointing.
	if on_flight(p):
		p.z=S.LOWER-stair(p)*RUN+DEPTH
	elif p.y>S.H*.5 and p.x>-.1 and p.x<1.62 and p.z<=S.UPPER and p.z>S.UPPER-DEPTH:
		p.z=S.UPPER-DEPTH
	elif p.y<S.H*.5 and p.z>=S.LOWER and p.z<S.LOWER+DEPTH:
		p.z=S.LOWER+DEPTH
	if p.y<.1 and absf(p.x)<.8:
		# Keep both load-bearing ends on the same side of the raised
		# coir edge. A toe may project over the lower tile.
		var low=MAT.position.y
		var high=MAT.end.y
		if p.z>=low and p.z<=high:p.z=clampf(p.z,low+.122,high-.122)
		elif p.z<low:p.z=minf(p.z,low-MAT_CLEARANCE)
		else:p.z=maxf(p.z,high+MAT_CLEARANCE)
	p.y=surface(p)[1]
	return p

static func clearance(p:Vector3,heading:float)->float:
	# Test the uphill extremity of the sole even if the ankle has already
	# crossed the nosing. Include the lug corners on turns.
	# Include the 2.4 mm projecting nosing and the pitched boot upper.
	var z=.174*absf(cos(heading))+.072*absf(sin(heading))+.003
	var high=surface(p)[1]
	if p.y>2.9 and not on_flight(p):
		var edge=.167*absf(sin(heading))+.071*absf(cos(heading))
		if p.x-edge< -1.653 or p.x+edge>1.912:high=maxf(high,S.H+.009)
	if p.x>-.21 and p.x<1.73 and p.z>S.UPPER-.24 and p.z<S.LOWER+.24:
		var far=p-Vector3.BACK*z
		if far.z<S.UPPER:far.y=S.H
		high=maxf(high,surface(far)[1])
		if p.z<S.UPPER and p.z+z>S.UPPER:high=maxf(high,S.H+.00885)
	if p.y<1. and p.z>5.6 and p.z<7.6:
		if p.z+z>MAT.position.y and p.z-z<MAT.end.y and absf(p.x)<.91:high=maxf(high,MAT_TOP)
		elif p.z+z>POOL.position.y and p.z-z<POOL.end.y and p.x>POOL.position.x-.1 and p.x<POOL.end.x+.1:high=maxf(high,WATER_TOP)
	return high
