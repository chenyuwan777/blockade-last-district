extends RefCounted
## One medic, three numbered rolls. Until the seal tears, the roll in
## Zhou's hand can go back into its original compartment.
const COUNT=3
const PICK=.7
const OPEN=1.35
const WRAP=1.97
const SEAL=3.22
const FINISH=3.58
const RECOVERY=24.
var patient=-1
var medic=3
var returning=0
var dock=Vector3.ZERO
var origin=Vector3.ZERO
var side="R"
var direction=Vector3.ZERO
var elapsed=0.
var held=false
var opened=false
var used=0
var completed=0
var packets=[]
var serial=0
var casualty
var token=-1
var last_hit=-1
var dressing={}
var facing=0.
var approach={}
var space=preload("res://hold/night/care_space.gd").new()
var site={}
var stage=""
var escort_hit=-1
var home_slot=-1

func preview(sim,index):
	var why=reason(sim,index)
	if why!="":return why
	if sim.team[index].station>=0:return "Y  呼叫周岳  ·  %d 卷"%stocked()
	var plan=space.plan(sim,index)
	return "Y  %s · %s\n靠边 %.1f 秒  接近 %.1f 秒"%[plan.name,plan.risk,plan.first/60.,plan.second/60.]

func blocked(sim,index,line):
	if site.is_empty() or index in [patient,medic]:return false
	var points=sim.plan(sim.team[index],line).points
	if not sim.relief.clear_of(points,origin,.65) or not sim.relief.clear_of(points,dock,.65):return true
	if stage=="escape":return sim.relief._crosses(points,[site.escape,site.approach])
	if stage=="approach":return sim.relief._crosses(points,[site.approach])
	return false

func send(sim,index,plan):
	var doc=sim.team[medic]
	casualty=sim.team[index]
	patient=index
	site=plan
	side=casualty.wound.side
	dock=plan.dock
	origin=plan.origin
	direction=plan.direction
	facing=plan.facing
	serial+=1
	token=casualty.wound.serial
	last_hit=casualty.get("last_hit",-1)
	escort_hit=doc.get("last_hit",-1)
	returning=doc.goal
	home_slot=doc.slot
	stage="escape"
	elapsed=0.
	approach={"seconds":site.second/60.,"wait":"","points":site.approach}
	casualty.erase("resume_post")
	casualty.job="shelter"
	casualty.slot=-1
	casualty.task="前往"+site.name
	space.launch(sim,casualty,site.escape)
	doc.job="aid"
	sim.history.append([sim.time,index,medic,"shelter"])
	sim.notify("%s · 靠边 %.1f 秒 · 周岳接近 %.1f 秒 · %s"%[site.name,site.first/60.,site.second/60.,site.risk],3.)
	return true

func travel(sim):
	var doc=sim.team[medic]
	if casualty.get("last_hit",-1)!=last_hit or doc.get("last_hit",-1)!=escort_hit or casualty.wound.serial!=token or doc.has("reaction"):
		stop(sim,"再受击 · 救护中断")
		return false
	if space.danger(sim,origin,dock)==INF:
		stop(sim,"近敌逼近 · 清理后再呼叫")
		return false
	if stage=="escape":
		if casualty.moving:
			casualty.task="靠向"+site.name
			return false
		if casualty.point.distance_to(origin)>.025:
			stop(sim,"已离开掩体 · 请重新呼叫")
			return false
		if space.path_risk(sim,site.approach) or sim.team.any(func(m):return m.id not in [patient,medic] and m.hp>0 and not sim.relief.clear_of(site.approach,m.point,.56)):
			stop(sim,"接近路线被挡 · 腾出通道后再呼叫")
			return false
		space.launch(sim,doc,site.approach)
		# Once actually deployed off post, the medic can be relieved by a
		# teammate. Keep the preference, never evict the new occupant.
		doc.slot=-1
		stage="approach"
	casualty.heading=rotate_toward(casualty.heading,facing,.108)
	if elapsed<=0.:casualty.task=site.name+" · 护肩待救"
	return true

func disband(sim,doc,success,redirect):
	var man=casualty
	var was_waiting=stage=="escape"
	site={}
	stage=""
	man.job=""
	man.task="掩体待命" if success else "救护中断"
	man.target=-1
	man.station=-1
	man.slot=-1
	man.moving=false
	man.waiting=false
	man.erase("course")
	man.pivot_left=0
	doc.job=""
	if not was_waiting and doc.hp>0. and not redirect:
		doc.job="aid"
		if not send_home(sim,doc,returning,home_slot):
			doc.slot=-1
			sim.halt(medic)
	if success and man.hp>0:
		man.resume_post=man.get("last_post",[man.goal,-1])
		man.task="等待周岳让行"

