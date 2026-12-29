extends RefCounted
## Dimensions shared with the apartment. Distances are metres. The graph
## has one sloping edge and no connections through the stairwell void.
const Pace=preload("res://hold/night/stair_clock.gd")
const H=Pace.S.H
const LEFT=-1.65
const RIGHT=1.91
const WEST=[[-5.95,-3.95],[-2.38,3.51],[5.115,5.96]]
const EAST=[[-5.95,-4.32],[-3.10,-1.73],[-.54,3.51],[5.115,5.96]]
const COUNTER=Vector3(2.86,.901,4.188)
const TOP_SIZE=Vector3(2.334,.073,.865)
const PAD=.255
const SEPARATION=.585
const SPOTS=[
	["卧室墙角",Vector3(-2.26,H,-1.06),Vector3.FORWARD],
	["餐厅隔墙",Vector3(2.51,H,1.91),Vector3.BACK],
	["东柜台",Vector3(3.22,0.,3.08),Vector3.LEFT],
	["西柜台",Vector3(-3.22,0.,3.08),Vector3.RIGHT]]
const NODES=[Pace.TOP,Pace.BASE,Pace.S.HUB,Vector3(-.84,H,-3.39),Vector3(.412,H,-3.39),
	Vector3(-2.23,H,-3.19),Vector3(-2.23,H,-1.95),Vector3(-4.94,H,4.32),Vector3(-4.94,H,3.18),
	Vector3(2.51,H,4.31),Vector3(2.51,H,3.07),Vector3(4.055,H,4.53),Vector3(2.93,H,4.43),
	Vector3(-.84,H,2.99),Vector3(-.84,H,-2.13),Vector3(.61,H,-4.22),Vector3(-.86,H,-4.24),
	Vector3(.412,0.,3.12),Vector3(.17,0.,5.73),Vector3(-1.12,0.,3.07),Vector3(1.21,0.,3.07),
	Vector3(-1.06,0.,4.66),Vector3(1.0,0.,4.66),Vector3(.36,0.,5.1),Vector3(-.36,0.,5.1)]
var walls=[]
var solid=[]
var edges=[]
var cached=[]
var proposal={}

func rect(y,x,z,w,d,cover=false):
	var box=AABB(Vector3(x-w*.5,y-.05,z-d*.5),Vector3(w,.35,d))
	solid.append(box.grow(PAD))
	if cover:walls.append(box)

func _init():
	for x in [LEFT,RIGHT]:
		for span in (WEST if x==LEFT else EAST):rect(H,x,(span[0]+span[1])*.5,.18,span[1]-span[0]+.05,true)
	for p in [[-3.815,.32,4.31,.16],[3.946,.32,4.,.16],[3.946,-2.775,4.,.16]]:rect(H,p[0],p[1],p[2],p[3],true)
	# Railing, hall bench, arm of the sofa, dining seats, table, bed,
	# slippers, supply crates, desk, cupboards and side racks.
	for p in [[.755,.011,1.81,4.778],[-1.35,1.53,.36,1.14],[-3.49,3.19,2.28,.94],[-3.64,2.05,1.31,.68],
		[3.95,2.46,1.57,1.06],[4.18,3.29,.65,.65],[3.68,1.63,.65,.65],[-4.535,-4.13,2.03,2.68],
		[-2.72,-3.27,.23,.37],[-3.0,-3.47,.23,.4],[-4.22,-2.02,1.3,.54],[-5.32,5.48,1.03,.57],
		[4.6,.74,2.05,.59],[-2.6,-5.47,1.42,.72],[.98,-4.94,.69,.45],[1.25,5.46,.3,.3]]:rect(H,p[0],p[1],p[2],p[3])
	for s in [-1,1]:
		rect(0.,s*COUNTER.x,COUNTER.z,TOP_SIZE.x,TOP_SIZE.z,true)
		rect(0.,s*4.45,-.33,.61,6.)
		rect(0.,s*1.064,6.796,.161,1.846)
	for j in NODES.size():edges.append([])
	for j in NODES.size():
		for k in j:
			if (k==0 and j==1) or clear_line(NODES[j],NODES[k]):
				edges[j].append(k)
				edges[k].append(j)

func clear_line(a,b):
	if absf(a.y-b.y)>.001:return false
	for box in solid:
		if box.intersects_segment(a,b)!=null:return false
	return true

func screened(a,b):
	if absf(a.y-b.y)>.001:return false
	for box in walls:
		if box.intersects_segment(a,b)!=null:return true
	return false

func unoccupied(a,b,people):
	for point in people:
		if Geometry3D.get_closest_point_to_segment(point,a,b).distance_to(point)<SEPARATION:return false
	return true

