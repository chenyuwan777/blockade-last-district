extends CanvasLayer
class_name SiegeHUD

const Commands=preload("res://scripts/command_rules.gd")
const CommandButton=preload("res://scripts/command_button.gd")
const BuildingPlan = preload("res://scripts/building_plan.gd")
const City = preload("res://scripts/world_data.gd")
const HazardBadge = preload("res://scripts/field_hazard_badge.gd")

# The selected team opens a live field roster; wider operation data stays folded.
const WHITE = Color("e5e2d8")
const MUTED = Color("9caaa9")
const AMBER = Color("d9b678")
const GREEN = Color("93af8e")
const RED = Color("ce8572")
const PANEL = Color(0.075, 0.09, 0.095, 0.94)
const EDGE = Color("3b4445")
var simulation
var controller
var sound_popup:PopupMenu
var modal_open = false
var queue_button:Button
var queue_panel:PanelContainer
var queue_rows:VBoxContainer
var queue_heading:Label
var queue_open=false
var _queue_signature=""
var target_strip:PanelContainer
var target_label:Label
var objective_buttons={}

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
var threat_label: Label
var district_label: Label
var hazard_badge: Control
var triage_group: VBoxContainer
var triage_rows: VBoxContainer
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
	box.set_corner_radius_all(0)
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
	_build_command_feedback()
	_build_help()
	_build_results()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _build_top():
	top_bar = PanelContainer.new()
	ui_root.add_child(top_bar)
	var top_style = _style(Color(0.055,0.065,0.065,0.88),Color.TRANSPARENT,7)
	top_style.border_width_bottom = 1
	top_style.border_color = Color("5b6054")
	top_bar.add_theme_stylebox_override("panel",top_style)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	top_bar.add_child(row)
	hazard_badge = HazardBadge.new()
	row.add_child(hazard_badge)
	var district = VBoxContainer.new()
	district.add_theme_constant_override("separation",0)
	row.add_child(district)
	district_label = _label("封控线 / 第七区",13,WHITE)
	district.add_child(district_label)
	threat_label = _label("近域未接敌",10,MUTED)
	district.add_child(threat_label)
	phase_label = _label("部署阶段",11,MUTED)
	row.add_child(phase_label)
	camera_button = _button("战术视角", func(): _call("toggle_camera_mode"); refresh(), "Tab 切换视角 · C 跟随所选队员")
	camera_button.add_theme_font_size_override("font_size", 12)
	row.add_child(camera_button)
	row.add_child(_spacer())
	for key in ["ammo", "medicine", "parts", "power"]:
		var label = _label("", 12, MUTED)
		row.add_child(label)
		resource_labels[key] = label
	clock_label = _label("00:00", 15, WHITE)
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
	popup.popup_hide.connect(func(): modal_open = help_overlay.visible or result_overlay.visible or _value(controller,"in_menu",false))
	popup.add_item("保存进度    F5", 0)
	popup.add_item("行动档案    F9", 1)
	popup.add_separator()
	popup.add_item("操作说明    F1", 2)
	sound_popup=PopupMenu.new();sound_popup.name="SoundLevels";popup.add_child(sound_popup)
	popup.add_submenu_item("声音",sound_popup.name)
	sound_popup.add_check_item("静音    F10",0)
	sound_popup.add_separator()
	for percent in [25,50,75,100]:sound_popup.add_radio_check_item("音效音量 %d%%"%percent,percent)
	sound_popup.about_to_popup.connect(func():
		sound_popup.set_item_checked(0,not _value(controller,"sound_enabled",true))
		for i in range(2,sound_popup.item_count):sound_popup.set_item_checked(i,is_equal_approx(float(_value(controller,"sound_level",0.5))*100,sound_popup.get_item_id(i))))
	sound_popup.id_pressed.connect(func(id):
		if id==0:_call("toggle_sound")
		else:_call("set_sound_level",[id/100.0]))
	popup.id_pressed.connect(func(id):
		if id == 2: show_help()
		else: _call("save_game" if id == 0 else "load_game")
	)

