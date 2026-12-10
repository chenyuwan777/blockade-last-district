extends RefCounted
# One read-only gate for buttons, shortcuts, queued orders and world clicks.
const Medicine = preload("res://scripts/field_medicine.gd")
const LABELS={"move":"移动","attack_move":"接敌","garrison":"驻防","room_move":"室内移动","retreat":"撤退","heal":"自救","aid":"派医疗兵","resupply":"补给","repair":"修复","hold":"坚守","face":"观察","grenade":"手雷","interact":"搜索"}

static func check(sim,s:Dictionary,order:Dictionary,target_known=true) -> Dictionary:
	var kind=order.kind;var target:Vector2=order.target;var floor_index=int(order.get("floor",0))
	var b=sim.building_by_id(order.building_id)
	var alive=sim._living(s)
	var reason=""
	if sim.phase not in ["preparation","combat"]:reason="行动已经结束"
	elif alive.is_empty():reason="没有存活队员"
	elif not LABELS.has(kind):reason="未知命令"
	elif not target.is_finite():reason="无效目标位置"
	elif kind=="heal":
		if not alive.any(func(m):return m.hp<m.max_hp-0.1):reason="没有伤员"
		elif s.medkits<=0:reason="随身医疗包耗尽，需先补给"
		elif s.order in ["heal", "aid"]:reason="正在救治"
		elif Medicine.own_patient(sim,s).is_empty():reason="请等待伤员到达楼梯平台或完成已有救治"
	elif kind=="aid":
		reason=Medicine.check(sim,s,order.get("patient_id","")).message
	elif kind=="grenade":
		if sim.phase!="combat":reason="行动开始后才能投掷"
		elif s.grenades<=0:reason="手雷已用完"
		elif s.grenade_cooldown>0:reason="手雷冷却 %.1f 秒"%s.grenade_cooldown
		elif target_known and not alive.any(func(m):return m.pos.distance_to(target)<=22 and sim._firing_line_clear(m,target)):reason="超出投掷距离或被建筑遮挡"
	elif kind=="repair":
		if sim.resources.parts<5:reason="至少需要 5 个零件"
		elif target_known:
			if b.is_empty():reason="请选择要修复的建筑"
			elif b.hp>=b.max_hp and b.door_hp>=b.door_max_hp and not (b.id=="power" and not sim.resources.power):reason="建筑无需维修"
	elif kind=="resupply":
		if b.is_empty():
			var clinic=sim.building_by_id("clinic")
			b=clinic if s.medkits<=0 and sim.resources.medicine>0 and clinic.secured and clinic.hp>0 else sim.building_by_id("warehouse")
		if b.hp<=0 or not b.secured:reason="先派小队控制补给建筑"
		elif sim.resources.ammo<=0 and sim.resources.medicine<=0:reason="城区补给已耗尽"
	elif target_known and kind in ["garrison","room_move"]:
		if b.is_empty() or b.hp<=0:reason="目标建筑不可进入"
		elif floor_index<0 or floor_index>=b.floors:reason="目标楼层不存在"
		elif kind=="garrison":
			if b.id==s.building_id and s.order=="hold" and s.floor==floor_index and alive.all(func(m):return not sim._on_stairs(m) and m.slot>=0 and m.pos.distance_to(b.slots[m.slot])<1):reason="已经在此楼层驻窗"
			elif b.capacity-sim._occupied_slots(b.id,s.id,floor_index).size()<alive.size():reason="%dF 窗位不足"%(floor_index+1)
		elif not sim.is_interior_walkable(b,target,floor_index):reason="目标被家具、墙壁或楼梯井阻挡"
		elif sim._room_formation(b,target,floor_index,alive.size()).size()!=alive.size():reason="此处空间不足，无法安排全队"
	elif target_known and kind in ["move","attack_move"] and not sim.is_walkable(target):reason="请选择可通行的街道"
	elif target_known and kind=="face" and target.distance_squared_to(s.pos)<0.01:reason="请选择不同的观察方向"
	if reason=="" and target_known and kind in ["move","attack_move","grenade","face"] and (target.x<1 or target.y<1 or target.x>95 or target.y>87):reason="目标超出城区"
	return {"ok":reason=="","message":reason}

