extends Node
## Uses native debug controls plus a private-runtime availability hook.
## Temporary plants never modify the save's permanent packet unlock records.

const FLAGS = {
	"sun": ["debugSunMax", "SunMaxCheckBox"],
	"cooldown": ["debugPacketColdDown", "PacketColdDownCheckBox"],
	"levels": ["debugOpenAllLevel", "OpenAllLevelCheckBox"],
	"cards": ["debugPacketOpenAll", "PacketOpenAllCheckBox"],
	"invincible": ["debugPlantInvincible", "PlantInvincibleCheckBox"],
}
var commands: Node
var saves: Node
var profile: Dictionary = {}
var applied_user := ""
var status: Label
var poll_time := 0.0
var review := false
var progression: Dictionary = {}
var progression_enabled := false
var progress_note: Label
var global: Node
var tower: Node
var cached_level := ""
var temporary_plants: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	review = args.has("--trainer-review")
	if review and not OS.get_user_data_dir().get_file().begins_with("PVZ034-Trainer-Review-"):
		push_error("Review requires an isolated save directory.")
		OS.kill(OS.get_process_id())
		return
	var index := args.find("--trainer-profile")
	if index >= 0 and index + 1 < args.size():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(args[index + 1]))
		if parsed is Dictionary:
			profile = parsed
	commands = get_tree().root.get_node_or_null("CommandManager")
	saves = get_tree().root.get_node_or_null("GameSaveManager")
	global = get_tree().root.get_node_or_null("Global")
	tower = get_tree().root.get_node_or_null("TowerDefenseManager")
	if not commands or not saves:
		push_error("PVZ 0.34 trainer: required game services missing")
		return
	var catalog_path: String = get_script().resource_path.get_base_dir().path_join("progression.json")
	var catalog = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
	if catalog is Dictionary:
		progression = catalog
	progression_enabled = bool(profile.get("progression", true)) and not progression.is_empty()
	if progression_enabled:
		profile["levels"] = true
		profile["cards"] = false
	# CommandManager._Ready skipped Init in the release build; wire its controls once.
	if not bool(commands.get("debug")):
		commands.set("debug", true)
		commands.process_mode = Node.PROCESS_MODE_ALWAYS
		commands.call("Init")
	var button = commands.get("_openButton")
	button.text = "辅助 · F6"
	button.show()
	for key in FLAGS:
		var checkbox = commands.find_child(FLAGS[key][1], true, false)
		if checkbox:
			checkbox.button_pressed = bool(profile.get(key, false))
			if key == "cards" and progression_enabled:
				checkbox.disabled = true
				checkbox.tooltip_text = "已启用按关卡提供植物。要开放所有卡牌，请退出游戏后在启动器切换。"
	_build_extra_tab()
	print("TRAINER_READY version=0.34 original_game_unchanged=true")
	if review:
		_review_checks.call_deferred()

func _selected_level() -> String:
	if not global or not tower or str(global.get("currentLevelChoose")) != "Adventure":
		return ""
	if str(global.get("enterLevelMode")) == "ModLevel":
		return ""
	var level = tower.get("currentLevelConfig")
	if not is_instance_valid(level):
		return ""
	return str(progression.get("aliases", {}).get(str(level.get("name")), ""))

# Called synchronously by the game's actual Unlock() method, including the
# virtualized bank and preset validation. This is not a visual hide/show filter.
func packet_unlock_override(key: String) -> int:
	if not progression_enabled or _current_user().is_empty():
		return -1
	var selected := _selected_level()
	if selected != cached_level:
		cached_level = selected
		temporary_plants.clear()
		for plant in progression.get("levels", {}).get(selected, {}).get("available", []):
			temporary_plants[str(plant)] = true
	if not selected.is_empty() and temporary_plants.has(key):
		return 1
	# Future ordinary plants and all challenge rewards use native earned-state
	# rules. Native unlock conditions read permanent save records directly.
	return -1

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6 and commands:
		var layer = commands.get("_guiLayer")
		commands.call("SetCommandLayerVisible", not layer.visible)
		get_viewport().set_input_as_handled()

