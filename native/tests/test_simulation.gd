extends SceneTree

const Simulation = preload("res://scripts/simulation.gd")
const STEP = 0.1

var failures: int = 0
var checks: int = 0
var cases: int = 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var tests = [
		["reset restores sixteen distinct soldiers", _test_reset],
		["preparation cannot complete rescue and power objectives", _test_preparation],
		["A* routes and moving soldiers avoid buildings", _test_pathfinding],
		["new orders replace active routes and queued orders", _test_orders],
		["garrison and building transfer preserve actual soldiers", _test_garrison],
		["window capacity and invalid orders are enforced", _test_capacity],
		["healing consumes a kit and interrupted healing is free of benefit", _test_healing],
		["ammo and medical resupply consume finite stock", _test_resupply],
		["repair and power restoration consume parts over time", _test_repair],
		["reload transfers rounds after a delay without creating ammo", _test_reload],
		["naturally spawned enemies move, navigate and inflict damage", _test_enemies],
		["real combat spends rounds and kills enemies", _test_firing],
		["window fire cannot be redirected through its own building", _test_window_fire],
		["serialized saves resume deterministic combat", _test_save],
		["damaged nested saves are rejected without altering the battle", _test_damaged_save],
		["soldiers climb real stairs and avoid interior furniture", _test_multifloor_movement],
		["window reservations are independent on each storey", _test_multifloor_capacity],
		["upper-floor retreat physically descends before reaching streets", _test_multifloor_retreat],
		["floor slabs block cross-storey combat and shots keep real height", _test_vertical_combat],
		["infected breach an entrance and climb to upstairs defenders", _test_indoor_infected],
		["saves preserve stair movement and migrate old ground-floor battles", _test_vertical_save],
		["interior orders respect room doors and reject solid furniture", _test_room_orders],
		["street routes avoid the parked vehicles", _test_vehicle_navigation],
		["building footprints and occupied floors have distinct valid layouts", _test_building_variation],
		["combat and finite support work train persistent veteran soldiers", _test_veterancy],
		["later waves acquire real armor, speed and attack adaptations", _test_enemy_evolution],
		["road patches slow real movement and report footstep surfaces", _test_road_surfaces],
		["a legal strategy completes the full evacuation mission", _test_full_mission]
	]
	for entry in tests:
		var before: int = failures
		entry[1].call()
		cases += 1
		print("%s %s" % ["PASS" if failures == before else "FAIL", entry[0]])
	print("Native simulation: %d cases, %d checks, %d failures" % [cases, checks, failures])
	quit(0 if failures == 0 else 1)

func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)
	return condition

func _fresh(seed: int = 73421):
	var sim = Simulation.new()
	sim.reset(seed)
	return sim

func _advance(sim, seconds: float) -> void:
	for _i in range(int(ceil(seconds / STEP))):
		sim.tick(STEP)

func _idle(sim, squad: Dictionary, seconds: float = 80.0) -> bool:
	for _i in range(int(ceil(seconds / STEP))):
		sim.tick(STEP)
		if squad.order == "hold" and squad.queue.is_empty():
			var all_stopped: bool = true
			for member in squad.members:
				all_stopped = all_stopped and member.path.is_empty()
			if all_stopped:
				return true
	return false

func _inside_building(sim, position: Vector2) -> bool:
	for building in sim.buildings:
		var footprint = Rect2(building.pos - building.size * 0.5, building.size).grow(-0.01)
		if footprint.has_point(position):
			return true
	return false

func _rounds(squad: Dictionary) -> int:
	var total: int = 0
	for member in squad.members:
		total += member.ammo + member.reserve
	return total

func _test_reset() -> void:
	var sim = _fresh(12345)
	_check(sim.squads.size() == 4 and sim.buildings.size() == 7, "Expected four squads and seven buildings")
	var ids: Array = []
	var positions: Array = []
	for squad in sim.squads:
		_check(squad.members.size() == 4, "Each squad must contain four actual members")
		for member in squad.members:
			_check(not ids.has(member.id), "Soldier IDs must be unique")
			_check(not positions.has(member.pos), "Initial soldiers must occupy distinct positions")
			ids.append(member.id)
			positions.append(member.pos)
	var initial_cooldown: float = sim.squads[0].members[0].cooldown
	sim.squads[0].members[0].hp = 1.0
	sim.start()
	_advance(sim, 1.0)
	sim.reset(12345)
	_check(sim.phase == "preparation" and sim.time == 0.0 and sim.enemies.is_empty(), "Reset must clear the active mission")
	_check(sim.squads[0].members[0].hp == sim.squads[0].members[0].max_hp, "Reset must restore soldier health")
	_check(is_equal_approx(initial_cooldown, sim.squads[0].members[0].cooldown), "Same seed must restore deterministic initial state")

func _test_preparation() -> void:
	var sim = _fresh()
	_check(sim.issue(["alpha"], "garrison", Vector2.ZERO, "apartments").ok, "Preparation must allow a rescue deployment")
	_check(sim.issue(["delta"], "repair", Vector2.ZERO, "power").ok, "Preparation must allow queuing power repair")
	var parts: int = sim.resources.parts
	_advance(sim, 60.0)
	_check(sim.squads[0].building_id == "apartments", "Predeployment must physically move soldiers")
	_check(sim.time == 0.0 and sim.wave == 0 and sim.enemies.is_empty(), "Preparation must not start the combat clock")
	_check(sim.mission.rescued == 0, "Residents must not be rescued before the action starts")
	_check(not sim.resources.power and sim.resources.parts == parts, "Power work must wait without spending parts before combat")
	sim.start()
	_advance(sim, 20.0)
	_check(sim.mission.rescued >= 12, "Resident rescue must advance after combat starts")
	_check(sim.resources.power and sim.resources.parts == parts - 40, "Started power work must consume eight real work cycles")