static func availability(sim,ids:Array,kind:String,target=Vector2.ZERO,bid="",level=0,target_known=false) -> Dictionary:
	var accepted=[];var rejected=[];var wounded=0;var costs=0
	for s in sim.squads:
		if s.id not in ids:continue
		var result=check(sim,s,{"kind":kind,"target":target,"building_id":bid,"floor":level},target_known)
		if result.ok:
			accepted.append(s.id)
			if kind=="heal":
				wounded+=1;costs+=1
		else:rejected.append("%s：%s"%[s.name,result.message])
	var hint="；".join(rejected)
	if ids.is_empty():hint="请先选择小队（1–4）"
	elif kind=="heal" and not accepted.is_empty():hint="优先自救 %d 名伤员 · 消耗 %d 个随身医疗包%s"%[wounded,costs,"\n"+hint if hint!="" else ""]
	return {"ok":not accepted.is_empty(),"message":hint,"accepted":accepted,"rejected":rejected,"wounded":wounded,"cost":costs}

static func order_text(sim,order:Dictionary) -> String:
	var b=sim.building_by_id(order.get("building_id",""))
	var title=LABELS.get(order.kind,order.kind)
	if order.kind == "aid":
		var patient=sim.member_by_id(order.get("patient_id",""))
		return title+" · "+patient.get("name","伤员")
	if not b.is_empty():return "%s · %s %dF"%[title,b.name,int(order.get("floor",0))+1]
	if order.kind in ["move","attack_move","face","grenade"]:return "%s · 街道 %d,%d"%[title,order.target.x,order.target.y]
	return title

static func presentation(sim,s:Dictionary) -> Dictionary:
	var alive=sim._living(s);var wounded=alive.filter(func(m):return m.hp<m.max_hp-0.1)
	wounded.sort_custom(func(a,b):return a.hp/a.max_hp<b.hp/b.max_hp)
	var location="街道";var action=s.status;var stairs=alive.filter(func(m):return sim._on_stairs(m)).size()
	if not alive.is_empty():
		var first=alive[0];var b=sim.building_by_id(first.building_id)
		if not b.is_empty():location="%s %dF"%[b.name,int(first.floor)+1]
		if not alive.all(func(m):return m.building_id==first.building_id and m.floor==first.floor):location="队员分散 · "+location
	if s.order in ["garrison","room_move"]:
		var b=sim.building_by_id(s.target_building)
		var arrived=alive.filter(func(m):return m.building_id==s.target_building and m.floor==s.target_floor and m.path.is_empty()).size()
		action="%s %s%dF · %d/%d"%["正在上楼" if stairs>0 else "前往",b.get("name",""),s.target_floor+1,arrived,alive.size()]
	elif s.order in ["move","attack_move","retreat"]:action="%s → %d,%d"%[LABELS[s.order],s.target.x,s.target.y]
	elif s.order in ["heal","aid"]:
		action=s.status
		if s.get("medical_job",{}).get("stage","") in ["treat","recover"]:action+=" · %.1f秒"%maxf(0,s.action_timer)
	elif s.order=="hold" and s.building_id!="":
		var windows=alive.filter(func(m):return m.slot>=0 and m.path.is_empty()).size()
		action="%d 人已驻窗"%windows if windows>0 else "室内警戒"
	var receipt=sim.command_receipts.get(s.id,{})
	if receipt.get("interrupted",false):action="中断 · "+receipt.message
	return {"location":location,"action":action,"count":alive.size(),"wounded":wounded.size(),"event_member":wounded[0].id if not wounded.is_empty() else "","event":"%s受伤 · %d人待救治"%[wounded[0].name,wounded.size()] if not wounded.is_empty() else ""}
