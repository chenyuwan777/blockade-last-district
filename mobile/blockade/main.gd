extends Node3D
const Simulation=preload("res://scripts/simulation.gd")
const District=preload("res://district.gd")
var sim=Simulation.new()
var world=District.new()
var team=0
var mode="trial"
var speed=1
var window
var callback
var refresh_in=0.0
var save_in=8.0
var running=false
var follow=false
var old_size=Vector2.ZERO
var review_mode=false

func _ready():
	AudioServer.set_bus_mute(0,true)
	review_mode="--review-mode" in OS.get_cmdline_user_args() or not OS.has_feature("web")
	add_child(world)
	new_game("trial")
	running=false
	if OS.has_feature("web"):
		window=JavaScriptBridge.get_interface("window")
		callback=JavaScriptBridge.create_callback(_event)
		window.issueOrder=callback
		window.onGameReady(review_mode)
	_send()

func new_game(kind,data=""):
	var candidate=Simulation.new()
	if data!="":
		var decoded=Marshalls.base64_to_variant(data,false)
		if not decoded is Dictionary or not candidate.from_save(decoded) or candidate.mission.has("escort")!=(kind=="trial"):return false
		candidate.paused=true
	elif kind=="trial":candidate.Escort.setup(candidate)
	sim=candidate
	mode=kind
	running=true
	team=0
	speed=1
	save_in=8.0
	overview()
	return true

func overview():
	world.inspect({},0)
	world.zoom=1
	world.focus=Vector2(48,44)
	world.position_camera()
	follow=false

func encode():
	return Marshalls.variant_to_base64(sim.to_save(),false)

func save():
	if window and running:
		window.rememberGame(mode,encode() if sim.phase in ["preparation","combat"] else "")
	save_in=8.0

func _event(args):
	if args.size()!=1:return
	var obj=JSON.parse_string(str(args[0]))
	if not obj is Dictionary:return
	var result=dispatch(obj)
	if window and result!="":window.flashReport(result)
	_send()

func inspect(b,f):
	if b.is_empty():return
	world.inspect(b,clampi(f,0,b.floors-1))
	world.focus=b.pos
	var view=get_viewport().get_visible_rect().size
	var ratio=view.x/maxf(1,view.y)
	world.zoom=clampf(maxf(101,86*ratio)/maxf(b.size.x+7,(b.size.y+10)*ratio),1,6)
	world.position_camera()
	follow=false

func dispatch(d):
	var op=d.get("op","")
	var s=sim.squads[team]
	var ids=[s.id]
	var b=sim.building_by_id(world.building)
	var result={}
	match op:
		"new","load":
			if d.mode not in ["trial","action"]:return "未知任务"
			if not new_game(d.mode,d.get("data","")):
				if window:window.alert("无法读取此存档，请从行动档案重新开始。")
				return "读档失败"
			if mode=="trial":
				world.focus=Vector2(48,47)
				world.zoom=2.35
				world.position_camera()
			save()
		"menu","suspend":
			sim.paused=true
			save()
			if op=="menu":
				running=false
				overview()
		"start":sim.start();sim.paused=false;save()
		"pause":sim.paused=not sim.paused;save()
		"speed":speed=2 if speed==1 else 1
		"select":
			team=clampi(int(d.team),0,3)
			if follow:world.focus=sim.squads[team].pos
		"follow":
			if s.building_id!="":inspect(sim.building_by_id(s.building_id),s.floor)
			else:
				world.inspect({},0)
				world.focus=s.pos
				world.zoom=5.9
				follow=true
			world.position_camera()
		"overview":overview()
		"view":
			follow=false
			var w=world.scale_width
			world.focus.x=clampf(world.focus.x-d.get("dx",0.0)*w,1,95)
			world.focus.y=clampf(world.focus.y-d.get("dy",0.0)*w*1.13,1,87)
			world.zoom=clampf(world.zoom*d.get("factor",1.0),1.0,8.0)
			world.position_camera()
		"inspect":inspect(sim.building_by_id(d.id),int(d.get("floor",0)))
		"garrison":
			if b.is_empty():return "先点一栋建筑"
			result=sim.issue_floor(ids,b.id,world.level)
		"aid":result=sim.issue_aid(["charlie"],str(d.member))
		"search":result=sim.issue_interaction(ids,str(d.id))
		"junction":result=sim.issue(ids,"move",Vector2(48,44))
		"hold","heal","retreat","repair","resupply":
			result=sim.issue(ids,op,Vector2.ZERO,world.building if op in ["repair","resupply"] else "")
		"tap":
			var p=world.ground(d.x,d.y)
			var kind=d.get("kind","move")
			if kind not in ["move","attack_move","grenade"]:return ""
			if kind=="move":
				if not b.is_empty() and Rect2(b.pos-b.size/2,b.size).has_point(p):
					return sim.issue_floor_position(ids,b.id,world.level,p).message
				for house in sim.buildings:
					if Rect2(house.pos-house.size/2,house.size).has_point(p):
						inspect(house,0)
						return ""
				if p.distance_to(Vector2(48,44))<3.5:p=Vector2(48,44)
			result=sim.issue(ids,kind,p)
	if not result.is_empty():return result.get("message","")
	return ""