func _test_pathfinding() -> void:
	var sim = _fresh()
	var pairs = [
		[Vector2(4, 4), Vector2(92, 84)],
		[Vector2(4, 24), Vector2(92, 24)],
		[Vector2(16, 8), Vector2(16, 80)],
		[Vector2(48, 42), Vector2(48, 82)]
	]
	for pair in pairs:
		var path = sim.find_path(pair[0], pair[1])
		if not _check(path.size() >= 2, "A connected street route must exist"):
			continue
		var previous: Vector2 = pair[0]
		for point in path:
			var samples: int = maxi(1, int(ceil(previous.distance_to(point) / 0.2)))
			for sample in range(samples + 1):
				if not _check(not _inside_building(sim, previous.lerp(point, float(sample) / samples)), "A* segment crosses a building footprint"):
					return
			previous = point
	var squad: Dictionary = sim.squads[0]
	_check(sim.issue([squad.id], "move", Vector2(16, 80)).ok, "Cross-city move must be accepted")
	var reached: bool = false
	for _i in range(700):
		sim.tick(STEP)
		for member in squad.members:
			if not _check(not _inside_building(sim, member.pos), "Outdoor soldier crossed a building"):
				return
		if squad.order == "hold":
			reached = true
			break
	_check(reached and squad.pos.distance_to(Vector2(16, 80)) < 2.0, "Real members must finish the route")

func _test_orders() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	_check(sim.issue([squad.id], "move", Vector2(4, 80)).ok, "Initial move failed")
	_advance(sim, 1.5)
	_check(sim.issue([squad.id], "move", Vector2(92, 42), "", true).ok, "Queued move failed")
	_check(squad.queue.size() == 1, "Append must queue a second order")
	var before: Vector2 = squad.members[0].pos
	_check(sim.issue([squad.id], "move", Vector2(48, 44)).ok, "Replacement move failed")
	_check(squad.queue.is_empty(), "Replacement must discard the old queue")
	_check(squad.members[0].pos == before, "Issuing an order must not teleport a soldier")
	_check(_idle(sim, squad), "Replacement move must complete")
	_check(squad.pos.distance_to(Vector2(48, 44)) < 2.0, "Replacement must use the latest destination")
	_check(sim.issue([squad.id], "move", Vector2(66, 44)).ok, "First queued leg failed")
	_check(sim.issue([squad.id], "move", Vector2(66, 82), "", true).ok, "Second queued leg failed")
	_check(_idle(sim, squad), "The complete queue must execute")
	_check(squad.pos.distance_to(Vector2(66, 82)) < 2.0, "Last queued destination must be reached")

func _test_garrison() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	var member: Dictionary = squad.members[0]
	member.hp = 61.0
	var member_id: String = member.id
	var starting_pos: Vector2 = member.pos
	_check(sim.issue([squad.id], "garrison", Vector2.ZERO, "police").ok, "Garrison must be accepted")
	_check(member.pos == starting_pos, "Garrison order must not teleport into a window")
	_check(_idle(sim, squad), "First garrison route must finish")
	var police: Dictionary = sim.building_by_id("police")
	_check(squad.building_id == "police" and police.garrison_ids.has(squad.id), "Building occupancy must reflect arrived squad")
	for soldier in squad.members:
		_check(soldier.building_id == "police" and soldier.slot >= 0, "Each member must own a real window slot")
		_check(soldier.pos.distance_to(police.slots[soldier.slot]) < 0.05, "Member must physically stand at its window")
	var window_pos: Vector2 = member.pos
	_check(sim.issue([squad.id], "garrison", Vector2.ZERO, "clinic").ok, "Transfer to another building must be accepted")
	_check(member.pos == window_pos, "Transfer must start from the existing window")
	_check(not police.garrison_ids.has(squad.id), "Departing squad must release its old building")
	_check(_idle(sim, squad, 100.0), "Building-to-building transfer must finish")
	var clinic: Dictionary = sim.building_by_id("clinic")
	_check(squad.building_id == "clinic", "Transfer must arrive at the new building")
	_check(member.id == member_id and is_equal_approx(member.hp, 61.0), "Transfer must preserve identity and health")
	_check(member.pos.distance_to(clinic.slots[member.slot]) < 0.05, "Transferred member must occupy its actual new window")

func _test_capacity() -> void:
	var sim = _fresh()
	_check(sim.issue(["alpha"], "garrison", Vector2.ZERO, "police").ok, "First squad must reserve four windows")
	_check(sim.issue(["bravo"], "garrison", Vector2.ZERO, "police").ok, "Second squad must reserve remaining four windows")
	_check(not sim.issue(["charlie"], "garrison", Vector2.ZERO, "police").ok, "Third squad must not overbook eight windows")
	_check(_idle(sim, sim.squads[0]) and _idle(sim, sim.squads[1]), "Reserved squads must reach their windows")
	var occupied: Array = []
	for squad in [sim.squads[0], sim.squads[1]]:
		for member in squad.members:
			_check(not occupied.has(member.slot), "Two members must never share a window slot")
			occupied.append(member.slot)
	var untouched: Vector2 = sim.squads[2].members[0].pos
	_check(not sim.issue(["charlie"], "move", Vector2(NAN, 0)).ok, "Non-finite destinations must be rejected")
	_check(not sim.issue(["charlie"], "move", Vector2(-10, 40)).ok, "Out-of-bounds destinations must be rejected")
	_check(not sim.issue(["charlie"], "move", sim.buildings[0].pos).ok, "Street move must not enter a building center")
	_check(sim.squads[2].members[0].pos == untouched, "Invalid commands must leave real position unchanged")

func _test_healing() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	squad.members[0].hp = 30.0
	_advance(sim, STEP)
	var kits: int = squad.medkits
	_check(sim.issue([squad.id], "heal").ok, "Injured squad must be treatable")
	_advance(sim, 1.0)
	_check(is_equal_approx(squad.members[0].hp, 30.0), "Treatment must take time")
	_check(sim.issue([squad.id], "hold").ok, "Treatment must be interruptible")
	_advance(sim, 3.0)
	_check(squad.medkits == kits and is_equal_approx(squad.members[0].hp, 30.0), "Interrupted treatment must give no free health")
	_check(sim.issue([squad.id], "heal").ok, "Restarted treatment must be accepted")
	_check(_idle(sim, squad, 4.0), "Treatment must finish")
	_check(squad.medkits == kits - 1 and squad.members[0].hp > 30.0, "Completed treatment must consume one kit for health")
	squad.medkits = 0
	var health: float = squad.members[0].hp
	_check(not sim.issue([squad.id], "heal").ok, "Healing without a kit must be rejected")
	_advance(sim, 4.0)
	_check(squad.members[0].hp == health, "Rejected treatment must not heal later")

