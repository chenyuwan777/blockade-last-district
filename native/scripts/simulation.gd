extends RefCounted
class_name SiegeSimulation

signal command_issued(result: Dictionary)
const Commands=preload("res://scripts/command_rules.gd")
const Medicine = preload("res://scripts/field_medicine.gd")
var command_receipts: Dictionary = {}

const Escort=preload("res://scripts/escort_scenario.gd")
const StreetLife = preload("res://scripts/street_life.gd")
const City = preload("res://scripts/world_data.gd")
const WORLD_SIZE = Vector2(96.0, 88.0)
const GRID_STEP = 2.0
const FORMATION = [Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(-1.2, 1.2), Vector2(1.2, 1.2)]
const SOLDIER_NAMES = ["陆骁", "陈川", "林野", "周岳", "秦越", "韩锋", "赵磊", "宋衡", "沈宁", "苏禾", "许安", "温澈", "江砚", "程钧", "叶峥", "顾行"]
const CALLSIGNS = ["松柏", "长风", "猎隼", "山脊", "壁垒", "铁锤", "燧石", "守望", "白鸽", "青苔", "晨露", "薄荷", "铆钉", "扳手", "电弧", "铜线"]
const RANK_NAMES = ["新兵", "熟练", "老兵", "精英"]
const RANK_THRESHOLDS = [0.0, 30.0, 90.0, 180.0]
const ENEMY_TRAITS = {
	"none": {"name": "原生", "armor": 0.0, "speed": 1.0, "damage": 1.0, "health": 1.0},
	"armored": {"name": "硬皮", "armor": 0.22, "speed": 1.0, "damage": 1.0, "health": 1.0},
	"frenzied": {"name": "狂化", "armor": 0.0, "speed": 1.12, "damage": 1.12, "health": 1.0},
	"evolved": {"name": "畸变", "armor": 0.08, "speed": 1.04, "damage": 1.08, "health": 1.16}
}
const ENEMY_STATS = {
	"walker": {"name": "游荡者", "hp": 75.0, "speed": 2.05, "damage": 9.0, "interval": 1.2},
	"runner": {"name": "疾行感染者", "hp": 54.0, "speed": 3.8, "damage": 7.0, "interval": 0.8},
	"brute": {"name": "破门者", "hp": 270.0, "speed": 1.45, "damage": 24.0, "interval": 1.7}
}

var squads: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var civilians: Array[Dictionary] = []
var searched: Dictionary = {}
var radio: Dictionary = {}
var _radio_cooldown=0.0
var buildings: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var resources: Dictionary = {}
var mission: Dictionary = {}
var time: float = 0.0
var wave: int = 0
var phase: String = "preparation"
var paused: bool = false
var log: Array[String] = []
var kills: int = 0
var rng = RandomNumberGenerator.new()
var nav = AStarGrid2D.new()
var _enemy_id: int = 0
var _wave_at: float = 6.0
var _pending: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _nav_timer: float = 0.0
var _formation_counter: int = 0
var _crowd: Dictionary = {}
var _interior_nav: Dictionary = {}

func _init() -> void:
	reset()

func reset(seed: int = 73421) -> void:
	rng.seed = seed
	command_receipts.clear()
	squads.clear()
	enemies.clear()
	civilians.clear()
	searched.clear()
	radio.clear()
	_radio_cooldown=0
	buildings.clear()
	effects.clear()
	log.clear()
	time = 0.0
	wave = 0
	phase = "preparation"
	paused = false
	kills = 0
	_enemy_id = 0
	_wave_at = 6.0
	_pending.clear()
	_interior_nav.clear()
	_spawn_timer = 0.0
	resources = {"ammo": 720, "medicine": 12, "parts": 100, "power": false}
	mission = {"rescued": 0, "target": 12, "evac_time": 480.0, "progress": 0.0, "evac_point": Vector2(48, 44), "evacuated": 0, "result": "", "evac_ready": false, "street_rescued":0}
	for b in City.create_buildings():
		buildings.append(b)
	_setup_navigation()
	civilians=StreetLife.create(self)
	var serial: int = 0
	for spec in City.squad_specs():
		var members: Array[Dictionary] = []
		for i in range(4):
			serial += 1
			members.append({"id": "%s_%d" % [spec.id, i], "name": SOLDIER_NAMES[serial - 1], "callsign": CALLSIGNS[serial - 1],
				"hp": spec.hp, "max_hp": spec.hp, "ammo": spec.mag, "max_ammo": spec.mag,
				"reserve": spec.reserve, "max_reserve": spec.reserve,
				"pos": spec.pos + FORMATION[i], "heading": 0.0, "task": "待命", "path": [],
				"building_id": "", "slot": -1, "floor": 0, "target_floor": 0, "elevation": 0.0, "path_heights": [], "cooldown": rng.randf_range(0, 0.3),
				"reload": 0.0, "attack_flash": 0.0, "entry_delay": 0.0, "stuck": 0.0,
				"xp": 0.0, "rank": 0, "rank_name": RANK_NAMES[0], "kills": 0, "base_damage": spec.damage,
				"base_reload": 3.0 if spec.role == "support" else 2.4, "reload_duration": 3.0 if spec.role == "support" else 2.4,
				"surface": City.surface_at(spec.pos + FORMATION[i]), "interacting":false,
				"damage": spec.damage, "interval": spec.interval, "range": spec.range, "speed": spec.speed})
		squads.append({"id": spec.id, "name": spec.name, "role": spec.role, "color": spec.color,
			"pos": spec.pos, "heading": 0.0, "building_id": "", "order": "hold", "path": [],
			"hp": spec.hp * 4, "max_hp": spec.hp * 4, "ammo": spec.mag * 4, "max_ammo": spec.mag * 4,
			"reserve": spec.reserve * 4, "medkits": 3 if spec.role == "medic" else 2,
			"grenades": 3 if spec.role == "engineer" else 2, "grenade_cooldown": 0.0,
			"status": "待命", "members": members, "queue": [], "target": spec.pos,
			"target_building": "", "target_floor": 0, "floor": 0, "action_timer": 0.0, "suppressed": false, "object_id":""})
	_message("四支小队就位。先布置驻防，再开始守城。救出公寓居民、修复变电站，8 分钟后在中央路口撤离。")

func start() -> void:
	if phase != "preparation":
		return
	phase = "combat"
	_message("护送开始。步枪组接应诊所居民；点中央路口下达移动，火力组掩护街口。" if mission.has("escort") else "警报拉响。尸群将从城外进入；中央路口将在 8 分钟后开放撤离。")

func _message(text: String) -> void:
	log.push_front(text)
	if log.size() > 8:
		log.resize(8)

func _rank_from_xp(xp: float) -> int:
	var rank = 0
	for i in range(RANK_THRESHOLDS.size()):
		if xp >= RANK_THRESHOLDS[i]: rank = i
	return rank

func _apply_rank(member: Dictionary):
	member.rank = _rank_from_xp(member.xp)
	member.rank_name = RANK_NAMES[member.rank]
	member.damage = member.base_damage * (1.0 + member.rank * 0.06)
	member.reload_duration = member.base_reload * (1.0 - member.rank * 0.07)

func _award_xp(member: Dictionary, amount: float):
	if amount <= 0.0 or member.hp <= 0: return
	var previous: int = member.rank
	member.xp += amount
	_apply_rank(member)
	if member.rank > previous:
		_message("%s（%s）晋升%s：伤害与换弹效率提高。" % [member.name, member.callsign, member.rank_name])

func _credit_kill(member: Dictionary, enemy: Dictionary):
	if enemy.get("xp_credited", false): return
	enemy.xp_credited = true
	member.kills += 1
	_award_xp(member, 24.0 if enemy.type == "brute" else 14.0 if enemy.type == "runner" else 10.0)

func _surface_speed(unit: Dictionary) -> float:
	var surface: String = "interior" if unit.get("building_id", "") != "" else City.surface_at(unit.pos)
	unit.surface = surface
	return 0.82 if surface == "rubble" else 0.92 if surface == "puddle" else 1.0

func _rect(b: Dictionary, inset: float = 0.0) -> Rect2:
	return Rect2(b.pos - b.size * 0.5 + Vector2.ONE * inset, b.size - Vector2.ONE * inset * 2)

func building_by_id(id: String) -> Dictionary:
	for b in buildings:
		if b.id == id:
			return b
	return {}

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(round(p.x / GRID_STEP)), 0, 48), clampi(int(round(p.y / GRID_STEP)), 0, 44))

func _setup_navigation() -> void:
	nav.region = Rect2i(0, 0, 49, 45)
	nav.cell_size = Vector2(GRID_STEP, GRID_STEP)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for x in range(49):
		for y in range(45):
			var point = Vector2(x, y) * GRID_STEP
			var solid: bool = x == 0 or y == 0 or x == 48 or y == 44
			for b in buildings:
				if _rect(b).grow(0.5).has_point(point):
					solid = true
					break
			for obstacle in City.street_obstacles():
				if Rect2(obstacle.pos - obstacle.size * 0.5, obstacle.size).grow(0.55).has_point(point): solid = true
			nav.set_point_solid(Vector2i(x, y), solid)

