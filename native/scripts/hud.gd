extends CanvasLayer
class_name SiegeHUD

const CommandButton=preload("res://scripts/command_button.gd")
const BuildingPlan = preload("res://scripts/building_plan.gd")
const City = preload("res://scripts/world_data.gd")

# Persistent controls; the battlefield stays visible until the player asks for details.
const WHITE = Color("e5e2d8")
const MUTED = Color("9caaa9")
const AMBER = Color("d9b678")
const GREEN = Color("93af8e")
const RED = Color("ce8572")
const PANEL = Color(0.075, 0.09, 0.095, 0.94)
const EDGE = Color("3b4445")
var simulation
var controller
var modal_open = false
var ui_root: Control
var top_bar: PanelContainer
var task_panel: PanelContainer
var task_toggle: Button
var task_column: VBoxContainer
var log_panel: Control
var bottom_bar: PanelContainer
var command_row: GridContainer
var command_panel: PanelContainer
var command_title: Label
var radio_panel: PanelContainer
var radio_text: Label
var squad_row: HBoxContainer
var squad_cards = {}
var command_buttons = {}
var selection_panel: PanelContainer
var selection_reopen: Button
var selected_title: Label
var selected_subtitle: Label
var selected_stats: Label
var selected_description: Label
var building_group: VBoxContainer
var personnel_group: VBoxContainer
var building_plan
var building_primary: Button
var profile_back: Button
var _primary_kind = "garrison"
var _secondary_kind = "garrison"
var floor_row: HBoxContainer
var floor_buttons = []
var floor_order: Button
var interior_button: Button
var selection_actions = {}
var member_title: Label
var member_list: VBoxContainer
var member_widgets = {}
var resource_labels = {}
var phase_label: Label
var clock_label: Label
var pause_button: Button
var camera_button: Button
var speed_buttons = {}
var start_button: Button
var mission_detail: Label
var evacuation_label: Label
var mission_bar: ProgressBar
var help_overlay: ColorRect
var result_overlay: ColorRect
var result_title: Label
var result_summary: Label
var result_stats: Label
var notice_panel: PanelContainer
var notice_label: Label
var details_button: Button
var _theme: Theme
var _notice_remaining = 0.0
var _tasks_open = false
var _details_open = false
var _selection_collapsed = false
var _last_selection = ""
var _last_members = ""
var _last_phase = ""
var _last_radio = ""
var _help_was_paused = true
var _selection_height = 320.0

func setup(sim, game_controller):
	simulation = sim
	controller = game_controller
	layer = 20
	_build_ui()
	refresh()

func _value(source, key, fallback = null):
	if source is Dictionary: return source.get(key, fallback)
	if source is Object and is_instance_valid(source):
		var value = source.get(key)
		return fallback if value == null else value
	return fallback

func _call(method: String, args = []):
	if is_instance_valid(controller) and controller.has_method(method):
		return controller.callv(method, args)
	return null

func _items(key):
	return _value(simulation, key, [])

func _ids():
	return _value(controller, "selected_ids", [])

func _find(rows, id):
	for row in rows:
		if row.get("id", "") == id: return row
	return {}

func _style(fill = PANEL, border = Color.TRANSPARENT, padding = 8):
	var box = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(0 if border == Color.TRANSPARENT else 1)
	box.set_corner_radius_all(2)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box

func _make_theme():
	var theme = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "Arial"])
	theme.default_font = font
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", WHITE)
	theme.set_color("font_color", "Button", WHITE)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", AMBER)
	theme.set_color("font_disabled_color", "Button", Color("626d6d"))
	theme.set_stylebox("normal", "Button", _style(Color("252d2f"), Color.TRANSPARENT, 6))
	theme.set_stylebox("hover", "Button", _style(Color("384145"), Color.TRANSPARENT, 6))
	theme.set_stylebox("pressed", "Button", _style(Color("454539"), AMBER, 6))
	theme.set_stylebox("focus", "Button", _style(Color.TRANSPARENT, AMBER, 6))
	theme.set_stylebox("disabled", "Button", _style(Color("1e2527"), Color.TRANSPARENT, 6))
	theme.set_stylebox("panel", "PanelContainer", _style())
	theme.set_constant("separation", "VBoxContainer", 7)
	theme.set_constant("separation", "HBoxContainer", 6)
	theme.set_stylebox("background", "ProgressBar", _style(Color("394143"), Color.TRANSPARENT, 0))
	theme.set_stylebox("fill", "ProgressBar", _style(GREEN, Color.TRANSPARENT, 0))
	return theme