func _test_resupply() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	for member in squad.members:
		member.reserve = 0
	sim.resources.ammo = 65
	var rounds: int = _rounds(squad)
	_check(sim.issue([squad.id], "resupply", Vector2.ZERO, "warehouse").ok, "Warehouse resupply must be accepted")
	_check(_idle(sim, squad), "Resupply trip must finish")
	_check(_rounds(squad) - rounds == 65 and sim.resources.ammo == 0, "Added rounds must exactly consume the limited public ammo stock")
	_check(sim.issue([squad.id], "garrison", Vector2.ZERO, "clinic").ok, "Clinic must be reachable")
	_check(_idle(sim, squad), "Clinic garrison must finish")
	_advance(sim, 6.0)
	_check(sim.building_by_id("clinic").secured, "Clinic must be secured through actual occupancy")
	squad.medkits = 0
	var medicine: int = sim.resources.medicine
	_check(sim.issue([squad.id], "resupply", Vector2.ZERO, "clinic").ok, "Secured clinic must supply carried kits")
	_check(_idle(sim, squad), "Clinic supply trip must finish")
	_check(squad.medkits == 3 and sim.resources.medicine == medicine - 3, "Medical replenishment must deduct public medicine")

func _test_repair() -> void:
	var sim = _fresh()
	var engineer: Dictionary = sim.squads[3]
	var police: Dictionary = sim.building_by_id("police")
	police.hp -= 80.0
	var parts: int = sim.resources.parts
	_check(sim.issue([engineer.id], "repair", Vector2.ZERO, "police").ok, "Damaged building must be repairable")
	_check(police.hp == police.max_hp - 80.0, "Repair order must not instantly restore health")
	_check(_idle(sim, engineer), "Repair trip must finish")
	_check(police.hp == police.max_hp and sim.resources.parts == parts - 15, "Three engineer repair cycles must consume fifteen parts")
	parts = sim.resources.parts
	_check(sim.issue([engineer.id], "repair", Vector2.ZERO, "power").ok, "Power must require an engineering repair action")
	sim.start()
	_check(_idle(sim, engineer), "Power restoration must finish")
	_check(sim.resources.power and sim.resources.parts == parts - 40, "Eight engineering work cycles must consume forty parts to restore power")
	police.hp -= 30.0
	sim.resources.parts = 4
	_check(not sim.issue([engineer.id], "repair", Vector2.ZERO, "police").ok, "Insufficient parts must reject repair")

func _test_reload() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	var member: Dictionary = squad.members[0]
	member.ammo = 0
	member.reserve = 17
	var total: int = _rounds(squad)
	sim.start()
	_advance(sim, STEP)
	_check(member.reload > 0 and member.ammo == 0 and member.reserve == 17, "Empty magazine must start a delayed reload")
	_advance(sim, 1.0)
	_check(member.ammo == 0 and member.reserve == 17, "Rounds must not transfer before reload completes")
	_advance(sim, 2.0)
	_check(member.ammo == 17 and member.reserve == 0, "Partial reserve must refill exactly that many rounds")
	_check(_rounds(squad) == total, "Reload must conserve carried ammunition")
	member.ammo = 0
	member.reserve = 0
	_advance(sim, 1.0)
	_check(member.ammo == 0 and member.reload <= 0, "Empty reserves must not manufacture another magazine")

func _test_enemies() -> void:
	var sim = _fresh()
	# This isolated fixture disarms defenders so enemy damage cannot be hidden by kills.
	for squad in sim.squads:
		for member in squad.members:
			member.ammo = 0
			member.reserve = 0
	sim.start()
	_advance(sim, 7.0)
	if not _check(not sim.enemies.is_empty(), "The first wave must spawn through normal mission time"):
		return
	var enemy: Dictionary = sim.enemies[0]
	var first_position: Vector2 = enemy.pos
	var old_health: float = 0.0
	for squad in sim.squads:
		old_health += squad.hp
	for _i in range(400):
		sim.tick(STEP)
		for infected in sim.enemies:
			if not _check(not _inside_building(sim, infected.pos), "Enemy navigation crossed a building footprint"):
				return
	var new_health: float = 0.0
	for squad in sim.squads:
		new_health += squad.hp
	_check(enemy.pos.distance_to(first_position) > 10.0, "Enemies must physically advance toward defenders")
	_check(new_health < old_health, "Unopposed enemies must reach and damage actual soldiers")
	_check(sim.kills == 0, "Disarmed defenders must not obtain unexplained kills")

func _test_firing() -> void:
	var sim = _fresh()
	var initial_rounds: int = 0
	for squad in sim.squads:
		initial_rounds += _rounds(squad)
	sim.start()
	var observed_shot: bool = false
	for _i in range(450):
		sim.tick(STEP)
		for effect in sim.effects:
			if effect.type == "shot":
				observed_shot = true
				_check(effect.has("shooter_id"), "Shot effect must refer to a real firing member")
	var remaining_rounds: int = 0
	for squad in sim.squads:
		remaining_rounds += _rounds(squad)
		for member in squad.members:
			_check(member.ammo >= 0 and member.reserve >= 0, "Combat must not spend negative ammo")
	_check(observed_shot and sim.kills > 0, "Actual target acquisition must produce shots and kills")
	_check(remaining_rounds < initial_rounds, "Combat damage must spend carried ammunition")
	_check(sim.resources.ammo == 720, "Ordinary firing must not silently refill from remote public stock")