func _build_tasks():
	task_toggle = _button("行动目标", func(): _tasks_open = not _tasks_open; task_panel.visible = _tasks_open)
	ui_root.add_child(task_toggle)
	var objective_style = _style(Color(0.07,0.085,0.09,0.84),Color.TRANSPARENT,7)
	objective_style.border_width_left = 2
	objective_style.border_color = AMBER
	task_toggle.add_theme_stylebox_override("normal",objective_style)
	task_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	task_toggle.add_theme_font_size_override("font_size",12)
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
	var destinations=HBoxContainer.new();destinations.add_theme_constant_override("separation",4);task_column.add_child(destinations)
	for item in [["apartments","公寓搜救"],["power","变电站"],["clinic","诊所接应"],["evac","撤离路口"]]:
		var destination=_button(item[1],func():_call("focus_objective",[item[0]]))
		destination.add_theme_font_size_override("font_size",12)
		destinations.add_child(destination);objective_buttons[item[0]]=destination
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
	queue_button=_button("后续",func():queue_open=not queue_open;refresh(),"查看后续命令；暂停时可逐条取消")
	_compact_control(queue_button);heading.add_child(queue_button)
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
		button.custom_minimum_size = Vector2(0, 80)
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
		var title = _label("", 12)
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(title)
		var location=_label("",11,MUTED)
		location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(location)
		var state = _label("", 11, MUTED)
		state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(state)
		var health = _bar(GREEN, 2)
		box.add_child(health)
		var event_button=_button("",func():_call("focus_member",[squad_cards[id].event_member,true]))
		event_button.add_theme_font_size_override("font_size",10)
		event_button.add_theme_color_override("font_color",AMBER)
		event_button.add_theme_stylebox_override("normal",_style(Color.TRANSPARENT,Color.TRANSPARENT,0))
		event_button.custom_minimum_size=Vector2.ZERO;event_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		event_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(event_button)
		squad_cards[id] = {"button":button, "title":title, "state":state, "hp":health, "index":index,"location":location,"event":event_button,"event_member":""}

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
	var close = _button("×",func(): _selection_collapsed = true; refresh(),"收起当前指挥卡")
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
	var actions = VBoxContainer.new()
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	personnel_group.add_child(scroll)
	member_list = VBoxContainer.new()
	member_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_list.add_theme_constant_override("separation",5)
	scroll.add_child(member_list)
	triage_group = VBoxContainer.new()
	triage_group.add_theme_constant_override("separation",4)
	member_list.add_child(triage_group)
	triage_group.hide()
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
	resource_labels.parts.visible=size.x>=1100
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(size.x, 48)
	task_toggle.position = Vector2(16, 64)
	task_toggle.size = Vector2(342, 32)
	start_button.position = Vector2(366, 64)
	start_button.size = Vector2(106, 32)
	task_panel.position = Vector2(16, 102)
	task_panel.size = Vector2(342, 226)
	var bottom_height = 94
	bottom_bar.position = Vector2(192, size.y - bottom_height - 14)
	bottom_bar.size = Vector2(minf(720,size.x-430), bottom_height)
	command_panel.position=Vector2(size.x-216,size.y-212)
	command_panel.size=Vector2(200,198)
	radio_panel.position=Vector2(192,size.y-166)
	radio_panel.size=Vector2(minf(620,size.x-440),48)
	selection_panel.position = Vector2(size.x - 236, 64)
	_fit_selection_panel()
	selection_reopen.position = Vector2(size.x - 88, 64)
	selection_reopen.size = Vector2(72, 30)
	notice_panel.position = Vector2(192, size.y - 232)
	notice_panel.size = Vector2(minf(530, size.x - 500), 46)
	if is_instance_valid(queue_panel):
		queue_panel.position=Vector2(192,size.y-388);queue_panel.size=Vector2(minf(410,size.x-450),0)
		target_strip.position=Vector2(192,110);target_strip.size=Vector2(minf(620,size.x-450),0)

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
	var nearby=0
	for enemy in _items("enemies"):
		if enemy.hp<=0:continue
		var close=false
		for squad in _items("squads"):
			for member in squad.members:
				if member.hp>0 and member.pos.distance_to(enemy.pos)<24:close=true;break
			if close:break
		if close:nearby+=1
	hazard_badge.contacts=nearby
	threat_label.text="近域感染者 %d"%nearby if nearby>0 else "近域未接敌"
	threat_label.add_theme_color_override("font_color",RED if nearby>0 else MUTED)
	district_label.tooltip_text="河港第七区 · 近域指距存活队员 24 米内的感染者"
	var mission = _value(simulation, "mission", {})
	var remaining = maxi(0, int(ceil(float(mission.get("evac_time",480))-elapsed)))
	task_toggle.text = "%s 救援 %d/%d　·　撤离 %02d:%02d" % ["▾" if _tasks_open else "▸", mission.get("rescued",0),mission.get("target",12),remaining/60,remaining%60]
	mission_detail.text="楼内搜救 %d 人 · 街道救援 %d 人\n恢复供电后，8 分钟时撤离窗口开放。"%[mission.get("rescued",0),mission.get("street_rescued",0)]
	evacuation_label.text = "撤离窗口剩余 %d 秒" % maxi(0,int(ceil(float(mission.get("evac_time",480))+60-elapsed))) if mission.get("evac_ready",false) else "街道获救 %d 人；楼内队员撤离需预留下楼时间。" % mission.get("street_rescued",0)
	if mission.get("evac_ready",false):
		var arrived=[];var upstairs=[]
		for squad in _items("squads"):
			var at_evac=0;var inside=0
			for member in squad.members:
				if member.hp<=0:continue
				if member.building_id!="":inside+=1
				elif member.pos.distance_to(mission.evac_point)<=12:at_evac+=1
			if at_evac>0:arrived.append("%s%d人"%[squad.name,at_evac])
			if inside>0:upstairs.append("%s%d人"%[squad.name,inside])
		evacuation_label.text+="\n已到路口："+("、".join(arrived) if not arrived.is_empty() else "无人")+"\n尚在楼内："+("、".join(upstairs) if not upstairs.is_empty() else "无人")
	var escort=mission.get("escort",{})
	objective_buttons.apartments.visible=escort.is_empty()
	objective_buttons.power.visible=escort.is_empty()
	objective_buttons.clinic.visible=not escort.is_empty()
	objective_buttons.evac.text="中央接应点" if not escort.is_empty() else "撤离路口"
	if not escort.is_empty():
		remaining=maxi(0,int(ceil(float(escort.get("limit",120))-float(escort.get("elapsed",0)))))
		task_toggle.text="%s 护送 %d/%d　·　%02d:%02d"%["▾" if _tasks_open else "▸",escort.get("delivered",0),escort.get("total",3),remaining/60,remaining%60]
		var waiting=0
		for c in _items("civilians"):
			if c.hp>0 and c.pos.distance_to(Vector2(48,44))<=2.2:waiting+=1
		var stage={"rendezvous":"等待步枪组接应","escort":"带居民穿过街口","hold":"守住集合点","complete":"护送完成","failed":"护送中止"}.get(escort.get("stage",""),"护送中")
		mission_detail.text="%s · %s\n路口等候 %d 人 · 已接应 %d/%d 人"%[escort.get("route_label","诊所 → 中央路口"),stage,waiting,escort.get("delivered",0),escort.get("total",3)]
		var pickup=maxi(0,ceili(float(escort.get("ready_at",90))-float(escort.get("elapsed",0))))
		evacuation_label.text=("接应车队 %d 秒后抵达。"%pickup if pickup>0 else "接应窗口已开放。")+"步枪组放慢脚步照看居民；点伤员旁的呼叫医疗可派医疗兵接近救治。"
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
			modal_open = help_overlay.visible or _value(controller,"in_menu",false)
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
		var info=Commands.presentation(simulation,squad)
		card.title.text="%d %s  %d/%d"%[card.index+1,_role(squad.role).replace("小队", ""),count,squad.members.size()]
		card.title.tooltip_text="存活 %d / 编制 %d · 老兵 %d"%[count,squad.members.size(),veterans]
		card.location.text=info.location
		card.state.text=info.action
		card.state.add_theme_color_override("font_color",RED if simulation.command_receipts.get(squad.id,{}).get("interrupted",false) else MUTED)
		card.event.visible=info.wounded>0
		card.event.text=info.event
		card.event.tooltip_text=info.event+" · 点击定位并查看此人"
		card.event_member=info.event_member
		card.button.tooltip_text="%s · 存活 %d / 编制 %d\n%s · %s\n弹药 %d · 后续命令 %d\n点击查看队员动作 · 双击定位 · Shift 多选"%[squad.name,count,squad.members.size(),info.location,info.action,squad.ammo,squad.queue.size()]
		card.hp.max_value = maxf(1,squad.get("max_hp",1))
		card.hp.value = squad.get("hp",0)
		var style = _style(Color("3d3e32") if ids.has(squad.id) else Color("222b2d"), Color.TRANSPARENT, 5)
		if ids.has(squad.id):
			style.border_width_left = 2
			style.border_color = AMBER
		card.button.add_theme_stylebox_override("normal",style)
		card.button.modulate = Color.WHITE if count > 0 else Color("777777")