func is_walkable(p: Vector2) -> bool:
	if p.x < 1 or p.y < 1 or p.x > 95 or p.y > 87:
		return false
	for b in buildings:
		if _rect(b).grow(0.3).has_point(p):
			return false
	for obstacle in City.street_obstacles():
		if Rect2(obstacle.pos - obstacle.size * 0.5, obstacle.size).grow(0.2).has_point(p): return false
	return true

func _nearest_walkable(p: Vector2) -> Vector2:
	var c: Vector2i = _cell(p)
	var must_reach = is_walkable(p)
	if not nav.is_point_solid(c) and (not must_reach or _street_line_clear(p, Vector2(c) * GRID_STEP)):
		return Vector2(c) * GRID_STEP
	for radius in range(1, 12):
		var best = Vector2(-1, -1)
		var score: float = INF
		for x in range(maxi(1, c.x - radius), mini(47, c.x + radius) + 1):
			for y in range(maxi(1, c.y - radius), mini(43, c.y + radius) + 1):
				var key = Vector2i(x, y)
				if not nav.is_point_solid(key):
					var candidate = Vector2(key) * GRID_STEP
					if must_reach and not _street_line_clear(p, candidate): continue
					if candidate.distance_squared_to(p) < score:
						score = candidate.distance_squared_to(p)
						best = candidate
		if best.x >= 0:
			return best
	return Vector2(48, 44)

func find_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var start_pos = _nearest_walkable(from)
	var end_pos = _nearest_walkable(to)
	var points = nav.get_point_path(_cell(start_pos), _cell(end_pos))
	var result: Array[Vector2] = []
	# Keep the snapped start waypoint: omitting it can cut the corner of a building.
	for p in points:
		if result.is_empty() or result.back().distance_to(p) > 0.05:
			result.append(p)
	if is_walkable(to) and end_pos.distance_to(to) > 0.2 and _street_line_clear(end_pos, to):
		result.append(to)
	return result

func _street_line_clear(from: Vector2, to: Vector2) -> bool:
	if not line_of_sight(from, to): return false
	for obstacle in City.street_obstacles():
		if _segment_hits_rect(from, to, Rect2(obstacle.pos - obstacle.size * 0.5, obstacle.size).grow(0.2)): return false
	return true

func line_of_sight(from: Vector2, to: Vector2, ignore_building: String = "") -> bool:
	for b in buildings:
		if b.id == ignore_building:
			continue
		var r = _rect(b).grow(-0.1)
		if r.has_point(from) or r.has_point(to):
			return false
		var corners = [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
		for i in range(4):
			if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % 4]) != null:
				return false
	return true

func _living(s: Dictionary) -> Array:
	return s.members.filter(func(m): return m.hp > 0)

func _occupied_slots(bid: String, except_squad: String, floor_index: int = 0) -> Array:
	var taken: Array = []
	for s in squads:
		if s.id == except_squad:
			continue
		for m in s.members:
			if m.hp > 0 and ((s.target_building == bid and m.target_floor == floor_index) or (m.building_id == bid and m.floor == floor_index)) and m.slot >= 0:
				taken.append(m.slot)
	return taken

func issue(ids: Array, kind: String, target: Vector2 = Vector2.ZERO, building_id: String = "", append: bool = false) -> Dictionary:
	return _issue_order(ids, kind, target, building_id, append, 0)

func member_by_id(id: String) -> Dictionary:
	return Medicine.member(self, id)

func squad_for_member(id: String) -> Dictionary:
	return Medicine.owner(self, id)

func issue_aid(ids: Array, patient_id: String, append: bool = false) -> Dictionary:
	var patient = member_by_id(patient_id)
	return _issue_order(ids, "aid", patient.get("pos", Vector2.ZERO), patient.get("building_id", ""), append, int(patient.get("floor", 0)), patient_id)

func aid_availability(ids: Array, patient_id: String) -> Dictionary:
	var accepted = []; var rejected = []; var messages = []
	for squad in squads:
		if squad.id not in ids: continue
		var result = Commands.check(self, squad, {"kind": "aid", "target": Vector2.ZERO, "building_id": "", "patient_id": patient_id})
		if result.ok: accepted.append(squad.id)
		else: rejected.append(squad.id); messages.append(squad.name + "：" + result.message)
	return {"ok": not accepted.is_empty(), "accepted": accepted, "rejected": rejected, "message": "；".join(messages) if not ids.is_empty() else "请先选择医疗组"}

func issue_floor(ids: Array, building_id: String, floor_index: int, append: bool = false) -> Dictionary:
	return _issue_order(ids, "garrison", Vector2.ZERO, building_id, append, floor_index)

func issue_floor_position(ids: Array, building_id: String, floor_index: int, target: Vector2, append: bool = false) -> Dictionary:
	return _issue_order(ids, "room_move", target, building_id, append, floor_index)

func is_interior_walkable(b: Dictionary, point: Vector2, floor_index: int) -> bool:
	if b.is_empty() or floor_index < 0 or floor_index >= b.floors or not _rect(b, 0.4).has_point(point): return false
	if b.floors > 1 and City.floor_layout(b, floor_index).stair_void.has_point(point): return false
	for obstacle in City.floor_layout(b, floor_index).obstacles:
		if obstacle.grow(0.22).has_point(point): return false
	return true

func command_availability(ids:Array,kind:String,target=Vector2.ZERO,bid="",level=0,target_known=false) -> Dictionary:
	return Commands.availability(self,ids,kind,target,bid,level,target_known)

func cancel_queued(id:String,index:int) -> Dictionary:
	if not paused:return {"ok":false,"message":"请先暂停，再取消后续命令。"}
	for s in squads:
		if s.id!=id:continue
		if index<0 or index>=s.queue.size():return {"ok":false,"message":"这条命令已经执行或取消。"}
		var removed=s.queue.pop_at(index)
		var result={"ok":true,"message":s.name+"：已取消 "+Commands.order_text(self,removed)}
		command_receipts[id]=result
		command_issued.emit(result)
		return result
	return {"ok":false,"message":"小队不存在。"}

func _issue_order(ids: Array, kind: String, target: Vector2, building_id: String, append: bool, floor_index: int, patient_id: String = "") -> Dictionary:
	var accepted=[];var rejected=[];var details=[]
	for s in squads:
		if s.id not in ids:continue
		var order={"kind":kind,"target":target,"building_id":building_id,"floor":floor_index}
		if kind == "aid": order.patient_id = patient_id
		var result=Commands.check(self,s,order)
		var queued=append and s.order!="hold"
		if result.ok:
			if queued:
				if s.queue.size()>=8:result={"ok":false,"message":"后续命令已达 8 项"}
				else:s.queue.append(order)
			else:
				result=_execute_order(s,order)
				if result.ok and not append:s.queue.clear()
		var text=s.name+"："+("已排队 · " if queued else "已接受 · ")+Commands.order_text(self,order) if result.ok else s.name+"："+result.message
		if result.ok:accepted.append(s.id)
		else:rejected.append(s.id)
		details.append({"id":s.id,"ok":result.ok,"message":text,"queued":queued and result.ok})
		command_receipts[s.id]={"ok":result.ok,"message":text}
	var messages=[]
	for item in details:messages.append(item.message)
	var answer={"ok":not accepted.is_empty(),"accepted":accepted,"rejected":rejected,"details":details,"message":"；".join(messages) if not details.is_empty() else "请先选择可用小队。"}
	command_issued.emit(answer)
	return answer