func _test_window_fire() -> void:
	var sim = _fresh()
	var squad: Dictionary = sim.squads[0]
	_check(sim.issue([squad.id], "garrison", Vector2.ZERO, "police").ok, "Window fire fixture must garrison legally")
	_check(_idle(sim, squad), "Window fire fixture must reach actual windows")
	for other_squad in sim.squads:
		if other_squad.id != squad.id:
			for member in other_squad.members:
				member.ammo = 0
				member.reserve = 0
	sim.start()
	_advance(sim, 6.1)
	if not _check(not sim.enemies.is_empty(), "Window fixture requires a real spawned enemy"):
		return
	# Place one durable enemy on either side of the same wall to isolate firing geometry.
	var enemy: Dictionary = sim.enemies[0]
	sim.enemies.clear()
	sim.enemies.append(enemy)
	enemy.hp = 10000.0
	enemy.pos = Vector2(10, 12)
	enemy.path.clear()
	var ammunition: int = _rounds(squad)
	_check(sim.issue([squad.id], "face", enemy.pos).ok, "Facing order must be accepted")
	_advance(sim, 0.5)
	_check(_rounds(squad) == ammunition, "Turning inward must not shoot through the garrison's own walls")
	enemy.pos = Vector2(10, 42)
	enemy.path.clear()
	_check(sim.issue([squad.id], "face", enemy.pos).ok, "Outward facing order must be accepted")
	_advance(sim, 0.5)
	_check(_rounds(squad) < ammunition, "Actual windows must fire at visible targets outside their facade")

func _test_save() -> void:
	var original = _fresh(9217)
	original.issue(["alpha"], "garrison", Vector2.ZERO, "police")
	original.issue(["charlie"], "move", Vector2(66, 44))
	original.start()
	_advance(original, 19.3)
	var encoded: PackedByteArray = var_to_bytes(original.to_save())
	var decoded = bytes_to_var(encoded)
	var resumed = _fresh(1)
	if not _check(resumed.from_save(decoded), "A serialized valid save must restore"):
		return
	_check(original.to_save() == resumed.to_save(), "Restored state must preserve vectors, members, RNG and pending waves")
	for _i in range(350):
		original.tick(STEP)
		resumed.tick(STEP)
	_check(original.to_save() == resumed.to_save(), "Restored battle must continue deterministically across future waves")
	var before = resumed.to_save()
	_check(not resumed.from_save({"version": -1}), "Unknown save version must be rejected")
	_check(resumed.to_save() == before, "Rejecting a save must leave the current battle untouched")
	decoded.squads[0].members[0].hp = 1.0
	_check(resumed.squads[0].members[0].hp != 1.0, "Restoration must not retain aliases into the supplied save")

func _expect_invalid_save(sim, description: String, damage: Callable) -> void:
	var before: Dictionary = sim.to_save()
	var broken: Dictionary = before.duplicate(true)
	damage.call(broken)
	_check(not sim.from_save(broken), "Damaged save must be rejected: " + description)
	_check(sim.to_save() == before, "Rejected save must preserve the complete live battle: " + description)

func _test_damaged_save() -> void:
	var sim = _fresh(31415)
	sim.issue(["alpha"], "garrison", Vector2.ZERO, "police")
	sim.issue(["charlie"], "move", Vector2(66, 44))
	sim.issue(["charlie"], "move", Vector2(66, 82), "", true)
	sim.start()
	_advance(sim, 6.1)
	if not _check(not sim.enemies.is_empty() and not sim.to_save().pending.is_empty(), "Save fixture must contain live enemies and a pending spawn wave"):
		return
	_expect_invalid_save(sim, "missing member fields", func(data): data.squads[0].members[0].erase("hp"))
	_expect_invalid_save(sim, "wrong member field type", func(data): data.squads[0].members[0].hp = "injured")
	_expect_invalid_save(sim, "non-finite member position", func(data): data.squads[0].members[0].pos = Vector2(INF, 12))
	_expect_invalid_save(sim, "invalid path element", func(data): data.squads[0].members[0].path = ["missing waypoint"])
	_expect_invalid_save(sim, "invalid window index", func(data): data.squads[0].members[0].slot = 8)
	_expect_invalid_save(sim, "invalid maximum health", func(data): data.squads[0].members[0].max_hp = 0)
	_expect_invalid_save(sim, "duplicate squad identity", func(data): data.squads[1].id = "alpha")
	_expect_invalid_save(sim, "missing soldier", func(data): data.squads[0].members.pop_back())
	_expect_invalid_save(sim, "unknown current order", func(data): data.squads[0].order = "teleport")
	_expect_invalid_save(sim, "unknown occupied building", func(data): data.squads[0].building_id = "missing")
	_expect_invalid_save(sim, "truncated queued order", func(data): data.squads[2].queue = [{"kind": "move"}])
	_expect_invalid_save(sim, "non-finite queued target", func(data): data.squads[2].queue = [{"kind": "move", "target": Vector2(NAN, 44), "building_id": ""}])
	_expect_invalid_save(sim, "missing window geometry", func(data): data.buildings[0].slots.pop_back())
	_expect_invalid_save(sim, "invalid building dimensions", func(data): data.buildings[0].size.x = 0)
	_expect_invalid_save(sim, "invalid building occupancy", func(data): data.buildings[0].garrison_ids = [42])
	_expect_invalid_save(sim, "non-finite power repair progress", func(data): data.buildings[5].repair_progress = INF)
	_expect_invalid_save(sim, "missing enemy fields", func(data): data.enemies[0].erase("path"))
	_expect_invalid_save(sim, "unknown enemy type", func(data): data.enemies[0].type = "missing")
	_expect_invalid_save(sim, "invalid pending spawn", func(data): data.pending[0].pos = "outside")
	_expect_invalid_save(sim, "invalid resource container", func(data): data.resources = [])
	_expect_invalid_save(sim, "missing mission objective", func(data): data.mission.erase("target"))
	_expect_invalid_save(sim, "invalid mission phase", func(data): data.phase = "missing")
	_expect_invalid_save(sim, "non-finite battle clock", func(data): data.time = NAN)
	_expect_invalid_save(sim, "invalid log entry", func(data): data.log = [42])
	# Rejection must leave movement, RNG and future waves operational as well as
	# preserving the immediate snapshot; compare against an untouched restoration.
	var control = _fresh(1)
	if not _check(control.from_save(sim.to_save()), "A valid save must remain loadable after damaged-save rejection"):
		return
	_advance(sim, 12.0)
	_advance(control, 12.0)
	_check(sim.to_save() == control.to_save(), "Rejected saves must not disturb subsequent navigation or combat")