func _refresh_commands(phase):
	var active=not _ids().is_empty() and phase in ["preparation","combat"]
	command_row.visible=active;command_panel.visible=active
	command_title.text="%d队"%_ids().size() if _ids().size()>1 else "行动"
	var mode=_value(controller,"command_mode","")
	for kind in command_buttons:
		var available=simulation.command_availability(_ids(),kind)
		command_buttons[kind].disabled=not active or not available.ok
		command_buttons[kind].tooltip_text=available.message if available.message!="" else Commands.LABELS[kind]+(" · 选择目标；Esc 取消" if kind in ["move","attack_move","garrison","repair","grenade"] else " · 立即下令")
		command_buttons[kind].add_theme_color_override("font_color",AMBER if mode==kind else WHITE)
		command_buttons[kind].queue_redraw()
	var heal=simulation.command_availability(_ids(),"heal")
	command_buttons.heal.caption="救治%d人"%heal.wounded if heal.wounded>0 else "救治"
	details_button.add_theme_color_override("font_color",AMBER if _details_open else MUTED)
	_refresh_queue(active)
	var preview=_call("target_preview") if mode!="" else {}
	target_strip.visible=mode!="" and preview is Dictionary and not preview.is_empty()
	if target_strip.visible:
		target_label.text=preview.text+"\n"+("点击确认 · Shift 追加 · Esc 取消" if preview.ok else preview.message+" · Esc 取消")
		target_label.tooltip_text=target_label.text
		target_label.add_theme_color_override("font_color",AMBER if preview.ok else RED)
		_tasks_open=false;task_panel.hide()