func _execute_order(s: Dictionary, order: Dictionary) -> Dictionary:
	var eligibility=Commands.check(self,s,order)
	if not eligibility.ok:return eligibility
	var kind: String = order.kind
	var target: Vector2 = order.target
	var bid: String = order.building_id
	var target_floor: int = int(order.get("floor", 0))
	var b = building_by_id(bid)
	var room_goals: Array[Vector2] = []
	if kind in ["move", "attack_move", "grenade", "face"] and (target.x < 1 or target.y < 1 or target.x > 95 or target.y > 87):
		return {"ok": false, "message": "目标超出城区。"}
	if kind == "grenade":
		return _grenade(s, target)
	if kind != "grenade": Medicine.interrupt_for_order(self, s)
	if kind == "face":
		if target.distance_squared_to(s.pos) < 0.01:
			return {"ok": false, "message": "请指定与小队位置不同的观察目标。"}
		# Facing is an immediate hold-and-turn order, including while garrisoned.
		# It preserves actual interior positions and never permits firing through walls.
		_stop_members(s)
		s.order = "hold"
		s.status = "调整观察方向"
		var direction: Vector2 = (target - s.pos).normalized()
		s.heading = atan2(direction.x, direction.y)
		for m in _living(s):
			m.heading = s.heading
		return {"ok": true, "message": "调整观察方向。"}
	if kind in ["heal", "aid"]:
		return Medicine.begin(self, s, order.get("patient_id", ""), kind)
	if kind == "hold":
		_stop_members(s)
		s.order = "hold"
		s.status = "建筑驻防" if s.building_id != "" else "坚守阵地"
		return {"ok": true, "message": "坚守当前位置。"}
	if kind == "garrison":
		if b.is_empty() or b.hp <= 0:
			return {"ok": false, "message": "目标建筑不可驻防。"}
		if target_floor < 0 or target_floor >= b.floors:
			return {"ok": false, "message": "目标楼层不存在。"}
		if b.id == s.building_id and s.order == "hold" and s.floor == target_floor and _living(s).all(func(m): return not _on_stairs(m) and m.slot >= 0 and m.pos.distance_to(b.slots[m.slot]) < 1.0):
			return {"ok": false, "message": "该队已在这座建筑驻防。"}
		if b.capacity - _occupied_slots(b.id, s.id, target_floor).size() < _living(s).size():
			return {"ok": false, "message": "%d 楼窗位已满，选择其他楼层或先撤出小队。" % (target_floor + 1)}
		target = b.door
	elif kind == "room_move":
		if b.is_empty() or b.hp <= 0 or not is_interior_walkable(b, target, target_floor):
			return {"ok": false, "message": "请选择此楼层可通行的房间或走廊；不能站进家具与墙壁。"}
		room_goals = _room_formation(b, target, target_floor, _living(s).size())
		if room_goals.size() != _living(s).size():
			return {"ok": false, "message": "此处空间不足，选择更宽敞的房间或走廊。"}
	elif kind == "retreat":
		target = Vector2(48, 44)
	elif kind == "resupply":
		if b.is_empty():
			var clinic = building_by_id("clinic")
			b = clinic if s.medkits <= 0 and resources.medicine > 0 and clinic.secured and clinic.hp > 0 else building_by_id("warehouse")
		if b.hp <= 0 or not b.secured:
			return {"ok": false, "message": "先占领并守住补给建筑。"}
		if resources.ammo <= 0 and resources.medicine <= 0:
			return {"ok": false, "message": "城区补给已耗尽。"}
		bid = b.id
		target = b.door
	elif kind == "repair":
		if b.is_empty():
			return {"ok": false, "message": "请选择要修复的建筑。"}
		if resources.parts < 5:
			return {"ok": false, "message": "零件不足，无法维修。"}
		if b.hp >= b.max_hp and b.door_hp >= b.door_max_hp and not (b.id == "power" and not resources.power):
			return {"ok": false, "message": "建筑无需维修。"}
		target = b.door
	if kind in ["move", "attack_move"] and not is_walkable(target):
		return {"ok": false, "message": "建筑内部请使用驻防命令；移动目标应在街道上。"}
	_depart_building(s)
	s.object_id=""
	for member in s.members:member.interacting=false
	_speak(s,"move" if kind in ["move","room_move"] else kind)
	s.order = kind
	s.target = target
	s.target_building = bid
	s.target_floor = target_floor if kind in ["garrison", "room_move"] else 0
	s.action_timer = 0.0
	s.path = find_path(s.pos, target)
	var taken = _occupied_slots(bid, s.id, target_floor) if kind in ["garrison", "room_move"] else []
	var index: int = 0
	for m in _living(s):
		var goal: Vector2 = target + FORMATION[index % 4]
		if not is_walkable(goal):
			goal = _nearest_walkable(goal)
		m.slot = -1
		if kind == "garrison":
			var slot: int = 0
			while taken.has(slot):
				slot += 1
			taken.append(slot)
			m.slot = slot
			goal = b.slots[slot]
		elif kind == "room_move":
			goal = room_goals[index]
			for slot in range(b.slots.size()):
				if not taken.has(slot) and goal.distance_to(b.slots[slot]) <= 0.85:
					m.slot = slot
					taken.append(slot)
					break
		m.target_floor = target_floor if kind in ["garrison", "room_move"] else 0
		var route = _route_to(m, b if kind in ["garrison", "room_move"] else {}, m.target_floor, goal)
		m.path = route.points
		m.path_heights = route.heights
		m.entry_delay = index * 0.16
		m.task = "进入建筑" if kind == "garrison" else "室内调动" if kind == "room_move" else "撤退" if kind == "retreat" else "移动"
		index += 1
	s.status = "前往驻防" if kind == "garrison" else "前往补给" if kind == "resupply" else "前往维修" if kind == "repair" else "攻击前进" if kind == "attack_move" else "撤往路口" if kind == "retreat" else "调动中"
	return {"ok": true, "message": "命令已执行。"}

func _stop_members(s: Dictionary) -> void:
	s.path.clear()
	s.target_building = ""
	s.object_id=""
	s.action_timer=0.0
	var inside_id: String = ""
	var all_inside: bool = true
	for m in s.members:
		m.path.clear()
		m.path_heights.clear()
		m.interacting=false
		m.task = "驻防" if m.building_id != "" else "坚守"
		if m.hp > 0:
			if m.building_id == "":
				all_inside = false
				m.slot = -1
			elif inside_id == "":
				inside_id = m.building_id
			elif inside_id != m.building_id:
				all_inside = false
	if all_inside and inside_id != "":
		s.building_id = inside_id
		var b = building_by_id(inside_id)
		if not b.is_empty() and not b.garrison_ids.has(s.id):
			b.garrison_ids.append(s.id)

func _depart_building(s: Dictionary) -> void:
	for b in buildings:
		b.garrison_ids.erase(s.id)
	s.building_id = ""

func _interior_grid(b: Dictionary, floor_index: int) -> AStarGrid2D:
	var key = "%s:%d" % [b.id, floor_index]
	if _interior_nav.has(key):
		return _interior_nav[key]
	var grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, int(b.size.x * 2) + 1, int(b.size.y * 2) + 1)
	grid.cell_size = Vector2.ONE * 0.5
	grid.offset = b.pos - b.size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var layout = City.floor_layout(b, floor_index)
	for x in range(grid.region.size.x):
		for y in range(grid.region.size.y):
			var p = grid.offset + Vector2(x, y) * 0.5
			var solid = not _rect(b, 0.35).has_point(p)
			# A flight is traversed only by an explicit 3D stair segment. Flat
			# floor routes must not cross its opening or walk through its mesh.
			if b.floors > 1 and layout.stair_void.has_point(p): solid = true
			for obstacle in layout.obstacles:
				if obstacle.grow(0.28).has_point(p):
					solid = true
			grid.set_point_solid(Vector2i(x, y), solid)
	_interior_nav[key] = grid
	return grid