func _test_multifloor_movement() -> void:
	var sim = _fresh()
	var squad = sim.squads[0]
	var building = sim.building_by_id("apartments")
	var original: Vector2 = squad.members[0].pos
	_check(sim.issue_floor([squad.id], building.id, 2).ok, "Third-floor garrison command must be accepted")
	_check(squad.members[0].pos == original and squad.members[0].elevation == 0.0, "Floor orders cannot teleport a soldier")
	var saw_stair = false
	var arrived = false
	for _step in range(1000):
		var old_positions: Array[Vector3] = []
		for member in squad.members: old_positions.append(Vector3(member.pos.x, member.elevation, member.pos.y))
		sim.tick(STEP)
		for i in range(squad.members.size()):
			var member = squad.members[i]
			var now = Vector3(member.pos.x, member.elevation, member.pos.y)
			if not _check(now.distance_to(old_positions[i]) <= member.speed * STEP + 0.09, "Interior movement must not teleport between heights"):
				return
			if member.elevation > 0.05 and member.elevation < 6.75 and sim._on_stairs(member): saw_stair = true
			if member.building_id != "":
				var b = sim.building_by_id(member.building_id)
				for obstacle in sim.City.floor_layout(b, member.floor).obstacles:
					if not _check(not obstacle.has_point(member.pos), "Soldiers must route around the shared furniture footprints"):
						return
		if squad.order == "hold":
			arrived = true
			break
	_check(saw_stair and arrived, "Actual stair movement must reach the requested floor")
	for member in squad.members:
		_check(member.floor == 2 and is_equal_approx(member.elevation, 6.8), "Each member must physically reach the third storey")
		_check(member.pos.distance_to(building.slots[member.slot]) < 0.05, "Upper-floor window occupancy requires arrival at its real slot")
	_check(not sim.issue_floor([squad.id], building.id, 4).ok, "A nonexistent floor must be rejected")

func _test_multifloor_capacity() -> void:
	var sim = _fresh()
	_check(sim.issue_floor(["alpha", "bravo"], "police", 0).ok, "Two squads can reserve the ground floor")
	_check(not sim.issue_floor(["charlie"], "police", 0).ok, "A full floor cannot accept another squad")
	_check(sim.issue_floor(["charlie", "delta"], "police", 1).ok, "Upstairs retains separate empty windows")
	for squad in sim.squads: _check(_idle(sim, squad), "All four squads must reach their reserved floor")
	var occupied = []
	for squad in sim.squads:
		for member in squad.members:
			var key = "%d:%d" % [member.floor, member.slot]
			_check(not occupied.has(key), "No two soldiers can claim the same floor/window pair")
			occupied.append(key)
	_check(not sim.issue_floor(["alpha"], "police", 1).ok, "A full upper floor must reject a floor transfer")

func _test_multifloor_retreat() -> void:
	var sim = _fresh()
	var squad = sim.squads[0]
	sim.issue_floor([squad.id], "apartments", 2)
	_check(_idle(sim, squad), "Retreat fixture must arrive upstairs")
	var before: Vector2 = squad.members[0].pos
	_check(sim.issue([squad.id], "retreat").ok, "Upper-floor retreat must be accepted")
	_check(squad.members[0].pos == before and squad.members[0].elevation > 6, "Retreat must begin at the existing upstairs position")
	var descending = false
	for _step in range(800):
		sim.tick(STEP)
		for member in squad.members:
			if member.elevation > 0.1 and member.elevation < 6.7: descending = true
			if member.building_id == "": _check(is_zero_approx(member.elevation), "A soldier cannot float from an upstairs window into the street")
		if squad.order == "hold": break
	_check(descending and squad.pos.distance_to(Vector2(48, 44)) < 2.0, "Evacuation must follow stairs, entrance and street route")

func _single_enemy(sim, pos: Vector2, bid = "", level = 0) -> Dictionary:
	return {"id": "test_z", "type": "walker", "pos": pos, "hp": 10000.0, "max_hp": 10000.0,
		"heading": 0.0, "attack_flash": 0.0, "cooldown": 0.0, "path": [], "path_heights": [], "repath": 0.0,
		"target_member": "", "target_building": "", "building_id": bid, "floor": level, "target_floor": level,
		"elevation": level * 3.4, "speed": 2.05, "damage": 9.0, "interval": 1.2, "last_goal": Vector2(-100, -100)}

func _test_vertical_combat() -> void:
	var sim = _fresh()
	var squad = sim.squads[0]
	sim.issue_floor([squad.id], "apartments", 2)
	_check(_idle(sim, squad), "Vertical combat fixture must reach the upper floor")
	for other in sim.squads:
		if other.id != squad.id:
			for member in other.members: member.hp = 0.0
	var member = squad.members[0]
	var enemy = _single_enemy(sim, member.pos, "apartments", 1)
	enemy.speed = 0.0
	enemy.repath = 999.0
	enemy.target_member = member.id
	enemy.target_building = "apartments"
	sim.enemies.append(enemy)
	sim.start()
	var rounds = _rounds(squad)
	var health = member.hp
	_advance(sim, 1.0)
	_check(_rounds(squad) == rounds and member.hp == health, "Soldiers and infected cannot attack through a floor slab")
	enemy.floor = 2
	enemy.elevation = 6.8
	_advance(sim, 0.2)
	_check(_rounds(squad) < rounds and member.hp < health, "Combat becomes possible when both units occupy the same room level")
	var recorded_height = false
	for effect in sim.effects:
		if effect.type == "shot" and effect.get("from_elevation", 0.0) > 6: recorded_height = true
	_check(recorded_height, "Bullet effects must carry the shooter's actual storey height")
	var outside_target: Vector2 = member.pos + Vector2(-27, 9.5)
	_check(sim._firing_line_clear(member, outside_target), "Upper windows must retain an outward firing line")
	var ground_member = member.duplicate(true)
	ground_member.floor = 0
	ground_member.elevation = 0.0
	var outside = _single_enemy(sim, outside_target)
	sim.enemies.assign([outside])
	member.heading = 0.0
	ground_member.heading = 0.0
	_check(not sim._soldier_target(member).is_empty() and sim._soldier_target(ground_member).is_empty(), "An upper-floor vantage must extend effective firing range")