func send_home(sim,m,post,slot):
	if slot>=0 and sim.seat_open(m.id,post,slot) and sim.assign(m.id,post,"",slot):return true
	var home=casualty.get("last_post",[]) if m.id==medic and casualty!=null else []
	for dest in [post,2,1,0,3]:
		for seat in 2:
			if [dest,seat]==home or not sim.seat_open(m.id,dest,seat):continue
			if sim.assign(m.id,dest,"",seat):return true
	if not home.is_empty() and sim.seat_open(m.id,home[0],home[1]):return sim.assign(m.id,home[0],"",home[1])
	return false

func resume(sim):
	for man in sim.team:
		if man.get("sheltered",false) and man.station>=0 and not man.moving and man.slot>=0:
			man.line=sim.route_for(man.station,man.slot)
			man.meter=sim.length(man.line)
			man.destination=man.line
			man.turn=man.meter
			man.erase("sheltered")
		if not man.has("resume_post"):continue
		var doc=sim.team[medic]
		if doc.hp>0 and doc.moving and doc.get("sheltered",false):continue
		var home=man.resume_post
		man.erase("resume_post")
		if man.hp<=0 or man.moving:continue
		if not send_home(sim,man,home[0],home[1]):
			man.task="掩体待命"
			sim.notify("回防受阻 · 清空通道后另选空席")


func stocked():
	return COUNT-used-int(held and not opened)

func reason(sim,index):
	if patient>=0:return "周岳正在救护"
	if index<0 or index>=medic:return "请先选中受伤的队友"
	var man=sim.team[index]
	var doc=sim.team[medic]
	if man.has("resume_post"):return "正在回防 · 退格可取消"
	if sim.finished() or man.hp<=0. or doc.hp<=0.:return "队员已倒下"
	if not man.has("wound") or man.hp>=man.max_hp:return "没有待包扎的伤口"
	if man.wound.part!="shoulder":return "这卷绷带用于肩臂伤"
	if man.moving or man.interacting:return "先退出楼梯再呼叫" if sim.stair_owner==index or man.get("sidestep",0)>0 else "退格停步后再呼叫"
	if doc.job!="" or doc.interacting:return "周岳正在执行任务"
	if stocked()<=0:return "绷带已用完"
	if man.station<0:
		if not sim.relief.active.is_empty() or doc.moving:return "等周岳站稳或换防结束"
		if man.job!="" or man.has("reaction") or doc.has("reaction"):return "先脱离交手再呼叫"
		return space.plan(sim,index).get("reason","")
	return ""

func request(sim,index):
	var why=reason(sim,index)
	if not why.is_empty():
		sim.notify(why)
		return false
	var man=sim.team[index]
	var doc=sim.team[medic]
	if man.station<0:
		var plan=space.plan(sim,index,true)
		if plan.has("reason"):
			sim.notify(plan.reason)
			return false
		return send(sim,index,plan)
	# Approach along the same connected branch, stopping on the injured
	# side. The home slot remains reserved during the temporary absence.
	origin=man.point
	facing=-PI*.5 if man.station==0 else 0.
	side=man.wound.side
	direction=Vector3.RIGHT.rotated(Vector3.UP,facing)*(1. if side=="L" else -1.)
	dock=origin+direction*.684-Vector3.BACK.rotated(Vector3.UP,facing)*.078
	if sim.team.any(func(other):return other!=doc and other!=man and other.hp>0 and other.point.distance_to(dock)<.38):
		sim.notify("伤侧被占 · 先调开旁边的队员")
		return false
	sim.relief.interrupt(sim,medic,"前往救护")
	sim.relief.interrupt(sim,index,"接受救护")
	sim.relief.release_stop(sim,doc)
	patient=index
	casualty=man
	token=man.wound.serial
	returning=doc.goal
	elapsed=0.
	serial+=1
	doc.destination=man.destination.duplicate()
	doc.destination.pop_back()
	# Walk around the patient instead of crossing through their position.
	var behind=-Vector3.BACK.rotated(Vector3.UP,facing)*.52
	if (doc.destination.back()-origin).dot(direction)<.1:
		doc.destination.append(origin+behind-direction*.41)
		doc.destination.append(dock+behind)
	doc.destination.append(dock)
	approach=sim.plan(doc,doc.destination)
	doc.turn=approach.turn
	sim.set_course(doc,approach)
	doc.stopping=false
	doc.station=-1
	doc.target=-1
	doc.pitch=0.
	doc.job="aid"
	doc.moving=true
	doc.task="前往"+man.name+"身边"
	sim.history.append([sim.time,medic,man.goal,"aid"])
	sim.notify("周岳 → "+man.name+" · "+("左" if side=="L" else "右")+"肩包扎 · 接近 "+sim.eta(approach))
	return true