func _refresh_selection():
	var ids = _ids()
	var bid = str(_value(controller,"selected_building",""))
	var signature = ",".join(ids) + ":" + bid
	if signature != _last_selection:
		_last_selection = signature
		_selection_collapsed = false
		_details_open = not ids.is_empty() and bid == ""
	if ids.is_empty(): _details_open = false
	var wants_panel = bid != "" or (_details_open and not ids.is_empty())
	selection_panel.visible = wants_panel and not _selection_collapsed
	selection_reopen.visible = wants_panel and _selection_collapsed
	selection_reopen.text = "人员 ‹" if bid == "" else "楼内 ‹"
	if not wants_panel: return
	var building = _find(_items("buildings"),bid)
	var show_building = not building.is_empty() and not _details_open
	building_group.visible = show_building
	personnel_group.visible = not show_building
	interior_button.visible = show_building
	profile_back.visible = _details_open and not building.is_empty()
	_selection_height = 340 if show_building else 378
	if show_building:
		var floor_index = clampi(int(_value(controller,"inspection_floor",0)),0,int(building.floors)-1)
		selected_title.text = "%s %dF"%[building.name,floor_index+1]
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
	selected_title.text = selected.name.get_slice(" · ",0) if ids.size() == 1 else "%d 支小队" % ids.size()
	selected_stats.text = "%s · 药包 %d · 手雷 %d" % [_role(selected.role),selected.get("medkits",0),selected.get("grenades",0)]
	for squad in _items("squads"):
		if ids.has(squad.id):
			for member in squad.members: rows.append({"member":member,"squad":_role(squad.role)})
	rows.sort_custom(func(a,b):
		var am=a.member;var bm=b.member
		var ap=0 if am.hp>0 and am.hp<am.max_hp else 1 if am.hp>0 and am.ammo<am.max_ammo/3.0 else 2 if am.hp>0 else 3
		var bp=0 if bm.hp>0 and bm.hp<bm.max_hp else 1 if bm.hp>0 and bm.ammo<bm.max_ammo/3.0 else 2 if bm.hp>0 else 3
		return ap<bp if ap!=bp else am.id<bm.id)
	var living = rows.filter(func(row):return row.member.hp > 0).size()
	var wounded = rows.filter(func(row):return row.member.hp > 0 and row.member.hp < row.member.max_hp).size()
	member_title.text = "存活 %d/%d　伤员 %d" % [living,rows.size(),wounded]
	_refresh_members(rows)
	_refresh_triage(selected)

