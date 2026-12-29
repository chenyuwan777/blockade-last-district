extends RefCounted
var passed := true

func check(value: bool, label: String) -> void:
	if not value:
		passed = false
		push_error("PROGRESSION_REVIEW_FAIL " + label)

func sorted_strings(values) -> Array:
	var result: Array = []
	for value in values:
		if not result.has(str(value)): result.append(str(value))
	result.sort()
	return result

func run(t: Node) -> bool:
	check(OS.get_user_data_dir().get_file().begins_with("PVZ034-Trainer-Review-"), "isolated saves")
	if not passed: return false
	var rm = t.get_tree().root.get_node("ResourceManager")
	rm.call("BeginLoad")
	for attempt in range(400):
		if bool(rm.get("AreFullGameplayResourcesReady")): break
		await t.get_tree().create_timer(0.1).timeout
	check(bool(rm.get("AreFullGameplayResourcesReady")), "full native resources ready")
	if not passed: return false
	var bank = t.tower.get_script().call("GetPacketBankData", "GeneralPlant")
	check(is_instance_valid(bank), "native bank service accessible")
	if not passed: return false
	var original_level = t.tower.get("currentLevelConfig")
	var original_mode = t.global.get("currentLevelChoose")
	t.global.set("currentLevelChoose", "Adventure")
	t.progression_enabled = false
	# Normalize default records with the native implementation before comparing.
	var baseline := sorted_strings(bank.call("GetUnlockPacket"))
	print("REVIEW_BASELINE ", baseline, " bank=", bank)
	var before = t.saves.call("GetTowerDefensePacketDictionary").duplicate(true)
	t.progression_enabled = true
	var checked_levels := 0
	for key in t.progression["levels"]:
		for difficulty in t.progression["level_paths"][key]:
			var level = load(t.progression["level_paths"][key][difficulty])
			t.tower.set("currentLevelConfig", level)
			check(t._selected_level() == key, "loaded identity " + key + "/" + difficulty)
			var expected := baseline.duplicate()
			expected.append_array(t.progression["levels"][key]["available"])
			var actual := sorted_strings(bank.call("GetUnlockPacket"))
			if checked_levels < 4: print("REVIEW_BANK ",key," actual=",actual," expected=",sorted_strings(expected)," direct=",t.packet_unlock_override("PlantFirenut"))
			check(actual == sorted_strings(expected), "native bank " + key + "/" + difficulty)
			checked_levels += 1
		if checked_levels % 30 == 0:
			await t.get_tree().process_frame
	check(before == t.saves.call("GetTowerDefensePacketDictionary"), "no temporary unlocks persisted")
	# Return from a late level to the beginning: no accumulated temporary cards.
	t.tower.set("currentLevelConfig", load(t.progression["level_paths"]["Level1_1"]["Normal"]))
	check(sorted_strings(bank.call("GetUnlockPacket")) == baseline, "return to first level")
	# Real ownership remains usable, including a future ordinary card and a gold card.
	var gold_key: String = ""
	for candidate in t.progression["excluded_challenge"]:
		if t.progression["packet_paths"].has(candidate) and not baseline.has(candidate):
			gold_key = candidate
			break
	check(not gold_key.is_empty(), "challenge fixture exists")
	var earned_keys: Array = ["PlantSnowShroom", gold_key]
	var saved_values: Dictionary = {}
	for key in earned_keys:
		var value = t.saves.call("GetTowerDefensePacketValue", key).duplicate(true)
		saved_values[key] = value.duplicate(true)
		value["Unlock"] = true
		t.saves.call("SetTowerDefensePacketValue", key, value)
		check(sorted_strings(bank.call("GetUnlockPacket")).has(key), "earned preserved " + key)
	for key in saved_values:
		t.saves.call("SetTowerDefensePacketValue", key, saved_values[key])
	# Disabling the rule delegates back to the exact native bank.
	t.tower.set("currentLevelConfig", load(t.progression["level_paths"]["Level10_20"]["Normal"]))
	t.progression_enabled = false
	check(sorted_strings(bank.call("GetUnlockPacket")) == baseline, "disable restores native rule")
	t.progression_enabled = true
	# Non-adventure modes must not borrow a stale adventure pool.
	t.global.set("currentLevelChoose", "Challenge")
	check(sorted_strings(bank.call("GetUnlockPacket")) == baseline, "challenge mode untouched")
	t.global.set("currentLevelChoose", original_mode)
	t.tower.set("currentLevelConfig", original_level)
	check(before == t.saves.call("GetTowerDefensePacketDictionary"), "earned fixtures restored")
	if passed:
		print("PROGRESSION_REVIEW_PASS native_banks=", checked_levels, " returned_early=true earned_rewards=true save_unchanged=true")
	return passed