func _label(text, size = 14, color = WHITE, wrap = false):
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _button(text, callback, hint = ""):
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 30
	button.tooltip_text = hint
	button.pressed.connect(callback)
	return button

func _bar(color, height = 3):
	var bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", _style(color, Color.TRANSPARENT, 0))
	return bar

func _spacer():
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer

func _build_ui():
	_theme = _make_theme()
	ui_root = Control.new()
	ui_root.name = "TacticalHUD"
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = _theme
	add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top()
	_build_tasks()
	_build_bottom()
	_build_selection()
	_build_radio()
	_build_notice()
	_build_help()
	_build_results()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _build_top():
	top_bar = PanelContainer.new()
	ui_root.add_child(top_bar)
	top_bar.add_theme_stylebox_override("panel", _style(Color(0.055, 0.065, 0.07, 0.96), Color.TRANSPARENT, 9))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	top_bar.add_child(row)
	row.add_child(_label("河港 · 第七区", 17))
	phase_label = _label("部署阶段", 12, MUTED)
	row.add_child(phase_label)
	camera_button = _button("战术视角", func(): _call("toggle_camera_mode"); refresh(), "Tab 切换视角 · C 跟随所选队员")
	camera_button.add_theme_font_size_override("font_size", 12)
	row.add_child(camera_button)
	row.add_child(_spacer())
	for key in ["ammo", "medicine", "parts", "power"]:
		var label = _label("", 13, MUTED)
		row.add_child(label)
		resource_labels[key] = label
	clock_label = _label("00:00", 17, WHITE)
	row.add_child(clock_label)
	pause_button = _button("暂停", func(): _call("toggle_pause"), "空格：暂停时可以下达命令")
	row.add_child(pause_button)
	for speed in [1.0, 2.0]:
		var button = _button("%d×" % int(speed), func(): _call("set_speed", [speed]); refresh())
		row.add_child(button)
		speed_buttons[speed] = button
	var menu = MenuButton.new()
	menu.focus_mode = Control.FOCUS_NONE
	menu.text = "菜单"
	menu.tooltip_text = "保存、读取与操作说明"
	row.add_child(menu)
	var popup = menu.get_popup()
	popup.about_to_popup.connect(func(): modal_open = true)
	popup.popup_hide.connect(func(): modal_open = help_overlay.visible or result_overlay.visible)
	popup.add_item("保存进度    F5", 0)
	popup.add_item("读取进度    F9", 1)
	popup.add_separator()
	popup.add_item("操作说明    F1", 2)
	popup.id_pressed.connect(func(id):
		if id == 2: show_help()
		else: _call("save_game" if id == 0 else "load_game")
	)

func _build_tasks():
	task_toggle = _button("行动目标", func(): _tasks_open = not _tasks_open; task_panel.visible = _tasks_open)
	ui_root.add_child(task_toggle)
	task_toggle.add_theme_stylebox_override("normal", _style(Color(0.07, 0.085, 0.09, 0.84), Color.TRANSPARENT, 7))
	start_button = _button("开始行动", _mission_button)
	start_button.add_theme_color_override("font_color", AMBER)
	ui_root.add_child(start_button)
	task_panel = PanelContainer.new()
	ui_root.add_child(task_panel)
	task_column = VBoxContainer.new()
	task_panel.add_child(task_column)
	task_column.add_child(_label("撤离行动", 17))
	mission_detail = _label("", 14, MUTED, true)
	task_column.add_child(mission_detail)
	evacuation_label = _label("", 14, AMBER, true)
	task_column.add_child(evacuation_label)
	mission_bar = _bar(AMBER)
	task_column.add_child(mission_bar)
	task_panel.hide()
	# Kept as a hidden compatibility handle; radio updates use transient notices.
	log_panel = Control.new()
	ui_root.add_child(log_panel)
	log_panel.hide()

