extends RefCounted
# Jobs live on their owning squad, so travel, treatment and packing survive a save.
# Health and the provider's kit change together only when hands-on care finishes.
const TREAT_SECONDS = 2.5
const PACK_SECONDS = 0.55
const REACH = 1.2

static func member(sim, id: String) -> Dictionary:
	for squad in sim.squads:
		for person in squad.members:
			if person.id == id: return person
	return {}

static func owner(sim, id: String) -> Dictionary:
	for squad in sim.squads:
		if squad.members.any(func(person): return person.id == id): return squad
	return {}

static func reserved(sim, id: String, except_squad: String = "") -> bool:
	for squad in sim.squads:
		if squad.id != except_squad and squad.get("medical_job", {}).get("patient_id", "") == id: return true
	return false

static func own_patient(sim, squad: Dictionary) -> Dictionary:
	var wounded = sim._living(squad).filter(func(person): return person.hp < person.max_hp - 0.1 and not reserved(sim, person.id, squad.id) and not sim._on_stairs(person))
	wounded.sort_custom(func(a, b): return a.hp / a.max_hp < b.hp / b.max_hp)
	return {} if wounded.is_empty() else wounded[0]

static func check(sim, squad: Dictionary, patient_id: String) -> Dictionary:
	var patient = member(sim, patient_id)
	var reason = ""
	if squad.role != "medic": reason = "跨队救治需要医疗组"
	elif sim._living(squad).is_empty(): reason = "医疗组没有存活队员"
	elif squad.medkits <= 0: reason = "医疗组随身医疗包耗尽"
	elif patient.is_empty(): reason = "请选择具体伤员"
	elif patient.hp <= 0: reason = "该队员已经阵亡"
	elif patient.hp >= patient.max_hp - 0.1: reason = "这名队员无需救治"
	elif reserved(sim, patient_id): reason = "已有队员负责救治该伤员"
	elif not squad.get("medical_job", {}).is_empty(): reason = "医疗兵正在救治，请先完成或取消"
	elif sim._on_stairs(patient): reason = "伤员正在楼梯上，请到达平台后救治"
	return {"ok": reason == "", "message": reason}

static func begin(sim, squad: Dictionary, patient_id: String, kind: String) -> Dictionary:
	var patient = own_patient(sim, squad) if kind == "heal" else member(sim, patient_id)
	if patient.is_empty(): return {"ok": false, "message": "没有可救治的伤员"}
	var provider = patient
	if kind == "aid":
		var available = sim._living(squad)
		available.sort_custom(func(a, b): return a.pos.distance_squared_to(patient.pos) < b.pos.distance_squared_to(patient.pos))
		provider = available[0]
	# The assisted rifle squad retains its order and paths; only its patient pauses.
	sim._stop_members(squad)
	squad.order = kind
	squad.target = patient.pos
	squad.target_building = patient.building_id
	squad.target_floor = patient.floor
	squad.medical_job = {"provider_id": provider.id, "patient_id": patient.id, "stage": "approach", "remaining": TREAT_SECONDS, "route_timer": 0.0, "elapsed": 0.0, "charged": false, "last_goal": patient.pos, "last_floor": patient.floor, "last_building": patient.building_id}
	squad.action_timer = TREAT_SECONDS
	sim._speak(squad, "heal")
	refresh_pose(sim, squad)
	return {"ok": true, "message": "%s前往救治%s，消耗本队 1 个医疗包。" % [provider.name, patient.name]}

static func busy(person: Dictionary) -> bool:
	return person.get("medical_pose", "") in ["kneel", "pack", "wounded"]

static func _reachable(sim, provider: Dictionary, patient: Dictionary) -> bool:
	if provider.pos.distance_to(patient.pos) > REACH or absf(provider.elevation - patient.elevation) > 0.15: return false
	if provider.building_id != patient.building_id or provider.floor != patient.floor: return false
	if sim._on_stairs(provider) or sim._on_stairs(patient): return false
	if provider.building_id == "": return sim._street_line_clear(provider.pos, patient.pos)
	var building = sim.building_by_id(patient.building_id)
	for obstacle in sim.City.floor_layout(building, patient.floor).obstacles:
		if sim._segment_hits_rect(provider.pos, patient.pos, obstacle.grow(0.03)): return false
	return true