func state():
	var squads=[]
	for s in sim.squads:
		var a=sim.Commands.presentation(sim,s)
		a.name=s.name.get_slice(" · ",1)
		a.ammo=s.ammo
		a.kits=s.medkits
		a.grenades=s.grenades
		a.pt=world.point(s.pos,s.floor*3.4+2.0)
		a.color="#"+s.color.to_html(false)
		var members=[]
		for m in s.members:
			members.append({"id":m.id,"name":m.name,"hp":ceili(m.hp),"max":int(m.max_hp),"task":m.task,"rank":m.rank_name,"ammo":m.ammo,"reserve":m.reserve})
		a.members=members
		squads.append(a)
	var sites=[]
	var room={}
	for b in sim.buildings:
		var h=b.floors*3.4
		if world.building==b.id:
			h=world.level*3.4
			var layout=sim.City.floor_layout(b,world.level)
			var objects=[]
			for obj in layout.furniture:
				if obj.action!="" and not sim.searched.has(obj.id):
					objects.append({"id":obj.id,"name":obj.label,"pt":world.point(obj.pos,h+obj.height+0.48)})
			room={"name":b.name,"id":b.id,"floor":world.level,"floors":b.floors,"title":layout.floor_name,"items":objects,"hp":int(b.hp),"door":int(b.door_hp),"secured":b.secured,"left":0 if b.rescued else b.civilians}
		sites.append({"id":b.id,"pt":world.point(b.pos,h+0.3),"safe":b.secured,"rescued":b.rescued})
	var civilians=[]
	for c in sim.civilians:
		if c.hp>0 and not c.rescued:civilians.append({"pt":world.point(c.pos,2),"task":c.task})
	var targets=[]
	for z in sim.enemies:
		if z.hp>0:targets.append(world.point(z.pos,z.elevation+1.5))
	var queued=[]
	for m in sim.squads[team].members:
		if m.hp<=0 or m.path.is_empty():continue
		queued.append(world.point(m.pos,m.elevation))
		for p in m.path:queued.append(world.point(p,m.elevation))
		break
	return {"live":running,"phase":sim.phase,"time":int(sim.time),"speed":speed,"paused":sim.paused,"trial":mode=="trial","wave":sim.wave,
		"team":team,"squads":squads,"sites":sites,"room":room,"info":sim.log[0] if sim.log.size() else "","kills":sim.kills,
		"people":civilians,"enemies":targets,"path":queued,"junction":world.point(Vector2(48,44)),"zoom":world.zoom,
		"rescued":sim.mission.rescued,"ready":sim.mission.evac_ready,"evac":sim.mission.evacuated,"result":sim.mission.result,
		"parts":sim.resources.parts,"power":sim.resources.power,"ammo":sim.resources.ammo,"meds":sim.resources.medicine}

func _send():
	if window:window.receiveGame(JSON.stringify(state()))
	refresh_in=0.1

func _process(dt):
	if not running:return
	var finished=sim.phase in ["victory","defeat"]
	if not sim.paused and not finished:
		for i in range(speed):sim.tick(dt)
		save_in-=dt
		if save_in<=0 or sim.phase in ["victory","defeat"]:save()
	var view=get_viewport().get_visible_rect().size
	if view!=old_size:
		old_size=view
		if world.building!="":inspect(sim.building_by_id(world.building),world.level)
	if follow:world.focus=sim.squads[team].pos
	world.position_camera()
	world.sync(sim,sim.squads[team].id,dt*speed)
	refresh_in-=dt
	if refresh_in<=0:_send()