func _build_bottom():
	bottom_bar = PanelContainer.new()
	ui_root.add_child(bottom_bar)
	bottom_bar.add_theme_stylebox_override("panel", _style(PANEL, Color.TRANSPARENT, 7))
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	bottom_bar.add_child(column)
	command_panel=PanelContainer.new()
	ui_root.add_child(command_panel)
	var action_column=VBoxContainer.new()
	command_panel.add_child(action_column)
	var heading=HBoxContainer.new()
	action_column.add_child(heading)
	command_title=_label("小队行动",12,MUTED)
	command_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(command_title)
	details_button=_button("人员",func():_details_open=not _details_open;_selection_collapsed=false;refresh())
	_compact_control(details_button)
	heading.add_child(details_button)
	command_row=GridContainer.new()
	command_row.columns=3
	command_row.add_theme_constant_override("h_separation",3)
	command_row.add_theme_constant_override("v_separation",3)
	action_column.add_child(command_row)
	for d in [["move","移动","M",true],["attack_move","推进","X",true],["garrison","驻窗","G",true],["hold","固守","",false],["retreat","撤离","R",false],["heal","救治","H",false],["resupply","补弹","B",false],["repair","修理","",true],["grenade","手雷","",true]]:
		var button=CommandButton.new()
		button.configure(d[0],d[1],d[2])
		button.pressed.connect(_command_action.bind(d[0],d[3]))
		command_row.add_child(button)
		command_buttons[d[0]]=button
	squad_row = HBoxContainer.new()
	squad_row.add_theme_constant_override("separation", 5)
	column.add_child(squad_row)
	for index in range(_items("squads").size()):
		var squad = _items("squads")[index]
		var id = squad.id
		var button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 58)
		button.tooltip_text = "%d 选队 · 双击定位 · Shift 多选" % (index + 1)
		button.pressed.connect(func(): _call("select_squad", [id, Input.is_key_pressed(KEY_SHIFT)]); refresh())
		button.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click: _call("focus_squad", [id])
		)
		squad_row.add_child(button)
		var box = VBoxContainer.new()
		button.add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 8
		box.offset_right = -8
		box.offset_top = 5
		box.offset_bottom = -5
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		var title = _label("", 14)
		box.add_child(title)
		var state = _label("", 11, MUTED)
		state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(state)
		var health = _bar(GREEN, 2)
		box.add_child(health)
		squad_cards[id] = {"button":button, "title":title, "state":state, "hp":health, "index":index}