static func tick(sim, squad: Dictionary, dt: float):
	if dt <= 0: return
	if not squad.has("medical_job"):
		# v0.8 saves can contain the old team-wide heal order without a job.
		if squad.order == "heal":
			var result = begin(sim, squad, "", "heal")
			if not result.ok: sim._complete_order(squad)
		return
	var job: Dictionary = squad.medical_job
	var provider = member(sim, job.provider_id)
	var patient = member(sim, job.patient_id)
	if provider.is_empty() or patient.is_empty() or provider.hp <= 0 or patient.hp <= 0:
		cancel(sim, squad, "救治人员伤亡")
		return
	if job.stage != "recover" and (squad.medkits <= 0 or patient.hp >= patient.max_hp - 0.1):
		cancel(sim, squad, "医疗包耗尽" if squad.medkits <= 0 else "伤员已无需救治")
		return
	job.elapsed += dt
	if job.elapsed > 90.0:
		cancel(sim, squad, "无法及时接近伤员")
		return
	if job.stage == "approach":
		if _reachable(sim, provider, patient):
			provider.path.clear(); provider.path_heights.clear()
			job.stage = "treat"
			job.remaining = TREAT_SECONDS
		else:
			job.route_timer = maxf(0, job.route_timer - dt)
			if job.route_timer <= 0 and not sim._on_stairs(provider) and (provider.path.is_empty() or patient.pos.distance_to(job.last_goal) > 1.0 or patient.floor != job.last_floor or patient.building_id != job.last_building):
				var destination = sim.building_by_id(patient.building_id)
				var route = sim._route_to(provider, destination, patient.floor, patient.pos)
				provider.path = route.points; provider.path_heights = route.heights
				provider.target_floor = patient.floor; provider.slot = -1
				squad.target = patient.pos
				job.route_timer = 0.8
				job.last_goal = patient.pos; job.last_floor = patient.floor; job.last_building = patient.building_id
	elif job.stage == "treat":
		if not _reachable(sim, provider, patient):
			cancel(sim, squad, "伤员离开救治范围")
			return
		job.remaining = maxf(0, job.remaining - dt)
		if job.remaining <= 0:
			var amount = minf(50.0 if squad.role == "medic" else 35.0, patient.max_hp - patient.hp)
			squad.medkits -= 1
			patient.hp += amount
			job.charged = true
			job.stage = "recover"
			job.remaining = PACK_SECONDS
			sim._award_xp(provider, minf(4.0, amount / 12.0))
			sim.effects.append({"type": "heal", "from": patient.pos, "to": patient.pos, "life": 1.2, "max_life": 1.2, "from_elevation": patient.elevation, "to_elevation": patient.elevation})
			sim._message("%s完成对%s的包扎，恢复 %d 点生命；%s余 %d 个医疗包。" % [provider.name, patient.name, amount, squad.name, squad.medkits])
			var patient_squad = owner(sim, patient.id)
			sim._update_totals(patient_squad)
	elif job.stage == "recover":
		job.remaining = maxf(0, job.remaining - dt)
		if job.remaining <= 0:
			_release(sim, squad)
			sim._complete_order(squad)
			return
	squad.action_timer = job.remaining
	refresh_pose(sim, squad)