func _room_formation(b: Dictionary, point: Vector2, floor_index: int, count: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(count):
		var candidates: Array[Vector2] = [point + FORMATION[i % 4] * 0.45]
		for radius in [0.8, 1.6, 2.4]:
			for direction in range(12): candidates.append(point + Vector2.from_angle(direction * TAU / 12) * radius)
		for candidate in candidates:
			if not is_interior_walkable(b, candidate, floor_index): continue
			var free = true
			for taken in result:
				if candidate.distance_to(taken) < 0.75: free = false
			if free:
				result.append(candidate)
				break
	return result

func _indoor_cell(grid: AStarGrid2D, p: Vector2) -> Vector2i:
	var raw = (p - grid.offset) / 0.5
	var point = Vector2i(clampi(roundi(raw.x), 1, grid.region.size.x - 2), clampi(roundi(raw.y), 1, grid.region.size.y - 2))
	if not grid.is_point_solid(point):
		return point
	var best = point
	var score = INF
	for x in range(1, grid.region.size.x - 1):
		for y in range(1, grid.region.size.y - 1):
			var candidate = Vector2i(x, y)
			if not grid.is_point_solid(candidate) and Vector2(candidate).distance_squared_to(raw) < score:
				score = Vector2(candidate).distance_squared_to(raw)
				best = candidate
	return best

func _interior_path(b: Dictionary, from: Vector2, to: Vector2, floor_index: int) -> Array[Vector2]:
	var grid = _interior_grid(b, floor_index)
	var points = grid.get_point_path(_indoor_cell(grid, from), _indoor_cell(grid, to))
	var result: Array[Vector2] = []
	for i in range(points.size()):
		if i > 0 and i < points.size() - 1:
			var before: Vector2 = (points[i] - points[i - 1]).normalized()
			var after: Vector2 = (points[i + 1] - points[i]).normalized()
			if before.dot(after) > 0.999: continue
		result.append(points[i])
	if not result.is_empty() and result.back().distance_to(to) > 0.01:
		result.append(to)
	return result

func _append_points(route: Dictionary, points: Array, height: float):
	for p in points:
		if not route.points.is_empty() and route.points.back().distance_to(p) < 0.001 and is_equal_approx(route.heights.back(), height):
			continue
		route.points.append(p)
		route.heights.append(height)

func _append_inside(route: Dictionary, b: Dictionary, from: Vector2, to: Vector2, floor_index: int):
	_append_points(route, _interior_path(b, from, to, floor_index), floor_index * City.FLOOR_HEIGHT)

func _append_stairs(route: Dictionary, b: Dictionary, from: Vector2, from_floor: int, to_floor: int) -> Vector2:
	var layout = City.floor_layout(b, from_floor)
	var point = from
	var level = from_floor
	while level != to_floor:
		if level < to_floor:
			# Return via the centre corridor before entering the next flight.
			_append_inside(route, b, point, b.pos + Vector2(0, -3), level)
			_append_inside(route, b, b.pos + Vector2(0, -3), layout.stair_bottom, level)
			level += 1
			_append_points(route, [layout.stair_top], level * City.FLOOR_HEIGHT)
			point = layout.stair_top
		else:
			_append_inside(route, b, point, layout.stair_top, level)
			level -= 1
			_append_points(route, [layout.stair_bottom], level * City.FLOOR_HEIGHT)
			point = layout.stair_bottom
	return point

func _route_to(unit: Dictionary, destination: Dictionary, target_floor: int, target: Vector2) -> Dictionary:
	var route = {"points": [], "heights": []}
	var inside = building_by_id(unit.get("building_id", ""))
	var from: Vector2 = unit.pos
	var current_floor = roundi(float(unit.get("elevation", 0.0)) / City.FLOOR_HEIGHT)
	if not inside.is_empty():
		# A replaced order midway on stairs first reaches the nearest real landing.
		if absf(unit.get("elevation", 0.0) - current_floor * City.FLOOR_HEIGHT) > 0.03:
			var layout = City.floor_layout(inside, current_floor)
			from = layout.stair_top if current_floor * City.FLOOR_HEIGHT > unit.elevation else layout.stair_bottom
			_append_points(route, [from], current_floor * City.FLOOR_HEIGHT)
		if not destination.is_empty() and destination.id == inside.id:
			from = _append_stairs(route, inside, from, current_floor, target_floor)
			_append_inside(route, inside, from, target, target_floor)
			return route
		from = _append_stairs(route, inside, from, current_floor, 0)
		var threshold = inside.door - Vector2(0, inside.door_side * 3.0)
		_append_inside(route, inside, from, threshold, 0)
		_append_points(route, [inside.door], 0.0)
		from = inside.door
	if destination.is_empty():
		_append_points(route, find_path(from, target), 0.0)
		return route
	_append_points(route, find_path(from, destination.door), 0.0)
	var entrance = destination.door - Vector2(0, destination.door_side * 3.0)
	_append_points(route, [entrance], 0.0)
	from = _append_stairs(route, destination, entrance, 0, target_floor)
	_append_inside(route, destination, from, target, target_floor)
	return route

func _on_stairs(unit: Dictionary) -> bool:
	var elevation = float(unit.get("elevation", 0.0))
	return absf(elevation - roundf(elevation / City.FLOOR_HEIGHT) * City.FLOOR_HEIGHT) > 0.06

func _update_unit_building(unit: Dictionary):
	unit.building_id = ""
	for b in buildings:
		if _rect(b).has_point(unit.pos):
			unit.building_id = b.id
			break
	unit.floor = maxi(0, floori((float(unit.get("elevation", 0.0)) + 0.04) / City.FLOOR_HEIGHT))
	if unit.building_id == "":
		unit.floor = 0
		unit.elevation = 0.0
	unit.surface = "interior" if unit.building_id != "" else City.surface_at(unit.pos)

func _grenade(s: Dictionary, target: Vector2) -> Dictionary:
	if phase != "combat" or s.grenades <= 0 or s.grenade_cooldown > 0:
		return {"ok": false, "message": "手雷不可用或正在冷却。"}
	var thrower: Dictionary = {}
	for m in _living(s):
		if m.pos.distance_to(target) <= 22 and _firing_line_clear(m, target):
			thrower = m
			break
	if thrower.is_empty():
		return {"ok": false, "message": "目标超出投掷距离或被建筑遮挡。"}
	s.grenades -= 1
	s.grenade_cooldown = 8.0
	effects.append({"type": "grenade", "from": thrower.pos, "to": target, "life": 0.9, "max_life": 0.9, "from_elevation": thrower.elevation, "to_elevation": 0.0})
	for e in enemies:
		var d: float = e.pos.distance_to(target)
		if d < 7 and line_of_sight(target, e.pos):
			var was_alive: bool = e.hp > 0
			e.hp -= 150.0 * (1.0 - d / 9.0) * (1.0 - e.get("armor", 0.0) * 0.5)
			if was_alive and e.hp <= 0: _credit_kill(thrower, e)
	_message(s.name + "投掷了破片手雷。")
	return {"ok": true, "message": "手雷投出。"}

func tick(dt: float) -> void:
	dt = clampf(dt, 0.0, 0.1)
	_radio_cooldown=maxf(0,_radio_cooldown-dt)
	if not radio.is_empty():radio.life=maxf(0,radio.life-dt)
	for fx in effects:
		fx.life -= dt
	effects = effects.filter(func(fx): return fx.life > 0)
	if phase in ["victory", "defeat"]:
		return
	if phase == "combat":
		time += dt
		mission.progress = minf(1.0, time / mission.evac_time)
		if mission.has("escort"):Escort.queue_threats(self)
		_spawn_logic(dt)
	for b in buildings:
		b.attack_flash = maxf(0.0, b.attack_flash - dt)
	for s in squads:
		_tick_squad(s, dt)
	_tick_buildings(dt)
	if mission.has("escort"):Escort.civilians_tick(self,dt)
	else:StreetLife.tick(self,dt)
	if phase == "combat":
		_tick_enemies(dt)
		_remove_dead()
		_check_mission()

func _tick_squad(s: Dictionary, dt: float) -> void:
	s.grenade_cooldown = maxf(0, s.grenade_cooldown - dt)
	var alive = _living(s)
	if alive.is_empty():
		Medicine.cancel(self, s, "医疗组全员失联")
		s.status = "全员失联"
		_depart_building(s)
		_update_totals(s)
		return
	var all_arrived: bool = true
	for m in alive:
		m.cooldown = maxf(0.0, m.cooldown - dt)
		m.attack_flash = maxf(0.0, m.attack_flash - dt)
		m.entry_delay = maxf(0.0, m.entry_delay - dt)
		if m.reload > 0:
			m.reload = maxf(0.0, m.reload - dt)
			if m.reload <= 0:
				var rounds: int = mini(m.max_ammo - m.ammo, m.reserve)
				m.ammo += rounds
				m.reserve -= rounds
				m.task = "移动" if not m.path.is_empty() else "窗位驻防" if m.building_id != "" else "坚守"
		var target_enemy = _soldier_target(m)
		var engage_stop: bool = s.order == "attack_move" and not target_enemy.is_empty()
		if not m.path.is_empty() and m.entry_delay <= 0 and not engage_stop and not Medicine.busy(m):
			_move_member(m, s, dt)
		if not m.path.is_empty():
			all_arrived = false
		if phase == "combat" and not Medicine.busy(m) and not m.get("interacting",false):
			_soldier_fire(m, s, target_enemy)
	_update_totals(s)
	if s.order in ["heal", "aid"]:
		Medicine.tick(self, s, dt)
	elif all_arrived and s.order != "hold":
		if s.order=="interact":
			_service_object(s,dt)
		elif s.order in ["garrison", "room_move"]:
			_finish_garrison(s)
		elif s.order in ["resupply", "repair"]:
			_service(s, dt)
		else:
			_complete_order(s)

func _move_member(m: Dictionary, s: Dictionary, dt: float) -> void:
	if m.path.is_empty():
		return
	var goal: Vector2 = m.path[0]
	var delta: Vector2 = goal - m.pos
	var goal_height: float = m.path_heights[0] if not m.path_heights.is_empty() else m.elevation
	var vertical: float = goal_height - m.elevation
	var distance: float = Vector3(delta.x, vertical, delta.y).length()
	var march_speed:float=Escort.march_speed(self,s,m) if mission.has("escort") else m.speed
	var step_length: float = march_speed * dt * _surface_speed(m) * (1.25 if s.order == "retreat" else 1.0)
	if absf(vertical) > 0.03:
		step_length *= 0.58
	if distance <= maxf(step_length, 0.08):
		m.pos = goal
		m.elevation = goal_height
		m.path.pop_front()
		if not m.path_heights.is_empty(): m.path_heights.pop_front()
	else:
		m.heading = atan2(delta.x, delta.y)
		var direction: Vector2 = delta.normalized()
		if m.building_id == "" and not s.order in ["garrison", "room_move", "interact", "aid"]:
			var separation = Vector2.ZERO
			for other_s in squads:
				for other in other_s.members:
					var gap: Vector2 = m.pos - other.pos
					if other.id != m.id and other.hp > 0 and gap.length_squared() > 0.001 and gap.length_squared() < 0.64:
						separation += gap.normalized() * (0.8 - gap.length())
			direction = (direction + separation * 0.9).normalized()
		var next: Vector2 = m.pos + direction * step_length * delta.length() / maxf(distance, 0.001)
		# Static geometry is authoritative. Only an explicit enter/exit trail may cross a wall.
		var indoors: bool = m.building_id != "" or _inside_any(m.pos)
		if s.order in ["garrison", "room_move", "interact", "aid"] or indoors or is_walkable(next):
			m.pos = next
			m.elevation += vertical / distance * step_length
		else:
			m.stuck += dt
			if m.stuck > 0.5:
				m.path = find_path(m.pos, s.target)
				m.path_heights = []
				for _point in m.path: m.path_heights.append(0.0)
				m.stuck = 0.0
	_update_unit_building(m)
	m.task = "楼梯移动" if _on_stairs(m) else "驻防" if m.path.is_empty() and m.building_id != "" else "移动"

func _inside_any(p: Vector2) -> bool:
	for b in buildings:
		if _rect(b).has_point(p):
			return true
	return false

func _update_totals(s: Dictionary) -> void:
	s.hp = 0.0
	s.ammo = 0
	s.reserve = 0
	var center = Vector2.ZERO
	var count: int = 0
	for m in s.members:
		s.hp += maxf(0.0, m.hp)
		if m.hp > 0:
			s.ammo += m.ammo
			s.reserve += m.reserve
			center += m.pos
			count += 1
	if count:
		s.pos = center / float(count)
		s.heading = _living(s)[0].heading
		s.floor = _living(s)[0].floor
		var first = _living(s)[0]
		s.path = first.path.duplicate()

func _finish_garrison(s: Dictionary) -> void:
	var b = building_by_id(s.target_building)
	if b.is_empty() or b.hp <= 0:
		_complete_order(s)
		return
	s.building_id = b.id
	if not b.garrison_ids.has(s.id):
		b.garrison_ids.append(s.id)
	for m in _living(s):
		m.building_id = b.id
		m.task = "窗位驻防" if m.slot >= 0 else "室内警戒"
		if m.slot >= 0: m.heading = 0.0 if m.pos.y > b.pos.y else PI
	s.floor = s.target_floor
	s.status = "%d 楼驻防" % (s.floor + 1)
	_complete_order(s)
	_message(s.name + "已进入" + b.name + " %d 楼，窗位火力就绪。" % (s.floor + 1))

func _complete_order(s: Dictionary) -> void:
	for member in s.members:member.interacting=false
	s.object_id=""
	s.order = "hold"
	s.status = "%d 楼驻防" % (s.floor + 1) if s.building_id != "" else "坚守阵地"
	for m in _living(s):
		m.task = "窗位驻防" if m.building_id != "" and m.slot >= 0 else "室内警戒" if m.building_id != "" else "坚守"
	# Recheck changing resources and floor capacity when each queued order starts.
	while not s.queue.is_empty():
		var next_order = s.queue.pop_front()
		var result=_execute_order(s,next_order)
		if result.ok:
			command_receipts.erase(s.id)
			if s.order!="hold":break
		else:
			var reason=Commands.order_text(self,next_order)+"："+result.message
			command_receipts[s.id]={"ok":false,"interrupted":true,"message":reason}
			_message(s.name+"后续命令取消："+reason)
			command_issued.emit({"ok":false,"execution_failure":true,"message":s.name+"："+reason})

func _service(s: Dictionary, dt: float) -> void:
	var b = building_by_id(s.target_building)
	if b.is_empty():
		_complete_order(s)
		return
	s.action_timer += dt
	if s.order == "resupply":
		s.status = "补充弹药 / 医疗"
		for m in _living(s): m.task = "补给"
		if s.action_timer < 2.0:
			return
		for m in _living(s):
			var amount: int = mini(m.max_reserve - m.reserve, int(resources.ammo))
			m.reserve += amount
			resources.ammo -= amount
			if m.ammo == 0 and m.reload <= 0 and m.reserve > 0:
				_speak(s,"reload")
				m.reload = m.reload_duration
		if b.id == "clinic" and resources.medicine > 0:
			var kits: int = mini(3 - s.medkits, int(resources.medicine))
			s.medkits += kits
			resources.medicine -= kits
		_complete_order(s)
		_message(s.name + "已完成补给。")
	elif s.order == "repair":
		s.status = "抢修建筑"
		for m in _living(s): m.task = "修理"
		if b.id == "power" and not resources.power and phase != "combat" and b.hp >= b.max_hp:
			s.action_timer = 0.0
			s.status = "等待行动开始后恢复供电"
			return
		if s.action_timer < 1.0:
			return
		s.action_timer = 0.0
		if resources.parts < 5:
			_complete_order(s)
			return
		resources.parts -= 5
		for m in _living(s): _award_xp(m, 1.8 if s.role == "engineer" else 1.0)
		b.hp = minf(b.max_hp, b.hp + (35.0 if s.role == "engineer" else 18.0))
		b.door_hp = minf(b.door_max_hp, b.door_hp + (24.0 if s.role == "engineer" else 12.0))
		if b.door_hp >= b.door_max_hp:
			b.breached = false
		if b.id == "power" and not resources.power and phase == "combat":
			b["repair_progress"] = b.get("repair_progress", 0.0) + (1.0 if s.role == "engineer" else 0.5)
			if b.repair_progress >= 8.0:
				resources.power = true
				b.secured = true
				_message("变电站已恢复供电，撤离信标与街区照明上线。")
		if b.hp >= b.max_hp and b.door_hp >= b.door_max_hp and (b.id != "power" or resources.power):
			_complete_order(s)

func _inside_line_clear(b: Dictionary, level: int, from: Vector2, to: Vector2) -> bool:
	var layout = City.floor_layout(b, level)
	for item in layout.furniture:
		if item.height < 1.5:
			continue
		var rect = Rect2(item.pos - item.size * 0.5, item.size)
		if _segment_hits_rect(from, to, rect):
			return false
	for wall in layout.walls:
		if _segment_hits_rect(from, to, wall):
			return false
	return true

func _segment_hits_rect(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var corners = [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]
	for i in range(4):
		if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false

func _height_line_clear(from: Vector2, from_height: float, to: Vector2, to_height: float, ignore_building: String) -> bool:
	var length = maxf(from.distance_to(to), 0.001)
	for b in buildings:
		if b.id == ignore_building:
			continue
		var rect = _rect(b).grow(-0.1)
		if rect.has_point(from) or rect.has_point(to):
			return false
		var corners = [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]
		for i in range(4):
			var hit = Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % 4])
			if hit != null and lerpf(from_height, to_height, from.distance_to(hit) / length) < b.floors * City.FLOOR_HEIGHT + 0.4:
				return false
	return true