func _build_selection():
	selection_panel = PanelContainer.new()
	ui_root.add_child(selection_panel)
	# Wrapped labels settle after container sorting; shrink again when their
	# minimum drops so the first selection cannot retain a stale tall panel.
	selection_panel.minimum_size_changed.connect(_fit_selection_panel, CONNECT_DEFERRED)
	selection_panel.add_theme_stylebox_override("panel", _style(PANEL, Color.TRANSPARENT, 10))
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	selection_panel.add_child(column)
	var header = HBoxContainer.new()
	column.add_child(header)
	profile_back = _button("‹",func(): _details_open = false; refresh(),"返回楼层平面图")
	_compact_control(profile_back)
	header.add_child(profile_back)
	selected_title = _label("",16)
	selected_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selected_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(selected_title)
	interior_button = _button("外观",func(): _call("toggle_interior"); refresh(),"切换楼层剖面 / 建筑外观")
	_compact_control(interior_button)
	header.add_child(interior_button)
	var close = _button("×",func(): _selection_collapsed = true; refresh(),"收起楼内指挥")
	_compact_control(close)
	header.add_child(close)
	building_group = VBoxContainer.new()
	building_group.add_theme_constant_override("separation",6)
	building_group.hide()
	column.add_child(building_group)
	floor_row = HBoxContainer.new()
	building_group.add_child(floor_row)
	for level in range(5):
		var button = _button("%dF·0" % (level+1),_inspect_floor.bind(level),"楼层 · 当前人数；点击只查看，不移动士兵")
		_compact_control(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		floor_row.add_child(button)
		floor_buttons.append(button)
	building_plan = BuildingPlan.new()
	building_plan.name = "LiveBuildingPlan"
	building_plan.setup(controller)
	building_group.add_child(building_plan)
	selected_subtitle = _label("",11,MUTED)
	building_group.add_child(selected_subtitle)
	var actions = HBoxContainer.new()
	building_group.add_child(actions)
	building_primary = _button("进入搜救",_building_action.bind(true))
	building_primary.add_theme_font_size_override("font_size",12)
	building_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(building_primary)
	floor_order = _button("驻窗 1F",_building_action.bind(false))
	floor_order.add_theme_font_size_override("font_size",12)
	floor_order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(floor_order)
	selected_description = _label("",11,MUTED,true)
	building_group.add_child(selected_description)
	personnel_group = VBoxContainer.new()
	personnel_group.size_flags_vertical = Control.SIZE_EXPAND_FILL
	personnel_group.hide()
	column.add_child(personnel_group)
	selected_stats = _label("",12,MUTED,true)
	personnel_group.add_child(selected_stats)
	member_title = _label("",12,AMBER)
	personnel_group.add_child(member_title)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	personnel_group.add_child(scroll)
	member_list = VBoxContainer.new()
	member_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_list.add_theme_constant_override("separation",12)
	scroll.add_child(member_list)
	selection_reopen = _button("楼内 ‹",func(): _selection_collapsed = false; refresh())
	ui_root.add_child(selection_reopen)
	selection_panel.hide()
	selection_reopen.hide()

func _compact_control(button: Button):
	button.add_theme_font_size_override("font_size",11)
	button.custom_minimum_size.y = 25
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style = _theme.get_stylebox(state,"Button").duplicate()
		style.content_margin_left = 5
		style.content_margin_right = 5
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		button.add_theme_stylebox_override(state,style)

func _build_notice():
	notice_panel = PanelContainer.new()
	ui_root.add_child(notice_panel)
	var style = _style(Color(0.08, 0.095, 0.1, 0.88), Color.TRANSPARENT, 8)
	style.border_width_left = 2
	style.border_color = AMBER
	notice_panel.add_theme_stylebox_override("panel", style)
	notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_label = _label("", 13, WHITE, true)
	notice_label.max_lines_visible = 2
	notice_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notice_panel.add_child(notice_label)
	notice_panel.hide()

func _layout():
	if not is_instance_valid(ui_root): return
	var size = get_viewport().get_visible_rect().size
	phase_label.visible = size.x >= 1180
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(size.x, 52)
	task_toggle.position = Vector2(16, 64)
	task_toggle.size = Vector2(342, 32)
	start_button.position = Vector2(366, 64)
	start_button.size = Vector2(106, 32)
	task_panel.position = Vector2(16, 102)
	task_panel.size = Vector2(342, 176)
	var bottom_height = 72
	bottom_bar.position = Vector2(192, size.y - bottom_height - 14)
	bottom_bar.size = Vector2(minf(720,size.x-430), bottom_height)
	command_panel.position=Vector2(size.x-216,size.y-212)
	command_panel.size=Vector2(200,198)
	radio_panel.position=Vector2(192,size.y-150)
	radio_panel.size=Vector2(minf(620,size.x-440),48)
	selection_panel.position = Vector2(size.x - 236, 64)
	_fit_selection_panel()
	selection_reopen.position = Vector2(size.x - 88, 64)
	selection_reopen.size = Vector2(72, 30)
	notice_panel.position = Vector2(192, size.y - 214)
	notice_panel.size = Vector2(minf(530, size.x - 500), 46)

func _fit_selection_panel():
	if not is_instance_valid(selection_panel) or not is_instance_valid(building_group): return
	var height = 0.0 if building_group.visible else minf(_selection_height, get_viewport().get_visible_rect().size.y - 200)
	selection_panel.size = Vector2(220, height)

func _process(delta):
	if _notice_remaining > 0:
		_notice_remaining -= delta
		if _notice_remaining <= 0: notice_panel.hide()

func refresh():
	if not is_instance_valid(ui_root): return
	var phase = _value(simulation, "phase", "preparation")
	var elapsed = float(_value(simulation, "time", 0))
	var paused = _value(simulation, "paused", false)
	clock_label.text = "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	phase_label.text = "已暂停" if paused else {"preparation":"部署阶段", "combat":"第 %d 波" % int(_value(simulation,"wave",0)), "victory":"撤离完成", "defeat":"行动结束"}.get(phase, "")
	phase_label.add_theme_color_override("font_color", AMBER if paused else MUTED)
	pause_button.text = "继续" if paused else "暂停"
	pause_button.disabled = phase not in ["preparation", "combat"]
	camera_button.text = "近景跟随" if _value(controller,"camera_mode","tactical") == "close" else "战术视角"
	for speed in speed_buttons:
		speed_buttons[speed].add_theme_color_override("font_color", AMBER if is_equal_approx(speed,float(_value(controller,"speed",1))) else MUTED)
	var resources = _value(simulation, "resources", {})
	resource_labels.ammo.text = "弹药 %d" % resources.get("ammo",0)
	resource_labels.medicine.text = "医疗 %d" % resources.get("medicine",0)
	resource_labels.parts.text = "零件 %d" % resources.get("parts",0)
	resource_labels.power.text = "已供电" if resources.get("power",false) else "电力中断"
	resource_labels.power.add_theme_color_override("font_color", GREEN if resources.get("power",false) else MUTED)
	var mission = _value(simulation, "mission", {})
	var remaining = maxi(0, int(ceil(float(mission.get("evac_time",480))-elapsed)))
	task_toggle.text = "%s 救援 %d/%d　·　撤离 %02d:%02d" % ["▾" if _tasks_open else "▸", mission.get("rescued",0),mission.get("target",12),remaining/60,remaining%60]
	mission_detail.text = "驻防公寓救援居民，修复变电站。\n8 分钟后在中央路口接应撤离车队。\n\n至少 4 名队员抵达；不足 4 人时，全体幸存者到达。"
	evacuation_label.text = "撤离窗口剩余 %d 秒" % maxi(0,int(ceil(float(mission.get("evac_time",480))+60-elapsed))) if mission.get("evac_ready",false) else "街道获救 %d 人；楼内队员撤离需预留下楼时间。" % mission.get("street_rescued",0)
	mission_bar.max_value = 1
	mission_bar.value = mission.get("progress",0)
	start_button.visible = phase != "combat"
	start_button.text = "重新部署" if phase in ["victory","defeat"] else "开始行动"
	var radio=_value(simulation,"radio",{})
	radio_panel.visible=not radio.is_empty() and radio.get("life",0)>0
	if radio_panel.visible:radio_text.text="%s / %s   “%s”"%[radio.get("callsign",""),radio.get("name",""),radio.get("text","")]
	_refresh_squads()
	_refresh_selection()
	_refresh_commands(phase)
	var logs = _value(simulation,"log",[])
	if not logs.is_empty():
		var recent = str(logs[0])
		if recent != _last_radio:
			if _last_radio != "" and _notice_remaining <= 0: show_notice(recent, 4)
			_last_radio = recent
	if phase != _last_phase:
		_last_phase = phase
		if phase in ["victory","defeat"]: _show_results(phase)
		else:
			result_overlay.hide()
			modal_open = help_overlay.visible
	_layout()

func _refresh_squads():
	var ids = _ids()
	for squad in _items("squads"):
		var card = squad_cards[squad.id]
		var count = 0
		var veterans = 0
		for member in squad.members:
			if member.hp > 0:
				count += 1
				if _progress_value(member,"rank") >= 2: veterans += 1
		card.title.text = "%d  %s　%d人" % [card.index+1, _role(squad.role), count]
		if veterans > 0: card.title.text += " · 老兵%d" % veterans
		card.state.text = "%s · %d 发" % [str(squad.get("status","待命")), squad.get("ammo",0)]
		if not squad.get("queue",[]).is_empty():card.state.text+=" · 后续%d项"%squad.queue.size()
		card.hp.max_value = maxf(1,squad.get("max_hp",1))
		card.hp.value = squad.get("hp",0)
		var style = _style(Color("3d3e32") if ids.has(squad.id) else Color("222b2d"), Color.TRANSPARENT, 5)
		if ids.has(squad.id):
			style.border_width_left = 2
			style.border_color = AMBER
		card.button.add_theme_stylebox_override("normal",style)
		card.button.modulate = Color.WHITE if count > 0 else Color("777777")

func _refresh_commands(phase):
	var active = not _ids().is_empty() and phase in ["preparation","combat"]
	command_row.visible = active
	command_panel.visible = active
	command_title.text="%d 队联合行动"%_ids().size() if _ids().size()>1 else "小队行动"
	var mode = _value(controller,"command_mode","")
	for kind in command_buttons:
		command_buttons[kind].disabled = not active
		command_buttons[kind].add_theme_color_override("font_color",AMBER if mode == kind else WHITE)
	details_button.add_theme_color_override("font_color",AMBER if _details_open else MUTED)

func _refresh_selection():
	var ids = _ids()
	var bid = str(_value(controller,"selected_building",""))
	var signature = ",".join(ids) + ":" + bid
	if signature != _last_selection:
		_last_selection = signature
		_selection_collapsed = false
		_details_open = false
	if ids.is_empty(): _details_open = false
	var wants_panel = bid != "" or (_details_open and not ids.is_empty())
	selection_panel.visible = wants_panel and not _selection_collapsed
	selection_reopen.visible = wants_panel and _selection_collapsed
	if not wants_panel: return
	var building = _find(_items("buildings"),bid)
	var show_building = not building.is_empty() and not _details_open
	building_group.visible = show_building
	personnel_group.visible = not show_building
	interior_button.visible = show_building
	profile_back.visible = _details_open and not building.is_empty()
	_selection_height = 340 if show_building else 360
	if show_building:
		var floor_index = clampi(int(_value(controller,"inspection_floor",0)),0,int(building.floors)-1)
		selected_title.text = building.name
		selected_title.tooltip_text = building.name
		building_plan.controller = controller
		building_plan.set_floor(building,floor_index)
		var counts = [0,0,0,0,0]
		for squad in _items("squads"):
			for member in squad.members:
				if member.hp > 0 and member.get("building_id","") == bid:
					counts[clampi(int(member.get("floor",0)),0,4)] += 1
		for i in range(floor_buttons.size()):
			floor_buttons[i].visible = i < building.floors
			floor_buttons[i].text = "%dF·%d" % [i+1,counts[i]]
			if i < building.floors:
				floor_buttons[i].tooltip_text = "%dF · %s · 当前 %d 人\n点击只查看，不移动士兵" % [i+1,City.floor_layout(building,i).get("floor_name","楼层"),counts[i]]
			floor_buttons[i].add_theme_color_override("font_color",AMBER if i == floor_index else MUTED)
		var threats = building_plan.floor_enemies().size()
		selected_subtitle.text = "%dF · %d人 · 窗位%d/%d%s" % [floor_index+1,counts[floor_index],building_plan.occupied_windows(),building.slots.size()," · 敌%d" % threats if threats > 0 else ""]
		selected_subtitle.add_theme_color_override("font_color",RED if threats > 0 else MUTED)
		interior_button.text = "外观" if _value(controller,"inspect_interior",false) else "剖面"
		_refresh_building_actions(building,floor_index)
		return
	var rows = []
	var selected = _find(_items("squads"),ids[0]) if not ids.is_empty() else {}
	if selected.is_empty(): return
	selected_title.text = _role(selected.role) if ids.size() == 1 else "%d 支小队" % ids.size()
	selected_stats.text = "医疗包 %d · 手雷 %d" % [selected.get("medkits",0),selected.get("grenades",0)]
	for squad in _items("squads"):
		if ids.has(squad.id):
			for member in squad.members: rows.append({"member":member,"squad":_role(squad.role)})
	member_title.text = "人员 · %d 人" % rows.size()
	_refresh_members(rows)

func _refresh_building_actions(building: Dictionary, floor_index: int):
	var kind = building.get("type","")
	var allowed = _value(simulation,"phase","") in ["preparation","combat"] and not _ids().is_empty()
	_primary_kind = "garrison"
	_secondary_kind = "garrison"
	building_primary.text = "进入搜救"
	floor_order.text = "驻窗 %dF" % (floor_index+1)
	selected_description.text = "点图中队员选队，点空地指定站位。"
	match kind:
		"warehouse":
			building_primary.text = "补弹"
			_primary_kind = "resupply"
		"clinic":
			building_primary.text = "医疗补给"
			floor_order.text = "救治"
			_primary_kind = "resupply"
			_secondary_kind = "heal"
		"power":
			building_primary.text = "恢复供电"
			floor_order.text = "修理"
			_primary_kind = "repair"
			_secondary_kind = "repair"
		"police":
			building_primary.text = "补弹"
			_primary_kind = "resupply"
			floor_order.text = "驻防 %dF" % (floor_index+1)
		"market": building_primary.text = "控制物资"
		"laundry": building_primary.text = "检查布草间"
	building_primary.disabled = not allowed
	floor_order.disabled = not allowed
	building_primary.tooltip_text = "所选小队进入当前层驻守，行动开始后解救居民。" if kind == "apartments" else "所选小队执行此建筑提供的任务。"
	floor_order.tooltip_text = "小队经入口和楼梯前往当前层的窗位。" if _secondary_kind == "garrison" else "消耗随身医疗包救治所选小队。" if _secondary_kind == "heal" else "修复建筑及入口，需要零件。"
	if _primary_kind == "resupply" and not building.get("secured",false):
		building_primary.disabled = true
		building_primary.tooltip_text = "先派小队进入并控制此建筑。"
	if kind == "apartments":
		selected_description.text = "居民 %d 人%s" % [building.get("civilians",0),"已获救" if building.get("rescued",false) else "待救援"]
		building_primary.disabled = not allowed or building.get("rescued",false)
	elif kind == "market" and building.get("secured",false) and int(building.get("supply",0)) == 0:
		building_primary.disabled = true
		building_primary.tooltip_text = "物资已转入城区库存。"
	elif kind == "power":
		var powered = bool(_value(simulation,"resources",{}).get("power",false))
		building_primary.disabled = not allowed or powered
		building_primary.tooltip_text = "消耗零件恢复供电，工程组效率更高。" if not powered else "供电已恢复。"
		floor_order.disabled = not allowed or (building.hp >= building.max_hp and building.get("door_hp",0) >= building.get("door_max_hp",0))
		selected_description.text = "供电在线" if powered else "变电站离线 · 需要工程维修"
	elif kind == "clinic":
		var has_wounded = false
		for squad in _items("squads"):
			if squad.id in _ids() and squad.get("medkits",0) > 0:
				for member in squad.members:
					if member.hp > 0 and member.hp < member.max_hp: has_wounded = true
		floor_order.disabled = not allowed or not has_wounded
		selected_description.text = "补给须先控制医疗站；救治消耗随身药包。"

func _building_action(primary: bool):
	var kind = _primary_kind if primary else _secondary_kind
	if kind == "garrison": _garrison_floor()
	else: _command_action(kind,false)

func _refresh_members(rows):
	var keys = []
	for row in rows: keys.append(row.member.id)
	var signature = ",".join(keys)
	if signature != _last_members or member_list.get_child_count() == 0:
		_last_members = signature
		for child in member_list.get_children():
			member_list.remove_child(child)
			child.queue_free()
		member_widgets.clear()
		for i in range(rows.size()):
			var column = VBoxContainer.new()
			column.add_theme_constant_override("separation",3)
			member_list.add_child(column)
			var heading = HBoxContainer.new()
			column.add_child(heading)
			var title = _label("",13)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			heading.add_child(title)
			var health = _label("",11)
			heading.add_child(health)
			var detail = _label("",12,MUTED,true)
			var career = _label("",11,MUTED,true)
			column.add_child(detail)
			column.add_child(career)
			member_widgets[i] = {"title":title,"health":health,"detail":detail,"career":career,"row":column}
	for i in range(rows.size()):
		var m = rows[i].member
		var widget = member_widgets[i]
		var location = "%dF" % (int(m.get("floor",0))+1) if m.get("building_id","") != "" else "街道"
		widget.title.text = "%s · %s" % [m.get("name","队员"),location]
		var health = float(m.hp)/maxf(1,float(m.max_hp))
		widget.health.text = "× 阵亡" if m.hp <= 0 else "● 健康" if health >= 0.99 else "● 轻伤" if health >= 0.65 else "● 重伤" if health >= 0.35 else "● 危急"
		widget.health.add_theme_color_override("font_color",GREEN if health >= 0.99 else AMBER if health >= 0.65 else RED)
		widget.detail.text = "弹匣 %d/%d · %s" % [m.get("ammo",0),m.get("max_ammo",0),m.get("task","待命")]
		widget.row.tooltip_text = "%s\n生命 %d/%d · 弹匣 %d/%d · 备弹 %d" % [m.get("name","队员"),m.hp,m.max_hp,m.get("ammo",0),m.get("max_ammo",0),m.get("reserve",0)]
		var rank = clampi(_progress_value(m,"rank"),0,3)
		var rank_name = m.get("rank_name","")
		if not rank_name is String or rank_name.is_empty(): rank_name = ["新兵","熟练","老兵","精英"][rank]
		widget.career.text = "%s · 经验 %d · 击杀 %d" % [rank_name,_progress_value(m,"xp"),_progress_value(m,"kills")]
		widget.career.add_theme_color_override("font_color",AMBER if rank > 0 else MUTED)

func _progress_value(member: Dictionary, field: String) -> int:
	var value = member.get(field,0)
	return maxi(0,int(value)) if typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) else 0