func reveal_squad():
	# Re-selecting a folded team is an explicit request to inspect that team.
	if str(_value(controller,"selected_building",""))=="" and not _ids().is_empty():
		_selection_collapsed=false
		_details_open=true

func _refresh_building_actions(building:Dictionary,floor_index:int):
	_primary_kind="resupply" if building.type in ["clinic","warehouse","police"] else "repair" if building.type=="power" else "garrison"
	_secondary_kind="garrison"
	var names=[]
	for squad in _items("squads"):
		if squad.id in _ids():names.append(squad.name)
	var who=names[0].get_slice(" · ",1) if names.size()==1 else "%d支小队"%names.size()
	floor_order.text="派%s到 %dF"%[who,floor_index+1] if not names.is_empty() else "选择小队后部署"
	var deploy=simulation.command_availability(_ids(),"garrison",building.door,building.id,floor_index,true)
	floor_order.disabled=not deploy.ok
	floor_order.tooltip_text=deploy.message if deploy.message!="" else "经门口与楼梯前往 %dF，逐人分配空窗位。查看楼层不会调兵。"%(floor_index+1)
	building_primary.text="补充药包与弹药" if _primary_kind=="resupply" else "恢复供电 / 修复" if _primary_kind=="repair" else "搜救此层居民"
	building_primary.visible=_primary_kind!="garrison" or building.type=="apartments"
	var primary=simulation.command_availability(_ids(),_primary_kind,building.door,building.id,floor_index,true)
	building_primary.disabled=not primary.ok or (building.type=="apartments" and building.get("rescued",false))
	building_primary.tooltip_text=primary.message if primary.message!="" else "派所选队执行此任务；救援计时在行动开始后推进。"
	selected_description.text="入口 → 楼梯 → 本层；点队员查看，点空地调动。"
	if building.type=="apartments":selected_description.text="楼内居民 %d 人 · %s"%[building.civilians,"已救出" if building.rescued else "等待驻防搜救"]
	elif building.type=="power":selected_description.text="供电在线" if simulation.resources.power else "变电站离线 · 修复需要零件"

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
			var card = PanelContainer.new()
			member_list.add_child(card)
			var column = VBoxContainer.new()
			column.add_theme_constant_override("separation",1)
			card.add_child(column)
			var heading = HBoxContainer.new()
			column.add_child(heading)
			var title = _button("",func():_call("focus_member",[rows[i].member.id]))
			title.clip_text=true
			title.custom_minimum_size.y=21
			title.add_theme_font_size_override("font_size",13)
			title.add_theme_stylebox_override("normal",_style(Color.TRANSPARENT,Color.TRANSPARENT,0))
			title.alignment=HORIZONTAL_ALIGNMENT_LEFT
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			heading.add_child(title)
			var health = _label("",10)
			heading.add_child(health)
			var detail = _label("",12,MUTED)
			detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			column.add_child(detail)
			var equipment = HBoxContainer.new()
			column.add_child(equipment)
			var career = _label("",10,MUTED)
			career.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			career.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			equipment.add_child(career)
			var aid = _button("呼叫医疗",func():_call("call_medic",[rows[i].member.id]);refresh())
			_compact_control(aid)
			aid.custom_minimum_size.y=19
			aid.add_theme_font_size_override("font_size",10)
			equipment.add_child(aid)
			member_widgets[i] = {"title":title,"health":health,"detail":detail,"career":career,"row":card,"aid":aid}
		triage_group = VBoxContainer.new()
		triage_group.add_theme_constant_override("separation",4)
		member_list.add_child(triage_group)
		triage_group.hide()
	for i in range(rows.size()):
		var m = rows[i].member
		var widget = member_widgets[i]
		var location = "%dF" % (int(m.get("floor",0))+1) if m.get("building_id","") != "" else "街道"
		var focused = m.id==_value(controller,"focused_member_id","")
		widget.title.text = ("▸ " if focused else "")+"%s · %s" % [m.get("name","队员"),location]
		var health = float(m.hp)/maxf(1,float(m.max_hp))
		var color = GREEN if health >= 0.99 else AMBER if health >= 0.65 else RED
		widget.health.text = "阵亡" if m.hp <= 0 else "健康" if health >= 0.99 else "轻伤" if health >= 0.65 else "重伤" if health >= 0.35 else "危急"
		widget.health.add_theme_color_override("font_color",color)
		widget.detail.text = _member_action(m)
		widget.detail.add_theme_color_override("font_color",WHITE if focused or m.get("medical_pose","")!="" else MUTED)
		widget.row.tooltip_text = "%s\n生命 %d/%d · 弹匣 %d/%d · 备弹 %d\n%s" % [m.get("name","队员"),m.hp,m.max_hp,m.get("ammo",0),m.get("max_ammo",0),m.get("reserve",0),widget.detail.text]
		var style = _style(Color(0.15,0.17,0.16,0.8) if focused else Color(0.11,0.13,0.13,0.76),Color.TRANSPARENT,4)
		style.border_width_left = 2
		style.border_color = color if m.hp<m.max_hp else AMBER if focused else Color("47524a")
		widget.row.add_theme_stylebox_override("panel",style)
		var rank = clampi(_progress_value(m,"rank"),0,3)
		var rank_name = m.get("rank_name","")
		if not rank_name is String or rank_name.is_empty(): rank_name = ["新兵","熟练","老兵","精英"][rank]
		widget.career.text = "%s · 弹匣 %d/%d" % [rank_name,m.get("ammo",0),m.get("max_ammo",0)]
		widget.career.tooltip_text = "经验 %d · 击杀 %d · 备弹 %d"%[_progress_value(m,"xp"),_progress_value(m,"kills"),m.get("reserve",0)]
		widget.career.add_theme_color_override("font_color",AMBER if rank > 0 else MUTED)
		widget.aid.visible = m.hp>0 and m.hp<m.max_hp
		if widget.aid.visible:
			var available=simulation.aid_availability(["charlie"],m.id) if simulation.has_method("aid_availability") else {"ok":false,"message":"医疗兵尚未就绪"}
			widget.aid.disabled=not available.ok
			widget.aid.tooltip_text=available.message if not available.ok else "医疗组派人前来救治 %s；其余队员保持当前任务。"%m.get("name","伤员")