func _test_indoor_infected() -> void:
	var sim = _fresh()
	var squad = sim.squads[0]
	var building = sim.building_by_id("police")
	sim.issue_floor([squad.id], building.id, 1)
	_check(_idle(sim, squad), "Indoor pursuit fixture must reach upstairs")
	for other in sim.squads:
		for member in other.members:
			member.ammo = 0
			member.reserve = 0
			if other.id != squad.id: member.hp = 0.0
	var enemy = _single_enemy(sim, building.door)
	enemy.damage = 40.0
	sim.enemies.append(enemy)
	var initial_hp = squad.hp
	sim.start()
	var saw_inside = false
	var saw_climb = false
	var saw_upper = false
	for _step in range(900):
		sim.tick(STEP)
		if enemy.building_id == building.id:
			saw_inside = true
			if sim._on_stairs(enemy): saw_climb = true
			if enemy.floor == 1: saw_upper = true
		if saw_upper and squad.hp < initial_hp: break
	_check(building.breached and building.door_hp == 0, "Unopposed infected must physically break the entrance")
	_check(saw_inside and saw_climb and saw_upper, "Infected must enter the door and climb actual stairs to the defenders")
	_check(squad.hp < initial_hp, "Upstairs infected must eventually reach and damage upstairs soldiers")

func _test_vertical_save() -> void:
	var original = _fresh()
	original.issue_floor(["alpha"], "apartments", 2)
	var found = false
	for _step in range(800):
		original.tick(STEP)
		if original._on_stairs(original.squads[0].members[0]):
			found = true
			break
	_check(found, "Save fixture must be in the middle of a stair flight")
	var saved = bytes_to_var(var_to_bytes(original.to_save()))
	var restored = _fresh()
	_check(restored.from_save(saved), "Mid-stair state must load")
	_advance(original, 16.0)
	_advance(restored, 16.0)
	_check(original.to_save() == restored.to_save(), "Restored stairs and window arrival must remain deterministic")
	var redirected = _fresh()
	_check(redirected.from_save(saved), "A mid-flight command fixture must restore")
	var soldier = redirected.squads[0].members[0]
	var before_redirect = Vector3(soldier.pos.x, soldier.elevation, soldier.pos.y)
	_check(redirected.issue_floor_position(["alpha"], "apartments", 0, Vector2(74,22)).ok, "A new room command must be accepted while climbing stairs")
	_check(before_redirect == Vector3(soldier.pos.x, soldier.elevation, soldier.pos.y), "Changing a stair command cannot teleport to a landing")
	_check(_idle(redirected, redirected.squads[0]), "A changed stair route must reach the new room")
	_check(soldier.floor == 0 and is_zero_approx(soldier.elevation), "Changed orders must reach their actual requested level")
	_expect_invalid_save(restored, "missing vertical waypoint heights", func(data): data.squads[0].members[0].path_heights = [0.0])
	_expect_invalid_save(restored, "invalid storey height", func(data): data.squads[0].members[0].elevation = 999.0)
	var old = _fresh().to_save()
	old.version = 1
	for squad in old.squads:
		squad.erase("floor")
		squad.erase("target_floor")
		for member in squad.members:
			member.erase("elevation")
			member.erase("target_floor")
			member.erase("path_heights")
	for building in old.buildings:
		building.erase("door_hp")
		building.erase("door_max_hp")
		building.erase("breached")
	_check(restored.from_save(old), "Existing version 1 ground-floor battles must migrate")
	_check(restored.to_save().version == 4 and restored.squads[0].members[0].elevation == 0, "Migration must preserve ground-floor placement and use the new save version")

func _test_room_orders() -> void:
	var sim = _fresh()
	var b = sim.building_by_id("police")
	var squad = sim.squads[0]
	var target: Vector2 = b.pos + Vector2(-6, -2)
	_check(sim.issue_floor_position([squad.id], b.id, 1, target).ok, "A room move upstairs must be a valid tactical order")
	var saw_door = false
	for _step in range(800):
		sim.tick(STEP)
		for member in squad.members:
			if member.building_id == b.id:
				for wall in sim.City.floor_layout(b, member.floor).walls:
					if not _check(not wall.has_point(member.pos), "Indoor relocation must go through door openings, never room walls"):
						return
				var local: Vector2 = member.pos - b.pos
				if absf(local.x + 3.1) < 0.4 and absf(local.y) >= 3.0 and absf(local.y) <= 6.0: saw_door = true
		if squad.order == "hold": break
	_check(saw_door and squad.floor == 1 and squad.pos.distance_to(target) < 1.0, "The squad must use the room doorway and reach the chosen upstairs position")
	for member in squad.members: _check(member.slot == -1, "A hallway order must not claim an unrelated firing window")
	var furniture = sim.City.floor_layout(b, 1).furniture[0]
	var before = squad.members[0].pos
	_check(not sim.issue_floor_position([squad.id], b.id, 1, furniture.pos).ok, "Furniture is not a legal standing destination")
	_check(squad.members[0].pos == before, "Rejected furniture target cannot teleport or redirect the squad")
	_check(not sim._inside_line_clear(b, 1, b.pos + Vector2(-5, -1), b.pos + Vector2(-5, 1)), "Room divider blocks fire between adjacent rooms")
	_check(sim._inside_line_clear(b, 1, b.pos + Vector2(-4, -3.7), b.pos + Vector2(-2, -3.7)), "An open room doorway permits a firing line")