func _inspect_floor(level):
	_call("set_inspection_floor",[level])
	refresh()

func _garrison_floor():
	_call("order_garrison_floor",[int(_value(controller,"inspection_floor",0))])
	refresh()

func _command_action(kind, targeted):
	_call("set_command" if targeted else "execute_action",[kind])
	refresh()

func _mission_button():
	_call("restart_mission" if _value(simulation,"phase","") in ["victory","defeat"] else "start_mission")

func _make_overlay():
	var overlay = ColorRect.new()
	overlay.color = Color(0.035,0.04,0.045,0.8)
	ui_root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.hide()
	return overlay

func _center_panel(overlay, dimensions):
	var panel = PanelContainer.new()
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -dimensions.x/2
	panel.offset_right = dimensions.x/2
	panel.offset_top = -dimensions.y/2
	panel.offset_bottom = dimensions.y/2
	panel.add_theme_stylebox_override("panel",_style(PANEL,Color.TRANSPARENT,24))
	return panel

func _build_help():
	help_overlay = _make_overlay()
	var panel = _center_panel(help_overlay,Vector2(650,610))
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",15)
	panel.add_child(column)
	column.add_child(_label("操作手册",23))
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	scroll.add_child(_label("调动小队\n左键选队，1–4 快速切换；Shift 多选，左键拖框选择多队。双击队卡定位。右键街道移动，右键建筑驻防；Shift 下令追加行动队列。\n\n街区与楼层\nTab 或顶部视角按钮切换战术总览与近景，C 跟随所选队员。近景中键旋转，WASD 平移，滚轮拉近或拉远。战术视角中键拖动、Q/E 旋转，Home 返回全景。小地图左键定位，右键下令。\n\n建筑内部\n点击建筑后用楼层按钮或 PageUp/PageDown 查看内部。右侧平面图读取真实房间：点队员选队，点空地安排本层站位；剖面中也能右键空地调动。驻窗命令会沿楼梯前往所看楼层，搜救、补弹、医疗与供电按钮随建筑用途变化。查看楼层不会自动调兵。\n\n战术命令\nM 移动、X 推进、G 驻防，随后点击目标。H 救治、B 补给、R 撤退。选队后下方显示固守、修复、手雷和人员详情。空格暂停时仍可下令。F 切换建筑剖面，Esc 取消命令。\n\n老兵与地形\n击杀、消耗物资完成医疗或修理可积累经验；30/90/180 经验逐级晋升，提升伤害并加快装填。碎石与积水降低移动速度，室内路径会避开家具和楼梯井。\n\n撤离\n救出至少 12 名居民并恢复变电站供电。8 分钟后撤离窗口开放 60 秒，至少 4 名队员抵达中央路口；不足 4 人存活时需要全部到达。楼内撤离需经过楼梯与入口。",15,WHITE,true))
	column.add_child(_label("F5 保存 · F9 读取 · F10 音效 · F1 帮助",13,MUTED))
	column.add_child(_button("返回行动",hide_help))

