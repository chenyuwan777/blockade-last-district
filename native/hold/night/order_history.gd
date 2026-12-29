extends RefCounted
## Edits exist only during one deployment or tactical pause. Keep rig and
## simulation objects live. Health, ammo, supplies, contacts and clocks
## are deliberately not part of the reversible command data.
const GUARD=["last_post","resume_post","sheltered","sidestep","relieving","line","meter","hold_slot","arrived_now","carry","sector","course","pivot_left","progress","goal","slot","station","target","task","job","gait","pitch","moving","waiting","interacting","turn","destination","elapsed","stopping","receiving"]
const ORDERS=["focus","door_worker","board_worker","work","repair","return_post"]
const AID=["home_slot","site","stage","escort_hit","patient","returning","dock","origin","side","direction","elapsed","held","opened","serial","token","last_hit","facing","approach"]
var past=[]
var future=[]

func clear():
	past.clear()
	future.clear()

func fields(source,keys):
	var result={}
	for name in keys:
		if name in source:result[name]=source.get(name)
	return result

func capture(g):
	if g.mode not in ["ready","paused"]:return {}
	var aid=g.aid
	return {"relief":g.relief.active.duplicate(true),"time":g.time,"team":g.team.map(func(m):return fields(m,GUARD)),
		"jobs":fields(g,ORDERS),"care":fields(aid,AID),"history":g.history.duplicate(),
		"discarded":not aid.packets.is_empty() and aid.packets.back().discarded}

func record(g,before):
	if before.is_empty() or before==capture(g):return
	past.append(before)
	if past.size()>64:past.pop_front()
	future.clear()

func change(g,redo):
	var source=future if redo else past
	var target=past if redo else future
	if g.mode not in ["ready","paused"] or source.is_empty():return false
	if source.back().time!=g.time:
		clear()
		return false
	var care_state=source.back().care
	if not care_state.site.is_empty():
		var wounded=g.team[care_state.patient]
		if wounded.hp<=0. or g.team[g.aid.medic].hp<=0. or not wounded.has("wound") or wounded.wound.serial!=care_state.token or wounded.get("last_hit",-1)!=care_state.last_hit:
			g.notify("伤情已变 · 重新呼叫周岳")
			return false
	var pair=source.back().relief
	if not pair.is_empty():
		for i in 2:
			if g.team[pair.ids[i]].hp!=pair.hp[i]:
				g.notify("伤势已变 · 重新选择换防")
				return false
		if redo and pair.phase==0 and pair.delay==g.relief.TURN_IN:
			var fresh=g.relief.offer(g,pair.who,pair.other)
			if fresh.is_empty() or fresh.seats!=pair.seats or fresh.legs!=pair.legs:
				g.notify("通路已变 · 重新选择换防")
				return false
	var state=source.pop_back()
	target.append(capture(g))
	for j in g.team.size():
		var man=g.team[j]
		for name in GUARD:
			if state.team[j].has(name):man[name]=state.team[j][name]
			else:man.erase(name)
	for name in ORDERS:g.set(name,state.jobs[name])
	var aid=g.aid
	for name in AID:aid.set(name,state.care[name])
	aid.casualty=g.team[aid.patient] if aid.patient>=0 else null
	if not aid.packets.is_empty():aid.packets.back().discarded=state.discarded
	g.relief.active=state.relief
	g.history=state.history
	g.notify("已重做命令" if redo else "已撤销命令")
	return true