func stop(sim,reason_text,redirect=false):
	if patient<0:return
	var doc=sim.team[medic]
	if elapsed>0. or casualty.get("receiving",false):
		casualty.interacting=false
		casualty.erase("receiving")
	if opened and casualty.has("wound"):packets.back().discarded=true
	doc.interacting=false
	doc.elapsed=0.
	var success=elapsed>=FINISH and not casualty.has("wound")
	held=false
	opened=false
	elapsed=0.
	patient=-1
	if not site.is_empty():
		disband(sim,doc,success,redirect)
	elif not redirect and doc.hp>0.:
		# Keep job set through assign's duplicate-order check.
		if not sim.assign(medic,returning):
			doc.job=""
			sim.halt(medic)
	else:doc.job=""
	casualty=null
	sim.notify(reason_text)

func step(sim,dt):
	if patient<0:return
	var doc=sim.team[medic]
	if doc.hp<=0 or doc.job!="aid" or not is_same(sim.team[patient],casualty) or casualty.hp<=0 or not casualty.has("wound"):
		stop(sim,"救护停止 · 队员离开或倒下")
		return
	if not site.is_empty():
		if not travel(sim):return
	if casualty.moving or (casualty.station<0 and site.is_empty()) or casualty.point.distance_to(origin)>.025:
		stop(sim,"救护停止 · 队员离开或倒下")
		return
	if doc.moving:
		if not doc.waiting:doc.task="赶往"+casualty.name+"身边"
		return
	if doc.point.distance_to(dock)>.035 or absf(doc.point.y-casualty.point.y)>.05 or doc.point.distance_to(casualty.point)>.75:
		stop(sim,"救护停止 · 无法接近伤员")
		return
	if not site.is_empty():stage="dress"
	doc.heading=atan2(-direction.x,-direction.z)
	if elapsed<=0.:
		# The patient can keep defending the stairs until the attacker
		# is down. Never bind the arm through an active recoil or reload.
		if casualty.has("reaction") or casualty.reload>0. or doc.reload>0. or sim.hostiles.any(func(m):return m.hp>0 and m.point.distance_to(origin)<1.25):
			doc.task="等待近身交手结束"
			return
		if casualty.wound.part!="shoulder" or casualty.wound.side!=side:
			stop(sim,"伤处改变 · 请重新派遣")
			return
		last_hit=casualty.get("last_hit",-1)
		casualty.receiving=true
		casualty.interacting=true
		casualty.target=-1
		casualty.pitch=0.
		casualty.heading=facing
		casualty.task="接受包扎"
		doc.interacting=true
	if casualty.wound.serial!=token or casualty.get("last_hit",-1)!=last_hit or doc.has("reaction"):
		stop(sim,"再受击 · 救护中断")
		return
	elapsed+=dt
	doc.elapsed=elapsed
	doc.task="收枪开包" if elapsed<PICK else "取出绷带" if elapsed<OPEN else "按压伤口" if elapsed<WRAP else "缠绕绷带" if elapsed<SEAL else "固定收尾"
	if elapsed+.000001>=PICK:held=true
	if elapsed+.000001>=OPEN and not opened:
		opened=true
		used+=1
		packets.append({"id":used,"time":sim.time,"p":doc.point-direction*.16,"discarded":false})
	if elapsed>=FINISH and site.is_empty():finish(sim)

func after_contact(sim):
	if site.is_empty():return
	var doc=sim.team[medic]
	if casualty.hp<=0. or doc.hp<=0. or casualty.get("last_hit",-1)!=last_hit or doc.get("last_hit",-1)!=escort_hit:
		stop(sim,"再受击 · 救护中断")
	elif elapsed>=FINISH:finish(sim)

func finish(sim):
	completed+=1
	casualty.hp=minf(casualty.max_hp,casualty.hp+RECOVERY)
	casualty.erase("wound")
	dressing[patient]=side
	sim.history.append([sim.time,patient,used,"dressed"])
	stop(sim,casualty.name+"包扎完成 · 剩余 %d 卷"%stocked())