func show_help():
	if help_overlay.visible: return
	_help_was_paused = _value(simulation,"paused",false)
	if _value(simulation,"phase","") == "combat" and not _help_was_paused: _call("toggle_pause")
	help_overlay.show()
	modal_open = true

func hide_help():
	help_overlay.hide()
	modal_open = result_overlay.visible
	if _value(simulation,"phase","") == "combat" and not _help_was_paused and _value(simulation,"paused",false): _call("toggle_pause")

func show_notice(text, seconds = 3.0):
	if not is_instance_valid(notice_panel): return
	notice_label.text = text
	notice_panel.show()
	_notice_remaining = minf(seconds,5)

func _build_results():
	result_overlay = _make_overlay()
	var panel = _center_panel(result_overlay,Vector2(540,360))
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",15)
	panel.add_child(column)
	result_title = _label("",25)
	column.add_child(result_title)
	result_summary = _label("",15,MUTED,true)
	column.add_child(result_summary)
	result_stats = _label("",17,AMBER,true)
	result_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(result_stats)
	var row = HBoxContainer.new()
	column.add_child(row)
	row.add_child(_button("查看现场",func(): result_overlay.hide(); modal_open = false))
	row.add_child(_spacer())
	row.add_child(_button("重新部署",func(): result_overlay.hide(); modal_open = false; _call("restart_mission")))