func _member_action(member:Dictionary) -> String:
	if member.hp<=0:return "失去生命体征"
	var pose=str(member.get("medical_pose",""))
	var task=str(member.get("task","待命"))
	if pose!="":
		var progress=clampf(float(member.get("medical_progress",0)),0,1)
		if pose=="kneel":return "蹲姿救治 · %d%%"%roundi(progress*100)
		if pose=="pack":return "收拢药包，准备归队"
		if pose=="wounded":return "压住伤口 · "+task
		if pose=="approach":return task
	if float(member.get("reload",0))>0:return "更换弹匣 · %.1f 秒"%member.reload
	if float(member.get("attack_flash",0))>0:return "肩射开火 · 压制感染者"
	if not member.get("path",[]).is_empty():
		if task=="楼梯移动":return "沿楼梯转移 → %dF"%(int(member.get("target_floor",0))+1)
		return task+" · 保持队形"
	if member.get("interacting",false):return task
	return task

func _refresh_triage(selected:Dictionary):
	if not is_instance_valid(triage_group):return
	var casualties=[]
	if selected.role=="medic":
		for squad in _items("squads"):
			if squad.id==selected.id:continue
			for member in squad.members:
				if member.hp>0 and member.hp<member.max_hp:casualties.append({"member":member,"squad":squad})
	triage_group.visible=not casualties.is_empty()
	member_list.move_child(triage_group,0 if triage_group.visible else member_list.get_child_count()-1)
	var signature=""
	for casualty in casualties:signature+=casualty.member.id+","
	if triage_group.get_meta("casualties","uninitialized")!=signature:
		triage_group.set_meta("casualties",signature)
		for child in triage_group.get_children():triage_group.remove_child(child);child.queue_free()
		if casualties.is_empty():return
		triage_group.add_child(_label("其他小队 · 请求救治",11,AMBER))
		for casualty in casualties:
			var id=casualty.member.id
			var button=_button("",func():_call("call_medic",[id]);refresh())
			_compact_control(button)
			button.alignment=HORIZONTAL_ALIGNMENT_LEFT
			triage_group.add_child(button)
	for i in range(casualties.size()):
		var casualty=casualties[i]
		var button=triage_group.get_child(i+1)
		button.text="救治 %s · %s"%[casualty.member.name,_role(casualty.squad.role)]
		var available=simulation.aid_availability([selected.id],casualty.member.id) if simulation.has_method("aid_availability") else {"ok":false,"message":"医疗兵尚未就绪"}
		button.disabled=not available.ok
		button.tooltip_text=available.message if not available.ok else "派一名医疗兵接近此人，其余医疗队员保持警戒。"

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
	scroll.add_child(_label("调动小队\n左键选队，1–4 快速切换；Shift 多选，左键拖框选择多队。双击队卡定位。右键街道移动，右键建筑驻防；Shift 下令追加行动队列。\n\n街区与楼层\nTab 或顶部视角按钮切换战术总览与近景，C 跟随所选队员。触控板双指平移、捏合缩放，Shift＋双指拖动旋转；也可 Alt＋左键拖动旋转。WASD 平移，滚轮缩放，Q/E 旋转，Home 返回全景。小地图左键定位，右键下令。\n\n建筑内部\n点击建筑后用楼层按钮或 PageUp/PageDown 查看内部。右侧平面图读取真实房间：点队员选队，点空地安排本层站位；剖面中也能右键空地调动。驻窗命令会沿楼梯前往所看楼层，搜救、补弹、医疗与供电按钮随建筑用途变化。查看楼层不会自动调兵。\n\n战术命令\nM 移动、X 推进、G 驻防，随后点击目标。H 救治、B 补给、R 撤退。选队后右侧显示具名队员与实时动作；伤员行的「呼叫医疗」会派医疗兵接近救治，其余队员继续原任务。下方保留固守、修复与手雷。空格暂停时仍可下令。F 切换建筑剖面，Esc 取消命令。\n\n老兵与地形\n击杀、消耗物资完成医疗或修理可积累经验；30/90/180 经验逐级晋升，提升伤害并加快装填。碎石与积水降低移动速度，室内路径会避开家具和楼梯井。\n\n诊所护送样段\n四队各四人健康开局，步枪队接应诊所门口三名居民并带到中央路口。队伍配合居民放慢脚步；90 秒后接应开始，120 秒窗口关闭。点伤员行的呼叫医疗可跨队救治；H 原地自救会停下本队。\n\n正式行动撤离\n救出至少 12 名居民并恢复变电站供电。8 分钟后撤离窗口开放 60 秒，至少 4 名队员抵达中央路口；不足 4 人存活时需要全部到达。楼内撤离需经过楼梯与入口。",15,WHITE,true))
	column.add_child(_label("F5 保存 · F9 行动档案 · F10 静音 · 菜单 → 声音调音量 · F1 帮助",13,MUTED))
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
	result_title.text = ("护送完成" if phase=="victory" else "护送中止") if mission.has("escort") else ("撤离完成" if phase == "victory" else "防线失守")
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