func _firing_line_clear(m: Dictionary, target: Vector2, target_building: String = "", target_floor: int = 0, target_height: float = 0.0) -> bool:
	if _on_stairs(m):
		return false
	if m.building_id != "" and m.building_id == target_building:
		if m.floor != target_floor or absf(m.elevation - target_height) > 0.25:
			return false
		return _inside_line_clear(building_by_id(m.building_id), m.floor, m.pos, target)
	if target_building != "":
		return false
	if m.building_id != "":
		var b = building_by_id(m.building_id)
		if b.is_empty() or m.slot < 0 or m.slot >= b.slots.size() or m.pos.distance_to(b.slots[m.slot]) > 1.0 or not m.path.is_empty():
			return false
		var outward = Vector2(0.0, 1.0 if m.pos.y > b.pos.y else -1.0)
		if outward.dot((target - m.pos).normalized()) < 0.1:
			return false
	return _height_line_clear(m.pos, m.elevation + 1.45, target, target_height + 1.0, m.building_id)

func _soldier_target(m: Dictionary) -> Dictionary:
	if m.hp <= 0 or _on_stairs(m):
		return {}
	var best: Dictionary = {}
	var score: float = INF
	for e in enemies:
		if e.hp <= 0:
			continue
		var height: float = e.get("elevation", 0.0)
		var d: float = Vector3(m.pos.x - e.pos.x, m.elevation - height, m.pos.y - e.pos.y).length()
		if d > m.range + (5.0 + m.floor * 3.0 if m.building_id != "" else 0.0):
			continue
		var enemy_building: String = e.get("building_id", "")
		if m.building_id != "" and m.building_id != enemy_building:
			var facing = Vector2(sin(m.heading), cos(m.heading))
			if facing.dot((e.pos - m.pos).normalized()) < 0.1:
				continue
		if not _firing_line_clear(m, e.pos, enemy_building, int(e.get("floor", 0)), height):
			continue
		if d < score:
			score = d
			best = e
	return best

func _soldier_fire(m: Dictionary, s: Dictionary, target: Dictionary) -> void:
	if m.ammo <= 0:
		if m.reserve > 0 and m.reload <= 0:
			_speak(s,"reload")
			m.reload = m.reload_duration
			m.task = "换弹"
		return
	if target.is_empty() or m.cooldown > 0 or m.reload > 0:
		return
	_speak(s,"contact")
	m.ammo -= 1
	m.cooldown = m.interval * (1.6 if not m.path.is_empty() else 1.0)
	m.attack_flash = 0.12
	var direction: Vector2 = target.pos - m.pos
	if m.building_id == "" or m.building_id == target.get("building_id", ""):
		m.heading = atan2(direction.x, direction.y)
	var damage: float = m.damage * (0.7 if not m.path.is_empty() else 1.0)
	if target.type == "brute":
		damage *= 0.8
	damage *= 1.0 - float(target.get("armor", 0.0))
	var was_alive: bool = target.hp > 0
	target.hp -= damage
	if was_alive and target.hp <= 0: _credit_kill(m, target)
	target.attack_flash = 0.08
	effects.append({"type": "shot", "from": m.pos, "to": target.pos, "life": 0.12, "max_life": 0.12, "building_id": m.building_id, "shooter_id": m.id, "from_elevation": m.elevation, "to_elevation": target.get("elevation", 0.0)})