func _build_extra_tab() -> void:
	var tabs := commands.get_node_or_null("GUILayer/CommandContainer/TabContainer")
	if not tabs:
		return
	var box := VBoxContainer.new()
	box.name = "更多辅助"
	box.add_theme_constant_override("separation", 12)
	tabs.add_child(box)
	var note := Label.new()
	note.text = "自动收集与难度会保存到当前玩家。\n启动器已先备份进度。困难选择从下次选关生效。\n关卡／卡牌的调试开放只对本次辅助运行生效。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	progress_note = Label.new()
	progress_note.text = "按关卡提供植物：已开启。\n进入冒险关卡时临时提供此前普通奖励；金卡、钻卡等照常获取。\n关闭此规则需退出游戏，在启动器取消勾选。" if progression_enabled else "按关卡提供植物：未开启。"
	progress_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(progress_note)
	for entry in [["解锁自动收集阳光与金币", _unlock_collection], ["下次选关：困难模式", _difficulty.bind("Difficult")], ["下次选关：正常模式", _difficulty.bind("Normal")]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 42
		button.pressed.connect(entry[1])
		box.add_child(button)
	status = Label.new()
	status.text = "进入或创建一个玩家存档后，可以使用这些功能。"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)

func _current_user() -> String:
	if not saves or not bool(saves.get("_saveLoaded")):
		return ""
	return str(saves.call("GetUserCurrent"))

func _process(delta: float) -> void:
	poll_time += delta
	if poll_time < 0.3:
		return
	poll_time = 0.0
	var user := _current_user()
	if user.is_empty() or user == applied_user:
		return
	applied_user = user
	if bool(profile.get("collect", false)):
		_unlock_collection()
	if bool(profile.get("hard", false)):
		_difficulty("Difficult")

func _unlock_collection() -> void:
	if _current_user().is_empty():
		if status: status.text = "请先选择或创建玩家。"
		return
	for key in ["SunCollect", "CoinCollect"]:
		var current := int(saves.call("GetFeatureValue", key))
		if current < 1:
			saves.call("SetFeatureValue", key, 1)
	saves.call("Save")
	if status: status.text = "自动收集已解锁；由游戏原有机制收取阳光与金币。"

func _difficulty(value: String) -> void:
	if _current_user().is_empty():
		if status: status.text = "请先选择或创建玩家。"
		return
	saves.call("SetKeyValue", "CurrentDifficult", value)
	saves.call("Save")
	if status: status.text = "已设置下次选关难度。请返回主菜单，再进入选关；当前这一局保持原难度。"

func _review_checks() -> void:
	await get_tree().create_timer(4.0).timeout
	saves.call("EnsureLoaded")
	var config = saves.get("config")
	var test_user := "TrainerReview" + str(Time.get_ticks_msec())
	config.call("InitUser", test_user)
	config.set("userCurrent", test_user)
	var users = config.get("userList")
	if not users.has(test_user):
		users.append(test_user)
	for key in FLAGS:
		var checkbox = commands.find_child(FLAGS[key][1], true, false)
		if not checkbox:
			push_error("REVIEW_FAIL missing checkbox " + key)
			return
		checkbox.button_pressed = true
		if not bool(commands.get(FLAGS[key][0])):
			push_error("REVIEW_FAIL enable " + key)
			return
		checkbox.button_pressed = false
		if bool(commands.get(FLAGS[key][0])):
			push_error("REVIEW_FAIL disable " + key)
			return
	_unlock_collection()
	if int(saves.call("GetFeatureValue", "SunCollect")) < 1 or int(saves.call("GetFeatureValue", "CoinCollect")) < 1:
		push_error("REVIEW_FAIL collection")
		return
	_difficulty("Difficult")
	if str(saves.call("GetKeyValue", "CurrentDifficult")) != "Difficult":
		push_error("REVIEW_FAIL difficulty")
		return
	commands.call("SetCommandLayerVisible", true)
	if not commands.get("_guiLayer").visible:
		push_error("REVIEW_FAIL panel")
		return
	commands.call("SetCommandLayerVisible", false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F6
	key.pressed = true
	_unhandled_key_input(key)
	if not commands.get("_guiLayer").visible:
		push_error("REVIEW_FAIL F6")
		return
	_unhandled_key_input(key)
	if commands.get("_guiLayer").visible:
		push_error("REVIEW_FAIL F6 close")
		return
	var reviewer = load(get_script().resource_path.get_base_dir().path_join("review.gd")).new()
	if not await reviewer.run(self):
		get_tree().quit(2)
		return
	print("TRAINER_REVIEW_PASS flags_roundtrip=5 collection=2 difficulty=Difficult panel=true F6=true user=" + OS.get_user_data_dir())
	# Let the game finish pending startup jobs before requesting a normal exit.
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()