func _show_results(phase):
	var mission = _value(simulation,"mission",{})
	var living = 0
	for squad in _items("squads"):
		for m in squad.members:
			if m.hp > 0: living += 1
	result_title.text = "撤离完成" if phase == "victory" else "防线失守"
	result_summary.text = str(mission.get("result","行动结束"))
	result_stats.text = "获救居民  %d\n存活队员  %d / 16\n行动时间  %s" % [mission.get("rescued",0),living,clock_label.text]
	result_overlay.show()
	modal_open = true

func _role(role):
	return {"rifle":"步枪队","support":"火力组","medic":"医疗组","engineer":"工程组"}.get(role,role)

func _building_type(kind):
	return {"clinic":"医疗设施","apartments":"住宅楼","market":"市场","police":"警署","power":"变电站","warehouse":"仓库"}.get(kind,kind)

func _build_radio():
	radio_panel=PanelContainer.new()
	ui_root.add_child(radio_panel)
	var style=_style(Color(0.06,0.075,0.08,0.85),Color.TRANSPARENT,9)
	style.border_width_left=2
	style.border_color=Color("9aa997")
	radio_panel.add_theme_stylebox_override("panel",style)
	radio_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	radio_text=_label("",14,WHITE,true)
	radio_panel.add_child(radio_text)
	radio_panel.hide()