func _tick_buildings(dt: float) -> void:
	for b in buildings:
		if b.hp <= 0:
			continue
		if not b.garrison_ids.is_empty() and not b.secured:
			b.capture += dt
			if b.capture >= 5.0:
				b.secured = true
				_message(b.name + "已清理并控制。")
		if phase == "combat" and b.secured and not b.garrison_ids.is_empty() and b.civilians > 0 and not b.rescued:
			b.capture += dt
			if b.capture >= 16.0:
				mission.rescued += b.civilians
				b.rescued = true
				_message("已从" + b.name + "疏散 %d 名幸存者。" % b.civilians)
		if b.secured and b.supply > 0 and not b.garrison_ids.is_empty():
			resources.ammo += b.supply
			b.supply = 0
			_message(b.name + "的库存已转入公共补给。")

func _spawn_logic(dt: float) -> void:
	if not mission.has("escort") and time >= _wave_at and time < mission.evac_time:
		wave += 1
		_wave_at += 46.0
		var count: int = 10 + wave * 3
		var entry_points = [Vector2(32, 3), Vector2(64, 85), Vector2(3, 44), Vector2(93, 44)]
		var entry: Vector2 = entry_points[(wave - 1) % 4]
		for i in range(count):
			var enemy_type: String = "walker"
			if wave >= 3 and i % 4 == 0:
				enemy_type = "runner"
			if wave >= 5 and i % 8 == 0:
				enemy_type = "brute"
			var point: Vector2 = entry + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			_pending.append({"type": enemy_type, "pos": _nearest_walkable(point), "trait": _trait_for(wave, i)})
		_message("第 %d 波：%d 名感染者从%s逼近。" % [wave, count, ["北面", "南面", "西面", "东面"][(wave - 1) % 4]])
	_spawn_timer -= dt
	if not _pending.is_empty() and _spawn_timer <= 0:
		_spawn_timer = 0.48
		var entry: Dictionary = _pending.pop_front()
		var stats: Dictionary = ENEMY_STATS[entry.type]
		var trait_id: String = entry.get("trait", "none")
		var adaptation: Dictionary = ENEMY_TRAITS[trait_id]
		_enemy_id += 1
		var scale_factor: float = 1.0 + maxf(0, wave - 1) * 0.055
		enemies.append({"id": "z_%d" % _enemy_id, "type": entry.type, "pos": entry.pos,
			"hp": stats.hp * scale_factor * adaptation.health, "max_hp": stats.hp * scale_factor * adaptation.health, "heading": 0.0,
			"trait": trait_id, "trait_name": adaptation.name, "name": stats.name + (" · " + adaptation.name if trait_id != "none" else ""), "armor": adaptation.armor, "surface": City.surface_at(entry.pos),
			"attack_flash": 0.0, "cooldown": 0.0, "path": [], "repath": 0.0,
			"target_member": "", "target_building": "", "building_id": "", "floor": 0, "elevation": 0.0, "path_heights": [], "target_floor": 0, "speed": stats.speed * adaptation.speed, "damage": stats.damage * adaptation.damage,
			"interval": stats.interval, "last_goal": Vector2(-100, -100)})

func _trait_for(wave_index: int, index: int) -> String:
	if wave_index >= 8 and index % 7 == 2: return "evolved"
	if wave_index >= 6 and index % 6 == 1: return "frenzied"
	if wave_index >= 4 and index % 5 == 0: return "armored"
	return "none"

func _member_by_id(id: String) -> Dictionary:
	for s in squads:
		for m in s.members:
			if m.id == id and m.hp > 0:
				return m
	for c in civilians:
		if c.id==id and c.hp>0 and not c.rescued:return c
	return {}