func _test_vehicle_navigation() -> void:
	var sim = _fresh()
	for obstacle in sim.City.street_obstacles():
		_check(not sim.is_walkable(obstacle.pos), "Vehicle bodies must be solid to street orders")
	var squad = sim.squads[0]
	_check(sim.issue([squad.id], "move", Vector2(32, 78)).ok, "Street detour around parked cars must be routable")
	for _step in range(800):
		sim.tick(STEP)
		for member in squad.members:
			for obstacle in sim.City.street_obstacles():
				if not _check(not Rect2(obstacle.pos - obstacle.size / 2, obstacle.size).has_point(member.pos), "Moving soldiers cannot intersect a parked car"):
					return
		if squad.order == "hold": break
	_check(squad.pos.distance_to(Vector2(32, 78)) < 2.0, "Vehicle detour must still arrive at its destination")

func _test_building_variation() -> void:
	var data = _fresh()
	var seen_sizes = []
	for b in data.buildings:
		_check(not seen_sizes.has(b.size), "Every civic building must have its own footprint")
		seen_sizes.append(b.size)
		for slot in b.slots: _check(Rect2(b.pos-b.size/2,b.size).has_point(slot), "Window slots must remain inside narrow buildings")
		for level in range(b.floors):
			var layout = data.City.floor_layout(b, level)
			_check(not layout.floor_name.is_empty(), "Every storey has a real room-use label")
			for item in layout.furniture:
				_check(Rect2(b.pos-b.size/2,b.size).encloses(Rect2(item.pos-item.size/2,item.size)), "Furniture must fit the actual footprint")
			if b.floors>1:
				_check(data.is_interior_walkable(b,layout.stair_bottom,level) and data.is_interior_walkable(b,layout.stair_top,level), "Both landings must be usable in narrow and short buildings")
		var sim = _fresh()
		var squad=sim.squads[0]
		_check(sim.issue_floor([squad.id],b.id,b.floors-1).ok,"Highest-floor deployment must be accepted for each building")
		for _step in range(1000):
			sim.tick(STEP)
			for member in squad.members:
				if member.building_id != "":
					for obstacle in sim.City.floor_layout(sim.building_by_id(member.building_id),member.floor).obstacles:
						if not _check(not obstacle.has_point(member.pos),"Highest-floor route blocked in %s, floor %d, at %s, obstacle %s" % [b.id, member.floor, member.pos, obstacle]):
							return
			if squad.order=="hold":break
		_check(squad.order=="hold" and squad.floor==b.floors-1,"Every building must have a reachable highest floor")
	var apartment=data.building_by_id("apartments")
	_check(apartment.floors==4,"Apartments must offer four playable storeys")
	var lower=data.City.floor_layout(apartment,0)
	var upper=data.City.floor_layout(apartment,1)
	_check(lower.furniture.map(func(item):return item.kind)!=upper.furniture.map(func(item):return item.kind),"Apartment lobby and homes must have different furnishing programmes")
	var names=[]
	for squad in data.squads:
		for member in squad.members:
			_check(not member.name.begins_with("队员") and not member.callsign.is_empty() and not names.has(member.name),"Soldiers have distinct personal names and call signs")
			names.append(member.name)

func _test_veterancy() -> void:
	var sim = _fresh()
	var squad=sim.squads[0]
	var member=squad.members[0]
	sim.start()
	var last_enemy:Dictionary={}
	for i in range(18):
		var enemy=_single_enemy(sim,member.pos+Vector2(0,3))
		enemy.hp=1.0
		member.cooldown=0.0
		sim._soldier_fire(member,squad,enemy)
		last_enemy=enemy
		if i==2:_check(member.rank==1,"Three real credited kills reach the first training threshold")
		if i==8:_check(member.rank==2,"Nine kills promote an experienced veteran")
	_check(member.rank==3 and member.xp==180 and member.kills==18,"Kills train the same persistent soldier through all four ranks")
	_check(is_equal_approx(member.damage,member.base_damage*1.18),"Elite damage must derive from the original weapon statistic once")
	_check(member.reload_duration<member.base_reload,"Veteran reload duration must actually shorten")
	var before=member.xp
	sim._credit_kill(member,last_enemy)
	_check(member.xp==before and member.kills==18,"One dead enemy cannot award kill experience twice")
	var saved=sim.to_save()
	for _i in range(4):
		_check(sim.from_save(saved),"Trained soldiers must restore")
		_check(sim.to_save()==saved,"Repeated loading cannot multiply veteran bonuses or lose experience")
	_expect_invalid_save(sim,"inconsistent veteran rank",func(record):record.squads[0].members[0].rank=99)
	var healing=_fresh()
	var medic=healing.squads[2]
	medic.members[0].hp=20.0
	healing.tick(STEP)
	healing.issue([medic.id],"heal")
	_advance(healing,1.0)
	healing.issue([medic.id],"hold")
	_check(medic.members[0].xp==0,"Interrupted support grants no free experience")
	healing.issue([medic.id],"heal")
	_check(_idle(healing,medic,4.0),"Treatment must complete normally")
	_check(medic.members[0].xp>0 and medic.medkits==2,"Support experience requires completed treatment and a consumed kit")