func _build_command_feedback():
	target_strip=PanelContainer.new();ui_root.add_child(target_strip)
	target_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	target_strip.add_theme_stylebox_override("panel",_style(PANEL,Color.TRANSPARENT,8))
	target_label=_label("",12,AMBER);target_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;target_label.mouse_filter=Control.MOUSE_FILTER_IGNORE;target_strip.add_child(target_label);target_strip.hide()
	queue_panel=PanelContainer.new();ui_root.add_child(queue_panel);queue_panel.hide()
	var column=VBoxContainer.new();column.add_theme_constant_override("separation",6);queue_panel.add_child(column)
	var heading=HBoxContainer.new();column.add_child(heading)
	queue_heading=_label("后续命令",13);queue_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(queue_heading)
	heading.add_child(_button("×",func():queue_open=false;queue_panel.hide()))
	var scroll=ScrollContainer.new();scroll.custom_minimum_size.y=190;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;column.add_child(scroll)
	queue_rows=VBoxContainer.new();queue_rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(queue_rows)

func _refresh_queue(active:bool):
	var count=0;var signature=str(simulation.paused)+str(_ids())
	for squad in _items("squads"):
		if squad.id in _ids():count+=squad.queue.size();signature+=str(squad.queue)
	queue_button.text="后续%d"%count
	queue_panel.visible=queue_open and active
	if not queue_panel.visible or signature==_queue_signature:return
	_queue_signature=signature
	for child in queue_rows.get_children():queue_rows.remove_child(child);child.queue_free()
	queue_heading.text="后续命令 · 可逐条取消" if simulation.paused else "后续命令 · 暂停后可取消"
	if count==0:queue_rows.add_child(_label("无后续命令。Shift 下令可追加。",12,MUTED))
	for squad in _items("squads"):
		if squad.id not in _ids() or squad.queue.is_empty():continue
		queue_rows.add_child(_label(squad.name,12,AMBER))
		for i in range(squad.queue.size()):
			var row=HBoxContainer.new();queue_rows.add_child(row)
			var label=_label("%d. %s"%[i+1,Commands.order_text(simulation,squad.queue[i])],12,MUTED)
			label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;label.tooltip_text=label.text;row.add_child(label)
			var cancel=_button("取消",func():_call("cancel_queue",[squad.id,i]));cancel.disabled=not simulation.paused
			cancel.add_theme_font_size_override("font_size",11);row.add_child(cancel)