func _enemy_target(e: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	for s in squads:
		for m in _living(s):
			var goal: Vector2 = m.pos
			var bid: String = m.building_id
			if bid != "" and bid != e.get("building_id", ""):
				goal = building_by_id(bid).door
			var score: float = e.pos.distance_squared_to(goal) + absf(m.elevation - e.get("elevation", 0.0)) * 14.0
			if bid != "" and bid != e.get("building_id", ""):
				score *= 0.75 if e.type == "brute" else 1.2
			if score < best_score:
				best_score = score
				best = {"member": m.id, "building": bid, "goal": m.pos, "floor": m.floor}
	if e.get("building_id","")=="":
		for c in civilians:
			if c.hp<=0 or c.rescued:continue
			var score=e.pos.distance_squared_to(c.pos)*0.9
			if score<best_score and e.pos.distance_to(c.pos)<20 and line_of_sight(e.pos,c.pos):
				best_score=score
				best={"member":c.id,"building":"","goal":c.pos,"floor":0}
	return best

func _enemy_route(e: Dictionary, next: Dictionary):
	var b = building_by_id(next.building)
	var target_floor: int = next.floor
	var goal: Vector2 = next.goal
	var destination = b
	if not b.is_empty() and e.building_id != b.id and b.door_hp > 0:
		goal = b.door
		destination = {}
		target_floor = 0
	var route = _route_to(e, destination, target_floor, goal)
	e.path = route.points
	e.path_heights = route.heights
	e.last_goal = goal
	e.target_floor = next.floor
	e.target_member = next.member
	e.target_building = next.building

func _tick_enemies(dt: float) -> void:
	_crowd.clear()
	for unit in enemies:
		var key = Vector2i(floori(unit.pos.x / 4.0), floori(unit.pos.y / 4.0))
		if not _crowd.has(key): _crowd[key] = []
		_crowd[key].append(unit)
	for e in enemies:
		if e.hp <= 0: continue
		# Fixtures and older saves are normalised once on their first update.
		if not e.has("elevation"):
			e.merge({"building_id": "", "floor": 0, "elevation": 0.0, "path_heights": [], "target_floor": 0})
		e.attack_flash = maxf(0.0, e.attack_flash - dt)
		e.cooldown = maxf(0.0, e.cooldown - dt)
		e.repath -= dt
		if not _on_stairs(e) and (e.repath <= 0 or (e.path.is_empty() and e.target_member == "")):
			var next = _enemy_target(e)
			if next.is_empty(): continue
			if e.last_goal.distance_to(next.goal) > 1.2 or e.path.is_empty() or next.member != e.target_member or next.floor != e.target_floor or next.building != e.target_building:
				_enemy_route(e, next)
			e.repath = rng.randf_range(0.9, 1.7)
		var member = _member_by_id(e.target_member)
		if member.is_empty():
			e.repath = 0.0
			continue
		var building = building_by_id(e.target_building)
		var attack_door = not building.is_empty() and e.building_id != building.id and building.door_hp > 0 and e.pos.distance_to(building.door) <= 3.0
		var same_space = e.building_id == member.building_id and absf(e.elevation - member.elevation) < 0.6
		var attack_member = same_space and e.pos.distance_to(member.pos) <= (1.0 if member.id.begins_with("c_") else 1.75)
		if attack_member:
			attack_member = line_of_sight(e.pos, member.pos) if e.building_id == "" else _inside_line_clear(building_by_id(e.building_id), e.floor, e.pos, member.pos)
		if attack_door or attack_member:
			if e.cooldown <= 0:
				e.cooldown = e.interval
				e.attack_flash = 0.16
				if attack_door:
					var damage = e.damage * (1.8 if e.type == "brute" else 0.65)
					building.door_hp = maxf(0.0, building.door_hp - damage)
					building.hp = maxf(1.0, building.hp - damage * 0.18)
					building.attack_flash = 0.2
					effects.append({"type": "hit", "from": e.pos, "to": building.door, "life": 0.2, "max_life": 0.2, "from_elevation": 0.0, "to_elevation": 0.0})
					if building.door_hp <= 0: _breach(building)
				else:
					member.hp = maxf(0.0, member.hp - e.damage)
					if member.id.begins_with("c_"):
						member.attack_flash=0.3
						member.panic=8.0
					else:
						for squad in squads:
							if member in squad.members:_speak(squad,"wounded")
					effects.append({"type": "hit", "from": e.pos, "to": member.pos, "life": 0.18, "max_life": 0.18, "from_elevation": e.elevation, "to_elevation": member.elevation})
			continue
		if not e.path.is_empty(): _move_enemy(e, dt)

func _move_enemy(e: Dictionary, dt: float):
	var point: Vector2 = e.path[0]
	var height: float = e.path_heights[0] if not e.path_heights.is_empty() else e.elevation
	var delta: Vector2 = point - e.pos
	var vertical: float = height - e.elevation
	var distance = Vector3(delta.x, vertical, delta.y).length()
	var travel: float = e.speed * dt * _surface_speed(e) * (0.62 if absf(vertical) > 0.03 else 1.0)
	if distance <= maxf(travel, 0.08):
		e.pos = point
		e.elevation = height
		e.path.pop_front()
		if not e.path_heights.is_empty(): e.path_heights.pop_front()
	else:
		e.heading = atan2(delta.x, delta.y)
		var steering: Vector2 = delta.normalized()
		var repel = Vector2.ZERO
		if e.building_id == "" and e.target_building == "":
			var bucket = Vector2i(floori(e.pos.x / 4.0), floori(e.pos.y / 4.0))
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for other in _crowd.get(bucket + Vector2i(dx, dy), []):
						var gap: Vector2 = e.pos - other.pos
						if other.id != e.id and gap.length_squared() > 0.001 and gap.length_squared() < 0.64:
							repel += gap.normalized() * (0.8 - gap.length())
		var candidate: Vector2 = e.pos + (steering + repel * 0.65).normalized() * travel * delta.length() / maxf(distance, 0.001)
		if e.building_id != "" or e.target_building != "" or is_walkable(candidate):
			e.pos = candidate
			e.elevation += vertical / distance * travel
		else:
			e.repath = 0.0
	_update_unit_building(e)

func _breach(b: Dictionary) -> void:
	if b.breached: return
	b.breached = true
	_message(b.name + "大门失守！感染者正在进入；可退守楼上或撤离，工程组可修复入口。")
	for e in enemies:
		if e.target_building == b.id: e.repath = 0.0

func _remove_dead() -> void:
	for e in enemies:
		if e.hp <= 0:
			kills += 1
			effects.append({"type": "death", "from": e.pos, "to": e.pos, "life": 1.4, "max_life": 1.4, "from_elevation": e.get("elevation", 0.0), "to_elevation": e.get("elevation", 0.0)})
	enemies = enemies.filter(func(e): return e.hp > 0)
	for s in squads:
		_update_totals(s)

func _check_mission() -> void:
	if mission.has("escort"):
		Escort.check_mission(self);return
	var alive: int = 0
	var at_evac: int = 0
	for s in squads:
		for m in _living(s):
			alive += 1
			if m.building_id == "" and m.pos.distance_to(mission.evac_point) <= 12.0:
				at_evac += 1
	mission.evacuated = at_evac
	if alive <= 0:
		phase = "defeat"
		mission.result = "所有小队均已失联，撤离行动失败。"
		_message(mission.result)
		return
	if time >= mission.evac_time:
		if not mission.evac_ready:
			mission.evac_ready = true
			_message("撤离窗口已开启！救援与供电完成后，将小队带到中央路口。60 秒后车队离开。")
		if mission.rescued >= mission.target and resources.power and at_evac >= mini(4, alive):
			phase = "victory"
			mission.result = "疏散 %d 名居民，%d 名队员登上撤离车队。" % [mission.rescued, at_evac]
			_message(mission.result)
			return
	if time >= mission.evac_time + 60:
		phase = "defeat"
		mission.result = "错过撤离窗口：" + ("居民救援未完成。" if mission.rescued < mission.target else "变电站未恢复供电。" if not resources.power else "小队未到达中央集合点。")
		_message(mission.result)

func to_save() -> Dictionary:
	return {"version": 4, "civilians":civilians.duplicate(true),"searched":searched.duplicate(true), "squads": squads.duplicate(true), "enemies": enemies.duplicate(true),
		"buildings": buildings.duplicate(true), "resources": resources.duplicate(true), "mission": mission.duplicate(true),
		"time": time, "wave": wave, "phase": phase, "paused": paused, "log": log.duplicate(), "kills": kills,
		"rng_seed": rng.seed, "rng_state": rng.state, "enemy_id": _enemy_id, "wave_at": _wave_at,
		"pending": _pending.duplicate(true), "spawn_timer": _spawn_timer}

func from_save(data: Dictionary) -> bool:
	# Validate before mutating this simulation: truncated saves must leave the
	# current game intact. A fresh state supplies the canonical required fields.
	if data.get("version", 0) == 1:
		data = _migrate_ground_floor_save(data)
	if data.get("version", 0) == 2:
		data = _migrate_progression_save(data)
	if data.get("version",0)==3:
		if not data.get("mission") is Dictionary or not data.get("buildings") is Array or not data.get("squads") is Array:return false
		for squad in data.squads:
			if not squad is Dictionary or not squad.get("members") is Array:return false
			for member in squad.members:
				if not member is Dictionary:return false
		data=data.duplicate(true)
		data.version=4
		data.civilians=[]
		data.searched={}
		data.mission.street_rescued=0
		if data.buildings.size()==6:data.buildings.append(City.create_buildings()[6])
		for squad in data.squads:
			squad.object_id=""
			for member in squad.members:member.interacting=false
	var reference = get_script().new()
	if not _save_matches(data, reference.to_save()):
		return false
	if data.version != 4:
		return false
	if data.squads.size() != 4 or data.buildings.size() != 7 or not data.get("phase", "") in ["preparation", "combat", "victory", "defeat"]:
		return false
	var valid_orders = ["move", "attack_move", "garrison", "room_move", "retreat", "heal", "resupply", "repair", "hold", "face", "grenade", "interact", "aid"]
	var squad_ids = ["alpha", "bravo", "charlie", "delta"]
	var building_ids = ["police", "warehouse", "apartments", "market", "clinic", "power", "laundry"]
	for i in range(4):
		var s = data.squads[i]
		if not s.floor is int or not s.target_floor is int: return false
		if s.id != squad_ids[i] or s.members.size() != 4 or not valid_orders.has(s.order) or not _save_matches(s.path, [Vector2.ZERO]):
			return false
		if (s.building_id != "" and not building_ids.has(s.building_id)) or (s.target_building != "" and not building_ids.has(s.target_building)):
			return false
		for j in range(4):
			var m = s.members[j]
			if not m.slot is int: return false
			if m.id != "%s_%d" % [s.id, j] or not _save_matches(m.path, [Vector2.ZERO]) or m.max_hp <= 0 or m.max_ammo <= 0:
				return false
			if (m.building_id != "" and not building_ids.has(m.building_id)) or m.slot < -1 or m.slot > 7:
				return false
			if not _valid_vertical_unit(m, data.buildings): return false
			if m.xp < 0 or not m.rank is int or not m.kills is int or m.kills < 0 or m.rank != _rank_from_xp(m.xp): return false
			if m.base_damage <= 0 or m.base_reload <= 0 or m.rank_name != RANK_NAMES[m.rank]: return false
		for order in s.queue:
			if not _save_matches(order, {"kind": "", "target": Vector2.ZERO, "building_id": "", "floor": 0}) or not valid_orders.has(order.kind):
				return false
			if order.kind=="interact":return false
			if order.kind in ["garrison", "room_move"] and (not building_ids.has(order.building_id) or order.floor < 0 or order.floor >= data.buildings[building_ids.find(order.building_id)].floors): return false
	for i in range(7):
		var b = data.buildings[i]
		if not b.floors is int or b.floors < 1 or b.floors > 4: return false
		if b.id != building_ids[i] or b.slots.size() != 8 or b.size.x <= 0 or b.size.y <= 0 or not _save_matches(b.garrison_ids, [""]):
			return false
		if b.has("repair_progress") and not _save_matches(b.repair_progress, 0.0):
			return false
	var enemy_template = {"id": "", "type": "", "pos": Vector2.ZERO, "hp": 0.0, "max_hp": 0.0, "heading": 0.0,
		"attack_flash": 0.0, "cooldown": 0.0, "path": [Vector2.ZERO], "repath": 0.0, "target_member": "",
		"target_building": "", "building_id": "", "floor": 0, "elevation": 0.0, "path_heights": [0.0], "target_floor": 0, "speed": 0.0, "damage": 0.0, "interval": 0.0, "last_goal": Vector2.ZERO,
		"trait": "", "trait_name": "", "name": "", "armor": 0.0, "surface": ""}
	for e in data.enemies:
		if not _save_matches(e, enemy_template) or not ENEMY_STATS.has(e.type) or not _valid_vertical_unit(e, data.buildings):
			return false
		if not ENEMY_TRAITS.has(e.trait) or e.armor < 0 or e.armor > 0.8: return false
	for pending in data.pending:
		if not _save_matches(pending, {"type": "", "pos": Vector2.ZERO, "trait": ""}) or not ENEMY_STATS.has(pending.type) or not ENEMY_TRAITS.has(pending.trait):
			return false
	if data.civilians.size()>32:return false
	var seen_civilians={}
	for c in data.civilians:
		if not _save_matches(c,StreetLife.create(reference)[0]) or seen_civilians.has(c.id):return false
		if not c.state in ["walking","startled","fleeing","escorted"] or not _save_matches(c.path,[Vector2.ZERO]):return false
		seen_civilians[c.id]=true
	for id in data.searched:
		if not id is String or not data.searched[id] is bool:return false
	if not Escort.validate(data):return false
	if not Medicine.validate_save(self, data): return false
	command_receipts.clear()
	civilians.assign(data.civilians.duplicate(true))
	searched=data.searched.duplicate(true)
	radio.clear()
	squads.assign(data.squads.duplicate(true))
	for squad in squads:
		for member in squad.members: _apply_rank(member)
	Medicine.restore_pose(self)
	buildings.assign(data.buildings.duplicate(true))
	enemies.assign(data.get("enemies", []).duplicate(true))
	resources = data.resources.duplicate(true)
	mission = data.mission.duplicate(true)
	time = data.time
	wave = data.wave
	phase = data.phase
	paused = data.get("paused", false)
	log.assign(data.get("log", []))
	kills = data.get("kills", 0)
	rng.seed = data.rng_seed
	rng.state = data.rng_state
	_enemy_id = data.enemy_id
	_wave_at = data.wave_at
	_pending.assign(data.pending.duplicate(true))
	_spawn_timer = data.spawn_timer
	effects.clear()
	_interior_nav.clear()
	_setup_navigation()
	return true

func _valid_vertical_unit(unit: Dictionary, saved_buildings: Array) -> bool:
	if not unit.floor is int or not unit.target_floor is int: return false
	if not _save_matches(unit.path_heights, [0.0]) or unit.path.size() != unit.path_heights.size(): return false
	if unit.floor < 0 or unit.target_floor < 0 or unit.elevation < 0 or unit.elevation > 3 * City.FLOOR_HEIGHT + 0.01: return false
	for height in unit.path_heights:
		if height < 0 or height > 3 * City.FLOOR_HEIGHT: return false
	if unit.building_id == "": return unit.floor == 0 and is_zero_approx(unit.elevation)
	for b in saved_buildings:
		if b.id == unit.building_id: return unit.floor < b.floors and unit.elevation <= (b.floors - 1) * City.FLOOR_HEIGHT + 0.01
	return false

func _migrate_ground_floor_save(old: Dictionary) -> Dictionary:
	# Version 1 had no vertical movement: preserve its actual battle at ground level.
	var data = old.duplicate(true)
	if not data.get("squads") is Array or not data.get("buildings") is Array or not data.get("enemies") is Array: return {}
	for s in data.squads:
		if not s is Dictionary or not s.get("members") is Array or not s.get("queue") is Array: return {}
		s.merge({"floor": 0, "target_floor": 0}, true)
		for order in s.queue:
			if not order is Dictionary: return {}
			order["floor"] = 0
		for m in s.members:
			if not m is Dictionary or not m.get("path") is Array: return {}
			m.merge({"floor": 0, "target_floor": 0, "elevation": 0.0, "path_heights": []}, true)
			for _p in m.path: m.path_heights.append(0.0)
	for e in data.enemies:
		if not e is Dictionary or not e.get("path") is Array: return {}
		e.merge({"building_id": "", "floor": 0, "target_floor": 0, "elevation": 0.0, "path_heights": []}, true)
		for _p in e.path: e.path_heights.append(0.0)
	for b in data.buildings:
		if not b is Dictionary: return {}
		var maximum = 150.0 if b.get("id") == "police" else 110.0
		b.merge({"door_hp": maximum, "door_max_hp": maximum, "breached": false}, true)
	data.version = 2
	return data

func _migrate_progression_save(old: Dictionary) -> Dictionary:
	var data = old.duplicate(true)
	if not data.get("squads") is Array or not data.get("enemies") is Array or not data.get("pending") is Array: return {}
	var serial = 0
	for s in data.squads:
		if not s is Dictionary or not s.get("members") is Array: return {}
		for m in s.members:
			if not m is Dictionary or not m.get("pos") is Vector2 or not m.get("damage") is float and not m.get("damage") is int: return {}
			if serial >= SOLDIER_NAMES.size(): return {}
			var reload_time = 3.0 if s.get("role") == "support" else 2.4
			m.merge({"xp": 0.0, "rank": 0, "rank_name": RANK_NAMES[0], "kills": 0, "base_damage": m.damage,
				"base_reload": reload_time, "reload_duration": reload_time, "callsign": CALLSIGNS[serial],
				"surface": "interior" if m.get("building_id", "") != "" else City.surface_at(m.pos)}, true)
			m.name = SOLDIER_NAMES[serial]
			serial += 1
	for e in data.enemies:
		if not e is Dictionary or not e.get("pos") is Vector2 or not ENEMY_STATS.has(e.get("type")): return {}
		e.merge({"trait": "none", "trait_name": ENEMY_TRAITS.none.name, "name": ENEMY_STATS[e.type].name, "armor": 0.0,
			"surface": "interior" if e.get("building_id", "") != "" else City.surface_at(e.pos)}, true)
	for pending in data.pending:
		if not pending is Dictionary: return {}
		pending["trait"] = "none"
	data.version = 3
	return data

func _save_matches(value, schema) -> bool:
	if typeof(schema) in [TYPE_INT, TYPE_FLOAT]:
		return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))
	if typeof(value) != typeof(schema):
		return false
	if schema is Dictionary:
		for key in schema:
			if not value.has(key) or not _save_matches(value[key], schema[key]):
				return false
	elif schema is Array and not schema.is_empty():
		for item in value:
			if not _save_matches(item, schema[0]):
				return false
	elif schema is Vector2:
		return is_finite(value.x) and is_finite(value.y)
	return true

