extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Medicine = preload("res://scripts/field_medicine.gd")
var checks = 0
var failures = 0

func _initialize(): call_deferred("run")
func check(value, label):
	checks += 1
	if not value: failures += 1; push_error(label)
	else: print("PASS: ", label)
func advance(sim, seconds):
	for i in range(ceili(seconds / 0.05)): sim.tick(0.05)
func fixture():
	var sim = Sim.new()
	var patient = sim.squads[0].members[0]
	patient.pos = Vector2(30, 44); patient.hp = 35.0
	sim.squads[2].members[0].pos = Vector2(33, 44)
	for squad in sim.squads: sim._update_totals(squad)
	return sim
func until_stage(sim, stage, limit = 45.0):
	for i in range(ceili(limit / 0.05)):
		sim.tick(0.05)
		if sim.squads[2].get("medical_job", {}).get("stage", "") == stage: return true
	return false
func finished(sim, limit = 60.0):
	for i in range(ceili(limit / 0.05)):
		sim.tick(0.05)
		if sim.squads[2].order == "hold": return true
	return false

func run():
	check(AudioServer.get_driver_name() == "Dummy", "medical regression never opens a hardware audio driver")
	var sim = fixture(); var medic = sim.squads[2]; var patient = sim.member_by_id("alpha_0")
	var before = sim.to_save()
	check(sim.aid_availability(["charlie"], "alpha_0").ok and sim.to_save() == before, "medical preview is read-only and names a real patient")
	check(not sim.issue_aid(["alpha"], "alpha_0").ok and not sim.issue_aid(["charlie"], "missing").ok, "non-medical squads and unknown patients are rejected")
	check(sim.issue_aid(["charlie"], "alpha_0").ok and medic.medical_job.provider_id == "charlie_0", "nearest living medic receives the named cross-squad patient")
	check(patient.hp == 35 and medic.medkits == 3 and sim.squads[0].medkits == 2, "acceptance creates neither health nor a resource debit")
	check(until_stage(sim, "treat") and sim.member_by_id("charlie_0").pos.distance_to(patient.pos) <= Medicine.REACH, "medic physically reaches patient before kneeling")
	check(patient.medical_pose == "wounded" and sim.member_by_id("charlie_0").medical_pose == "kneel", "provider and patient expose distinct physical action poses")
	check(not sim.issue_aid(["charlie"], "alpha_0").ok and not sim.issue(["alpha"], "heal").ok, "duplicate assignment and simultaneous self-healing cannot overlap")
	advance(sim, 1.0)
	check(patient.hp == 35 and medic.medkits == 3, "partial treatment offers no health or resource change")
	check(until_stage(sim, "recover"), "completed bandaging enters a separate packing animation")
	check(patient.hp == 85 and medic.medkits == 2 and sim.squads[0].medkits == 2, "completion heals only named patient and debits the provider squad exactly once")
	check(finished(sim) and not patient.has("medical_pose") and not medic.has("medical_job"), "packing releases both actors without stale action flags")
	advance(sim, 4.0)
	check(patient.hp == 85 and medic.medkits == 2, "completed job cannot replay its benefit or debit")

	for interrupt in ["provider_order", "patient_order", "provider_death", "patient_death", "empty_stock", "range", "floor"]:
		sim = fixture(); medic = sim.squads[2]; patient = sim.member_by_id("alpha_0")
		sim.issue_aid(["charlie"], patient.id); until_stage(sim, "treat"); advance(sim, 1.0)
		match interrupt:
			"provider_order": sim.issue(["charlie"], "move", Vector2(52, 44))
			"patient_order": sim.issue(["alpha"], "move", Vector2(52, 44))
			"provider_death": sim.member_by_id(medic.medical_job.provider_id).hp = 0
			"patient_death": patient.hp = 0
			"empty_stock": medic.medkits = 0
			"range": patient.pos += Vector2(6, 0)
			"floor": patient.elevation = 3.4; patient.floor = 1
		advance(sim, 4.0)
		check(not medic.has("medical_job") and not patient.has("medical_pose") and patient.hp == (0 if interrupt == "patient_death" else 35) and medic.medkits == (0 if interrupt == "empty_stock" else 3), "interruption clears actors without free healing: " + interrupt)

	sim = fixture(); medic = sim.squads[2]; patient = sim.member_by_id("alpha_0")
	sim.issue(["alpha"], "move", Vector2(52, 44)); sim.issue_aid(["charlie"], patient.id)
	check(until_stage(sim, "treat"), "medic updates route to catch a moving patient")
	var held = patient.pos; var escort_before = sim.squads[0].members[1].pos
	advance(sim, 1.0)
	check(patient.pos == held and sim.squads[0].members[1].pos.distance_to(escort_before) > 0.5 and sim.squads[0].order == "move", "cross-squad care holds only patient while the other riflemen continue escorting")
	finished(sim); advance(sim, 1.0)
	check(patient.pos.distance_to(held) > 0.5, "treated patient resumes the original route and rejoins the squad")

	for stage in ["approach", "treat", "recover"]:
		sim = fixture(); sim.issue_aid(["charlie"], "alpha_0")
		if stage != "approach": until_stage(sim, stage)
		var snapshot = sim.to_save(); var loaded = Sim.new()
		check(loaded.from_save(snapshot) and loaded.to_save() == snapshot, "save preserves exact medical state during " + stage)
		var zero = sim.to_save()
		for i in range(20): Medicine.tick(sim, sim.squads[2], 0.0)
		check(sim.to_save() == zero, "zero time cannot advance medical work during " + stage)
		advance(sim, 12.0); advance(loaded, 12.0)
		check(sim.to_save() == loaded.to_save() and loaded.squads[2].medkits == 2, "restored treatment matches uninterrupted simulation and charges once during " + stage)

	sim = fixture(); sim.issue_aid(["charlie"], "alpha_0")
	for fault in ["patient", "provider", "charge", "remaining", "order", "job_type"]:
		var invalid = sim.to_save(); before = sim.to_save()
		match fault:
			"patient": invalid.squads[2].medical_job.patient_id = "missing"
			"provider": invalid.squads[2].medical_job.provider_id = "alpha_0"
			"charge": invalid.squads[2].medical_job.charged = true
			"remaining": invalid.squads[2].medical_job.remaining = -1
			"order": invalid.squads[2].order = "move"
			"job_type": invalid.squads[2].medical_job = "corrupt"
		check(not sim.from_save(invalid) and sim.to_save() == before, "corrupt medical save is rejected atomically: " + fault)

	sim = Sim.new(); sim.issue_floor(["alpha"], "apartments", 1)
	for i in range(2000):
		sim.tick(0.05)
		if sim.squads[0].order == "hold": break
	patient = sim.squads[0].members[0]; patient.hp = 35
	check(patient.floor == 1 and sim.issue_aid(["charlie"], patient.id).ok, "medical order can target an actual upstairs soldier")
	var saw_stairs = false; var treated_on_stairs = false
	for i in range(1800):
		sim.tick(0.05)
		medic = sim.squads[2]
		if not medic.has("medical_job"): break
		var provider = sim.member_by_id(medic.medical_job.provider_id)
		saw_stairs = saw_stairs or sim._on_stairs(provider)
		treated_on_stairs = treated_on_stairs or (medic.medical_job.stage == "treat" and sim._on_stairs(provider))
	check(saw_stairs and not treated_on_stairs and patient.hp == 85 and medic.medkits == 2, "medic walks actual stairs and treats only after reaching the same floor")

	sim = fixture(); medic = sim.squads[2]
	sim.issue(["charlie"], "move", Vector2(36, 44))
	check(sim.issue_aid(["charlie"], "alpha_0", true).ok and medic.order == "move" and medic.queue[0].patient_id == "alpha_0", "queued medical order retains named patient without replacing current movement")
	var queued_save = sim.to_save(); var restored_queue = Sim.new()
	check(restored_queue.from_save(queued_save) and restored_queue.to_save() == queued_save, "queued care persists exact target through save/load")
	check(finished(sim) and sim.member_by_id("alpha_0").hp == 85 and medic.medkits == 2, "queued medical order starts after travel and completes once")
	sim = fixture(); medic = sim.squads[2]
	sim.issue(["charlie"], "move", Vector2(36, 44)); sim.issue_aid(["charlie"], "alpha_0", true)
	sim.member_by_id("alpha_0").hp = 100
	check(finished(sim) and medic.medkits == 3 and sim.command_receipts.charlie.get("interrupted", false), "queued medical order rechecks newly healthy patient instead of spending a kit")

	sim = fixture(); var old = sim.to_save(); old.squads[0].order = "heal"; old.squads[0].action_timer = 1.0
	check(sim.from_save(old), "legacy v0.8 in-progress self-heal remains loadable")
	advance(sim, 5.0)
	check(sim.squads[0].members[0].hp == 70 and sim.squads[0].medkits == 1, "legacy heal migrates to finite individual bandaging without duplicate benefit")
	print("Field medicine: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