func route(start,end,people):
	if start.distance_to(end)<.002:return [start]
	var nodes=NODES+[start,end]
	var links=edges.duplicate(true)
	var source=NODES.size()
	var target=source+1
	for j in [source,target]:
		links.append([])
		for k in j:
			var p=nodes[j]
			if (p.y>.001 and p.y<H-.001 and k<2) or clear_line(p,nodes[k]):
				links[j].append(k)
				links[k].append(j)
	var costs=[]
	costs.resize(nodes.size())
	costs.fill(INF)
	costs[source]=0.
	var via={}
	var queue=[source]
	while not queue.is_empty():
		var best=queue.front()
		for j in queue:
			if costs[j]<costs[best]:best=j
		queue.erase(best)
		if best==target:break
		for j in links[best]:
			var a=nodes[best]
			var b=nodes[j]
			var next=costs[best]+a.distance_to(b)
			if next>=costs[j] or not unoccupied(a,b,people):continue
			costs[j]=next
			via[j]=best
			if j not in queue:queue.append(j)
	if not via.has(target):return []
	var path=[end]
	while target!=source:
		target=via[target]
		if nodes[target].distance_to(path[0])>.0001:path.push_front(nodes[target])
	return path

func obstacles(g,id,exclude=-1):
	var people=[]
	for m in g.team:
		if m.id==id or m.id==exclude or m.hp<=0.:continue
		people.append(m.point)
		if m.moving:people.append(m.destination.back())
	return people

func danger(g,origin,dock):
	var cost=0.
	for e in g.hostiles:
		if e.hp<=0. or e.stage not in ["shop","stairs","landing","gate"]:continue
		if e.stage=="gate" and g.door>0.:continue
		if absf(origin.y-e.point.y)>1.25:continue
		var source=Vector3(e.point.x,origin.y,e.point.z)
		for end in [origin,dock]:
			var gap=source.distance_to(end)
			if gap>6.:continue
			var wall=screened(source,end)
			if not wall and gap<2.8 or gap<1.28 or origin.y<.1 and gap<2.1:return INF
			cost+=maxf(0.,6.-gap)*(.15 if wall else 1.8)
	return cost

func path_risk(g,path):
	for e in g.hostiles:
		if e.hp<=0 or e.stage not in ["stairs","landing","shop"]:continue
		if not g.relief.clear_of(path,e.point,1.36):return true
	return false

func duration(g,m,path):
	return ceili(Pace.traverse(path,0.,g.length(path),g.style_of(m),INF)[1]*60.-.00001)

func plan(g,id,refresh=false):
	var m=g.team[id]
	var doc=g.team[3]
	var key=[id,m.wound.side,g.door,g.stair_owner,g.hostiles.filter(func(e):return e.stage in ["stairs","shop","gate","landing"]).map(func(e):return [e.stage,e.hp,e.point]),g.team.map(func(x):return [x.point,x.goal,x.slot,x.moving,x.hp,x.job,x.gait])]
	if not refresh and cached==key:return proposal
	cached=key
	proposal={}
	var score=INF
	var why="掩体或伤侧被占 · 调开队友后再试"
	var others=obstacles(g,id,3)
	var sign_x=1. if m.wound.side=="L" else -1.
	for entry in SPOTS:
		var origin=entry[1]
		if absf(origin.y-m.point.y)>.01:continue
		var right=entry[2]*sign_x
		var facing=atan2(-right.z,right.x)
		var dock=origin+entry[2]*.684-Vector3.BACK.rotated(Vector3.UP,facing)*.078
		if not clear_line(origin,dock) or not unoccupied(origin,dock,others):continue
		var risk=danger(g,origin,dock)
		if risk==INF:
			why="掩体有近敌 · 先清理来敌或换层"
			continue
		var escape=route(m.point,origin,others+[doc.point])
		var approach=route(doc.point,dock,others+[origin])
		if escape.is_empty() or approach.is_empty():continue
		if path_risk(g,escape) or path_risk(g,approach):
			why="救护路线有近敌 · 先清空通道"
			continue
		if g.stair_owner not in [-1,3] and origin.y!=doc.point.y:
			why="楼梯通行中 · 等队友离开再呼叫"
			continue
		var conflict=false
		for other in g.team:
			if other.id in [id,3] or not other.moving or other.hp<=0:continue
			if g.relief._crosses(g.plan(other,other.destination).points,[escape,approach]):conflict=true
		if conflict:
			why="队友正在经过 · 等通道空出再呼叫"
			continue
		var first=duration(g,m,escape)
		var second=duration(g,doc,approach)
		var cost=(first+.25*second)/60.+risk
		if cost>=score:continue
		score=cost
		proposal={"name":entry[0],"origin":origin,"dock":dock,"facing":facing,"direction":entry[2],
			"escape":escape,"approach":approach,"first":first,"second":second,"risk":"柜台只遮腰" if origin.y<.1 else ("附近有敌" if risk>0. else "隔墙掩护")}
	if proposal.is_empty():proposal={"reason":why}
	return proposal

func launch(g,m,path):
	m.sheltered=true
	m.stopping=false
	m.arrived_now=false
	m.target=-1
	m.pitch=0.
	if path.size()==1:
		m.station=-1
		m.moving=false
		return
	g.relief.start(g,m,path)