func _test_enemy_evolution() -> void:
	var sim=_fresh()
	for i in range(40):_check(sim._trait_for(3,i)=="none","Early waves remain free of adaptations")
	var adaptations=[]
	for i in range(40):
		var adaptation=sim._trait_for(8,i)
		if not adaptations.has(adaptation):adaptations.append(adaptation)
	_check(adaptations.has("armored") and adaptations.has("frenzied") and adaptations.has("evolved"),"Late waves combine distinct adaptation traits")
	sim.wave=8
	sim._wave_at=9999.0
	for adaptation in ["none","armored","frenzied","evolved"]:
		sim._pending.append({"type":"walker","pos":Vector2(32,4),"trait":adaptation})
	for _i in range(25):sim._spawn_logic(STEP)
	_check(sim.enemies.size()==4,"Queued adaptations must become real enemies")
	if sim.enemies.size()!=4:return
	var ordinary=sim.enemies[0]
	var armored=sim.enemies[1]
	var frenzied=sim.enemies[2]
	var evolved=sim.enemies[3]
	_check(frenzied.speed>ordinary.speed and frenzied.damage>ordinary.damage,"Frenzy changes real movement and attack values")
	_check(evolved.max_hp>ordinary.max_hp and evolved.armor>0,"Evolved enemies have additional durability")
	var member=sim.squads[0].members[0]
	var normal_hp=ordinary.hp
	var armor_hp=armored.hp
	member.cooldown=0
	sim._soldier_fire(member,sim.squads[0],ordinary)
	member.cooldown=0
	sim._soldier_fire(member,sim.squads[0],armored)
	_check(armored.armor>0 and armor_hp-armored.hp<normal_hp-ordinary.hp,"Armor must reduce actual firearm damage")
	var resumed=_fresh()
	_check(resumed.from_save(sim.to_save()) and resumed.enemies[1].trait=="armored","Evolution traits survive a real save/restore")

func _test_road_surfaces() -> void:
	var sim=_fresh()
	for patch in sim.City.surface_patches():
		_check(sim.City.surface_at(patch.pos)==patch.kind,"Renderer patches and queried movement surface must agree")
		_check(sim.is_walkable(patch.pos),"Slow road surfaces must stay navigable")
	var squad=sim.squads[0]
	var member=squad.members[0]
	for sample in [[Vector2(32,44),"asphalt",1.0],[Vector2(32,30),"rubble",0.82],[Vector2(64,57),"puddle",0.92],[Vector2(16,35),"sidewalk",1.0]]:
		member.pos=sample[0]
		member.elevation=0.0
		member.building_id=""
		member.path=[member.pos+Vector2(0,2)]
		member.path_heights=[0.0]
		squad.order="move"
		var previous:Vector2=member.pos
		sim._move_member(member,squad,STEP)
		_check(member.surface==sample[1],"Footstep state reports the material under the soldier")
		_check(is_equal_approx(member.pos.distance_to(previous),member.speed*STEP*sample[2]),"Ground type changes actual soldier travel distance")
	var enemy=_single_enemy(sim,Vector2(32,30))
	enemy.path=[Vector2(32,32)]
	enemy.path_heights=[0.0]
	var previous:Vector2=enemy.pos
	sim._move_enemy(enemy,STEP)
	_check(enemy.surface=="rubble" and is_equal_approx(enemy.pos.distance_to(previous),enemy.speed*STEP*.82),"Infected obey the same debris movement rule")

func _test_full_mission() -> void:
	var sim = _fresh(73421)
	# Only public commands and elapsed simulation time are used in this complete run.
	# No resources, damage, spawns, objectives, timers or result flags are modified.
	_check(sim.issue_floor(["alpha"], "apartments", 3).ok, "Rescue deployment must be legal")
	_check(sim.issue(["bravo"], "garrison", Vector2.ZERO, "warehouse").ok, "Supply deployment must be legal")
	_check(sim.issue_floor(["charlie"], "clinic", 1).ok, "Medical deployment must be legal")
	_check(sim.issue(["delta"], "repair", Vector2.ZERO, "power").ok, "Power repair deployment must be legal")
	_check(sim.issue_floor(["delta"], "power", 1, true).ok, "Power defense queue must be legal")
	# Public preparation time positions defenders but cannot complete rescue/power.
	_advance(sim, 60.0)
	sim.start()
	var retreat_issued: bool = false
	var max_alive_enemies: int = 0
	for step in range(5500):
		if sim.phase in ["victory", "defeat"]:
			break
		if sim.time >= 465.0 and not retreat_issued:
			sim.issue(["alpha", "bravo", "charlie", "delta"], "retreat")
			retreat_issued = true
		if step % 20 == 0:
			for squad in sim.squads:
				if squad.hp <= 0 or squad.order != "hold":
					continue
				if squad.medkits > 0 and squad.hp < squad.max_hp * 0.75:
					sim.issue([squad.id], "heal")
				elif sim.time < 420.0 and squad.reserve < 50 and sim.resources.ammo > 0:
					var previous_building: String = squad.building_id
					var previous_floor: int = squad.floor
					if sim.issue([squad.id], "resupply", Vector2.ZERO, "warehouse").ok and previous_building != "":
						sim.issue_floor([squad.id], previous_building, previous_floor, true)
		sim.tick(STEP)
		max_alive_enemies = maxi(max_alive_enemies, sim.enemies.size())
	_check(sim.phase in ["victory", "defeat"], "Full run must terminate by the real mission deadline")
	_check(sim.phase == "victory", "The tested rescue, supply and evacuation strategy must remain winnable")
	_check(not sim.mission.result.is_empty(), "Terminal result must explain the outcome")
	_check(sim.wave >= 1 and max_alive_enemies > 0 and sim.kills > 0, "Full run must contain real waves and combat")
	_check(sim.resources.ammo >= 0 and sim.resources.medicine >= 0 and sim.resources.parts >= 0, "Legal strategy must preserve non-negative resource balances")
	if sim.phase == "victory":
		_check(sim.time >= 480.0 and sim.time <= 540.1, "Victory must occur inside the real evacuation window")
		_check(sim.mission.rescued >= 12 and sim.resources.power, "Victory requires actual resident rescue and power restoration")
		_check(sim.mission.evacuated > 0, "Victory requires actual surviving members at evacuation")
	else:
		var alive: int = 0
		for squad in sim.squads:
			for member in squad.members:
				if member.hp > 0:
					alive += 1
		_check(alive == 0 or sim.time >= 540.0, "Defeat must follow total casualties or the real missed deadline")
	print("  Full mission: %s at %.1fs, wave %d, %d kills, %d rescued, %d evacuated — %s" % [sim.phase, sim.time, sim.wave, sim.kills, sim.mission.rescued, sim.mission.evacuated, sim.mission.result])