func snapshot() -> Dictionary:
	return to_save()

func restore(data: Dictionary) -> bool:
	return from_save(data)

func object_by_id(id: String) -> Dictionary:
	var parts=id.split("/")
	if parts.size()!=3 or not parts[1].is_valid_int():return {}
	var b=building_by_id(parts[0])
	if b.is_empty():return {}
	var level=int(parts[1])
	if level<0 or level>=b.floors:return {}
	for item in City.floor_layout(b,level).furniture:
		if item.id==id:return item
	return {}

func issue_interaction(ids: Array,object_id: String) -> Dictionary:
	var item=object_by_id(object_id)
	if item.is_empty() or item.action=="":return {"ok":false,"message":"这里没有可操作的物件。"}
	if searched.get(object_id,false):return {"ok":false,"message":"这里已经搜查过，物资不会重复出现。"}
	var parts=object_id.split("/")
	var b=building_by_id(parts[0])
	var level=int(parts[1])
	var target=Vector2.INF
	for direction in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
		var offset=Vector2(direction.x*(item.size.x/2+0.7),direction.y*(item.size.y/2+0.7))
		var candidate=item.pos+offset
		if is_interior_walkable(b,candidate,level) and _room_formation(b,candidate,level,4).size()==4:
			target=candidate
			break
	if not target.is_finite():return {"ok":false,"message":"物件前方通道被阻挡。"}
	var answer=issue_floor_position(ids,b.id,level,target)
	if answer.ok:
		for squad in squads:
			if squad.id in ids and squad.order=="room_move":
				squad.order="interact"
				squad.object_id=object_id
				squad.action_timer=0
				squad.status="前往"+item.label
	return answer

func _service_object(s: Dictionary,dt: float):
	var item=object_by_id(s.object_id)
	if item.is_empty() or searched.get(s.object_id,false):
		_complete_order(s)
		return
	var alive=_living(s)
	var operator=alive[0]
	var parts=s.object_id.split("/")
	if operator.building_id!=parts[0] or operator.floor!=int(parts[1]) or operator.pos.distance_to(item.pos)>item.size.length()/2+1.5:
		_complete_order(s)
		return
	s.building_id=operator.building_id
	s.floor=operator.floor
	var b=building_by_id(s.building_id)
	if not b.garrison_ids.has(s.id):b.garrison_ids.append(s.id)
	s.action_timer+=dt
	operator.interacting=true
	operator.task="搜索"+item.label
	var facing:Vector2=item.pos-operator.pos
	operator.heading=atan2(facing.x,facing.y)
	s.status="搜索中 %d%%"%mini(100,int(s.action_timer/3.2*100))
	if s.action_timer<3.2:return
	searched[s.object_id]=true
	var found=""
	if item.kind in ["kitchen","folding","washer"] or item.label.contains("药"):
		resources.medicine+=1
		found="找到 1 份医疗用品"
	elif item.kind in ["desk","generator","cabinet","workbench"]:
		resources.parts+=8
		found="找到 8 份维修零件"
	else:
		resources.ammo+=36
		found="找到 36 发弹药"
	_message(item.label+"："+found+"。")
	_speak(s,"found")
	for m in alive:m.interacting=false
	_complete_order(s)

func _speak(s: Dictionary,event: String):
	if _radio_cooldown>0:return
	var lines={"move":["收到，沿街推进。","看住路口，我们走。","前后保持间距。"],"garrison":["进屋，先检查门口。","窗边就位，别挡住楼梯。"],"contact":["发现感染者，准备接敌！","它们过来了，稳住！"],"reload":["换弹，掩护我！","弹匣空了，正在装填。"],"wounded":["有人受伤，拉开距离！","守住这里，我还能动。"],"retreat":["交替掩护，撤往集合点！","带上伤员，撤！"],"found":["柜子检查完毕，物资收好。","找到补给了，继续警戒。"],"repair":["工具拿来，我检查线路。"],"resupply":["补满弹药，再回阵地。"],"heal":["别动，我给你止血。"]}
	if not lines.has(event):return
	if event=="contact" and time-float(s.get("last_contact_bark",-100))<22:return
	if event=="contact":s.last_contact_bark=time
	var living=_living(s)
	if living.is_empty():return
	var speaker=living[0]
	var text=lines[event][(wave+int(speaker.kills))%lines[event].size()]
	radio={"member":speaker.id,"name":speaker.name,"callsign":speaker.callsign,"text":text,"life":3.8}
	_radio_cooldown=3.8