static func refresh_pose(sim, squad: Dictionary):
	var job: Dictionary = squad.get("medical_job", {})
	if job.is_empty(): return
	var provider = member(sim, job.provider_id)
	var patient = member(sim, job.patient_id)
	if provider.is_empty() or patient.is_empty(): return
	provider.medical_target = patient.pos
	provider.medical_progress = clampf(1.0 - job.remaining / (PACK_SECONDS if job.stage == "recover" else TREAT_SECONDS), 0, 1)
	provider.medical_pose = "approach" if job.stage == "approach" else "kneel" if job.stage == "treat" else "pack"
	provider.interacting = job.stage != "approach"
	provider.task = "接近伤员 · " + patient.name if job.stage == "approach" else "包扎 · " + patient.name if job.stage == "treat" else "收起医疗包"
	squad.status = provider.task
	if job.stage != "approach":
		var direction: Vector2 = patient.pos - provider.pos
		if direction.length_squared() > 0.01: provider.heading = atan2(direction.x, direction.y)
		if provider.id != patient.id:
			patient.medical_pose = "wounded"
			patient.medical_target = provider.pos
			patient.interacting = true
			patient.task = "接受救治 · " + provider.name if job.stage == "treat" else "包扎完成 · 等待起身"

static func _release(sim, squad: Dictionary):
	var job: Dictionary = squad.get("medical_job", {})
	if job.is_empty(): return
	for id in [job.provider_id, job.patient_id]:
		var person = member(sim, id)
		if person.is_empty(): continue
		person.erase("medical_pose"); person.erase("medical_target"); person.erase("medical_progress")
		person.interacting = false
		person.task = "移动" if not person.path.is_empty() else "窗位驻防" if person.slot >= 0 else "坚守"
	var provider = member(sim, job.provider_id)
	if not provider.is_empty(): provider.path.clear(); provider.path_heights.clear()
	squad.erase("medical_job")

static func cancel(sim, squad: Dictionary, reason: String, complete: bool = true):
	if not squad.has("medical_job"): return
	_release(sim, squad)
	if complete: sim._complete_order(squad)
	sim.command_receipts[squad.id] = {"ok": false, "interrupted": true, "message": reason}
	sim._message(squad.name + "救治中断：" + reason)

static func interrupt_for_order(sim, changed_squad: Dictionary):
	for squad in sim.squads:
		var job: Dictionary = squad.get("medical_job", {})
		if job.is_empty(): continue
		if squad.id == changed_squad.id:
			cancel(sim, squad, "医疗组收到新命令", false)
		elif changed_squad.members.any(func(person): return person.id == job.patient_id):
			cancel(sim, squad, "伤员所在小队收到新命令")

static func validate_save(sim, data: Dictionary) -> bool:
	var member_ids = {}; var patients = {}
	for squad in data.squads:
		for person in squad.members: member_ids[person.id] = squad.id
	for squad in data.squads:
		for order in squad.queue:
			if order.kind == "aid" and (not order.get("patient_id") is String or not member_ids.has(order.patient_id) or squad.role != "medic"): return false
		if not squad.has("medical_job"):
			if squad.order == "aid": return false
			continue
		var job = squad.medical_job
		if not sim._save_matches(job, {"provider_id": "", "patient_id": "", "stage": "", "remaining": 0.0, "route_timer": 0.0, "elapsed": 0.0, "charged": false, "last_goal": Vector2.ZERO, "last_floor": 0, "last_building": ""}): return false
		if squad.order not in ["heal", "aid"] or job.stage not in ["approach", "treat", "recover"]: return false
		if not member_ids.has(job.patient_id) or member_ids.get(job.provider_id, "") != squad.id: return false
		if squad.order == "heal" and (member_ids[job.patient_id] != squad.id or job.provider_id != job.patient_id): return false
		if squad.order == "aid" and squad.role != "medic": return false
		if patients.has(job.patient_id): return false
		if job.remaining < 0 or job.remaining > (PACK_SECONDS if job.stage == "recover" else TREAT_SECONDS): return false
		if job.last_floor < 0 or job.last_floor > 3 or not job.last_floor is int: return false
		if job.elapsed < 0 or job.elapsed > 90.1 or job.route_timer < -0.1 or job.route_timer > 0.81: return false
		if job.charged != (job.stage == "recover"): return false
		patients[job.patient_id] = true
	return true

static func restore_pose(sim):
	for squad in sim.squads:
		for person in squad.members:
			if person.has("medical_pose"): person.interacting = false
			person.erase("medical_pose"); person.erase("medical_target"); person.erase("medical_progress")
	for squad in sim.squads: refresh_pose(sim, squad)
