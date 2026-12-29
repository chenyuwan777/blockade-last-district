extends CanvasLayer
## The one input signal shared by the title, conversation choices, and result card.
signal chosen(id: String)

const PAPER := Color("#f5f1e7")
const INK := Color("#25241f")
const PANEL := Color(0.09, 0.081, 0.069, 0.82)
const MUTE := Color("#dcd7ca")
const AMBER := Color("#e2ba80")
const EDGE := Color(0.92, 0.9, 0.84, 0.46)

var sans: Font
var serif: Font
var root: Control
var title_screen: Control
var play_screen: Control
var talk_screen: Control
var end_screen: Control
var title_help: Control
var goal_label: Label
var bag_label: Label
var bag_panel: Control
var cue_label: Label
var cue_panel: Control
var prompt_label: Label
var prompt_panel: Control
var tension_panel: Control
var tension_fill: ColorRect
var talk_name: Label
var talk_line: Label
var option_grid: GridContainer
var end_name: Label
var end_line: Label
var end_action: Button
var end_paper: Control
var end_vignette: Control
var controls_hint: Label
var hint_tween: Tween
var end_tween: Tween
var dialogue_help: Label
var framing: Control

func _ready() -> void:
	_ensure_ui()

func _ensure_ui() -> void:
	if is_instance_valid(root):
		return
	layer = 9
	sans = _font("/System/Library/Fonts/Hiragino Sans GB.ttc", ["Hiragino Sans GB", "PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
	serif = _font("/System/Library/Fonts/Supplemental/Songti.ttc", ["Songti SC", "STSong", "Noto Serif CJK SC", "SimSun"])
	root = _surface(self)
	title_screen = _surface(root)
	play_screen = _surface(root)
	talk_screen = _surface(root)
	end_screen = _surface(root)
	_build_title()
	_build_play()
	_build_dialogue()
	_build_ending()
	_switch(title_screen)

func _font(path: String, families: PackedStringArray) -> Font:
	if FileAccess.file_exists(path):
		var file := FontFile.new()
		if file.load_dynamic_font(path) == OK:
			return file
	var system := SystemFont.new()
	system.font_names = families
	return system

func _surface(parent: Node) -> Control:
	var item := Control.new()
	parent.add_child(item)
	item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func _rect(node: Control, l: float, t: float, r: float, b: float, dl: float, dt: float, dr: float, db: float) -> void:
	node.anchor_left = l
	node.anchor_top = t
	node.anchor_right = r
	node.anchor_bottom = b
	node.offset_left = dl
	node.offset_top = dt
	node.offset_right = dr
	node.offset_bottom = db

func _wash(parent: Control, horizontal: bool, colors: PackedColorArray, stops: PackedFloat32Array) -> void:
	var gradient := Gradient.new()
	gradient.colors = colors
	gradient.offsets = stops
	var tex := GradientTexture2D.new()
	tex.width = 256 if horizontal else 4
	tex.height = 4 if horizontal else 256
	tex.gradient = gradient
	tex.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	var plane := TextureRect.new()
	parent.add_child(plane)
	plane.texture = tex
	plane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _style(color: Color, border: Color = Color.TRANSPARENT, radius: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	return s

func _panel(parent: Control, color: Color, border: Color = Color.TRANSPARENT, radius: int = 3) -> Panel:
	var p := Panel.new()
	parent.add_child(p)
	p.add_theme_stylebox_override("panel", _style(color, border, radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _solid(parent: Control, color: Color) -> ColorRect:
	var block := ColorRect.new()
	parent.add_child(block)
	block.color = color
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return block

func _label(parent: Control, value: String, size: int, color: Color = PAPER, book: bool = false) -> Label:
	var word := Label.new()
	parent.add_child(word)
	word.text = value
	word.add_theme_color_override("font_color", color)
	word.add_theme_font_override("font", serif if book else sans)
	word.add_theme_font_size_override("font_size", size)
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return word

func _text_shadow(word: Label) -> void:
	word.add_theme_color_override("font_shadow_color", Color(0,0,0,0.85))
	word.add_theme_constant_override("shadow_offset_x", 1)
	word.add_theme_constant_override("shadow_offset_y", 2)
	word.add_theme_constant_override("shadow_outline_size", 3)

func _action(parent: Control, value: String, primary: bool = false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_override("font", sans)
	button.add_theme_font_size_override("font_size", 16)
	var normal := _style(PAPER if primary else PANEL, PAPER if primary else EDGE, 3)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var hover := _style(Color("#fffdf7") if primary else Color("#49453c"), PAPER, 3)
	hover.content_margin_left = 16
	hover.content_margin_right = 16
	var pressed := _style(Color("#cdbfa9") if primary else Color("#302c26"), MUTE, 3)
	pressed.content_margin_left = 16
	pressed.content_margin_right = 16
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	var outline := _style(Color.TRANSPARENT, AMBER, 3)
	outline.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", outline)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK if primary else PAPER)
	return button

func _build_title() -> void:
	var fade := _surface(title_screen)
	_rect(fade,0,0.32,1,1,0,0,0,0)
	_wash(fade, false, PackedColorArray([Color(0.05,0.042,0.031,0),Color(0.05,0.042,0.031,0.44),Color(0.05,0.042,0.031,0.91)]),PackedFloat32Array([0,0.50,1]))
	var chapter := _label(title_screen, "第一章　晚饭前的合照", 16, MUTE)
	_text_shadow(chapter)
	_rect(chapter,0,1,0,1,52,-254,540,-225)
	var title := _label(title_screen, "我就下楼十分钟", 53, PAPER,true)
	_text_shadow(title)
	_rect(title,0,1,0,1,48,-225,550,-146)
	var synopsis := _label(title_screen, "小满明天搬家。下楼前，别忘了带相机。", 18, PAPER)
	_text_shadow(synopsis)
	_rect(synopsis,0,1,0,1,52,-142,620,-110)
	var start := _action(title_screen, "开始试玩", true)
	_rect(start,0,1,0,1,52,-91,176,-45)
	start.pressed.connect(func(): chosen.emit("start"))
	var demo := _action(title_screen, "看一段试玩")
	_rect(demo,0,1,0,1,187,-91,326,-45)
	demo.pressed.connect(func(): chosen.emit("demo"))
	var argument := _action(title_screen, "看门口的争执")
	_rect(argument, 0,1,0,1,337,-91,492,-45)
	argument.pressed.connect(func(): chosen.emit("memory_demo"))
	var help := _action(title_screen, "操作说明")
	help.flat = true
	_rect(help,1,1,1,1,-145,-89,-42,-45)
	help.pressed.connect(func(): title_help.visible = not title_help.visible)
	title_help = _panel(title_screen,PANEL,EDGE)
	_rect(title_help,1,1,1,1,-454,-222,-42,-98)
	var help_text := _label(title_help, "鼠标  环顾四周      WASD / 方向键  随视角移动\nShift  轻步      E  互动      1 / 2  回答\nEsc  暂停并释放鼠标      F2  对白朗读（可选）",16)
	_rect(help_text,0,0,1,1,16,5,-12,-5)
	title_help.hide()

func _build_play() -> void:
	var upper := _surface(play_screen)
	_rect(upper,0,0,1,0,0,0,0,98)
	_wash(upper,false,PackedColorArray([Color(0,0,0,0.46),Color(0,0,0,0)]),PackedFloat32Array([0,1]))
	var goal_caption := _label(play_screen, "眼下",13,MUTE)
	_text_shadow(goal_caption)
	_rect(goal_caption,0,0,0,0,31,19,83,44)
	goal_label = _label(play_screen,"",17)
	_text_shadow(goal_label)
	_rect(goal_label,0,0,0,0,31,40,573,69)
	bag_panel = _surface(play_screen)
	_rect(bag_panel,1,0,1,0,-392,22,-30,50)
	bag_label = _label(bag_panel,"",15)
	_text_shadow(bag_label)
	bag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rect(bag_label,0,0,1,1,0,0,0,0)
	tension_panel = _surface(play_screen)
	_rect(tension_panel,1,0,1,0,-212,49,-30,79)
	var attention := _label(tension_panel,"被注意到",15,PAPER)
	_text_shadow(attention)
	_rect(attention,0,0,0,1,0,0,72,0)
	var tension_bg := _solid(tension_panel,Color(0.1,0.09,0.08,0.85))
	_rect(tension_bg,0,0.5,1,0.5,76,-2,0,2)
	tension_fill = _solid(tension_bg, AMBER)
	_rect(tension_fill,0,0,0,1,0,0,0,0)
	var lower := _surface(play_screen)
	_rect(lower,0,1,1,1,0,-135,0,0)
	_wash(lower,false,PackedColorArray([Color(0,0,0,0),Color(0,0,0,0.40)]),PackedFloat32Array([0,1]))
	controls_hint = _label(play_screen,"鼠标  环顾      WASD / 方向键  移动\nShift  轻步      E  互动      Esc  暂停 / 释放鼠标",14)
	_text_shadow(controls_hint)
	_rect(controls_hint,0,1,0,1,31,-66,405,-12)
	cue_panel = _surface(play_screen)
	_rect(cue_panel,0.5,1,0.5,1,-420,-122,420,-74)
	cue_label = _label(cue_panel,"",19)
	_text_shadow(cue_label)
	cue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(cue_label,0,0,1,1,0,0,0,0)
	prompt_panel = _panel(play_screen,Color(0.075,0.069,0.057,0.82),EDGE,2)
	_rect(prompt_panel,0.5,1,0.5,1,-95,-70,95,-30)
	var e_key := _label(prompt_panel,"E",16,PAPER)
	e_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rect(e_key,0,0,0,1,6,0,29,0)
	var divider := _solid(prompt_panel,EDGE)
	_rect(divider,0,0,0,1,33,11,34,-11)
	prompt_label = _label(prompt_panel,"",16)
	_rect(prompt_label,0,0,1,1,44,0,-7,0)
	framing = _surface(play_screen)
	var guide := Color(0.97,0.96,0.91,0.67)
	for side in [0,1]:
		for edge in [0,1]:
			var x := -266.0 if side == 0 else 266.0
			var y := -156.0 if edge == 0 else 156.0
			var horizontal := _solid(framing,guide)
			_rect(horizontal,0.5,0.5,0.5,0.5,x - 23 if side == 1 else x,y,x if side == 1 else x+23,y+1)
			var vertical := _solid(framing,guide)
			_rect(vertical,0.5,0.5,0.5,0.5,x,y-23 if edge == 1 else y,x+1,y if edge == 1 else y+23)
	framing.hide()

func _build_dialogue() -> void:
	var shade := _surface(talk_screen)
	_rect(shade,0,1,1,1,0,-213,0,0)
	_wash(shade,false,PackedColorArray([Color(0,0,0,0),Color(0.04,0.034,0.025,0.50),Color(0.04,0.034,0.025,0.84)]),PackedFloat32Array([0,0.4,1]))
	talk_name = _label(talk_screen,"",16,MUTE)
	_text_shadow(talk_name)
	talk_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rect(talk_name,0.5,1,0.5,1,-422,-173,422,-147)
	talk_line = _label(talk_screen,"",23,PAPER)
	_text_shadow(talk_line)
	talk_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talk_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(talk_line,0.5,1,0.5,1,-477,-149,477,-88)
	option_grid = GridContainer.new()
	option_grid.add_theme_constant_override("h_separation",12)
	option_grid.add_theme_constant_override("v_separation",6)
	talk_screen.add_child(option_grid)
	_rect(option_grid,0.5,1,0.5,1,-315,-74,315,-23)
	dialogue_help = _label(talk_screen,"鼠标环顾　WASD / 方向键移动　Shift 轻步　E 互动　1 / 2 回答",15)
	_text_shadow(dialogue_help)
	dialogue_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rect(dialogue_help,0,0,1,0,22,21,-22,54)
	dialogue_help.hide()

func _build_ending() -> void:
	end_vignette = _surface(end_screen)
	_rect(end_vignette,0,0,1,1,0,0,0,0)
	_wash(end_vignette,false,PackedColorArray([Color(0.02,0.02,0.02,0.26),Color(0.02,0.02,0.02,0.44),Color(0.02,0.02,0.02,0.91)]),PackedFloat32Array([0,0.60,1]))
	end_paper = _surface(end_screen)
	var photo_paper := Color("#e8dfce")
	_rect(_solid(end_paper,photo_paper),0,0,1,0,0,0,0,13)
	_rect(_solid(end_paper,photo_paper),0,0,0,1,0,0,13,0)
	_rect(_solid(end_paper,photo_paper),1,0,1,1,-13,0,0,0)
	_rect(_solid(end_paper,photo_paper),0,1,1,1,0,-124,0,0)
	end_name = _label(end_screen,"",28,PAPER,true)
	end_line = _label(end_screen,"",18,PAPER)
	end_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(end_name,0,1,1,1,49,-111,-286,-66)
	_rect(end_line,0,1,1,1,50,-67,-280,-15)
	end_action = _action(end_screen,"",true)
	_rect(end_action,1,1,1,1,-248,-83,-47,-39)
	end_action.pressed.connect(func(): chosen.emit("continue"))

func _switch(target: Control) -> void:
	for screen in [title_screen,play_screen,talk_screen,end_screen]:
		screen.visible = screen == target

func show_title() -> void:
	_ensure_ui()
	title_help.hide()
	_switch(title_screen)

func show_play() -> void:
	_ensure_ui()
	if title_screen.visible:
		if hint_tween:
			hint_tween.kill()
		controls_hint.modulate.a = 1
		hint_tween = create_tween()
		hint_tween.tween_interval(7)
		hint_tween.tween_property(controls_hint,"modulate:a",0.0,0.8)
	_switch(play_screen)

func update_play(objective: String, inventory: String, cue: String, interaction: String, tension: float) -> void:
	_ensure_ui()
	goal_label.text = objective
	bag_panel.visible = not inventory.is_empty()
	bag_label.text = inventory
	cue_panel.visible = not cue.is_empty()
	cue_label.text = cue
	prompt_panel.visible = not interaction.is_empty()
	if interaction != prompt_label.text:
		prompt_label.text = interaction
		var width := 61.0 + ceilf(sans.get_string_size(interaction,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
		prompt_panel.offset_left = -width * 0.5
		prompt_panel.offset_right = width * 0.5
	framing.visible = interaction == "按下快门"
	controls_hint.visible = not inventory.begins_with("实机演示") and not framing.visible
	tension_panel.visible = tension > 0.045
	tension_fill.anchor_right = clampf(tension,0.0,1.0)

func show_dialogue(speaker: String, line: String, options: Array) -> void:
	_ensure_ui()
	talk_name.text = speaker
	talk_line.text = line
	for child in option_grid.get_children():
		option_grid.remove_child(child)
		child.queue_free()
	option_grid.columns = mini(2,maxi(1,options.size()))
	var half_width := 161.0 if options.size() == 1 else 315.0
	option_grid.offset_left = -half_width
	option_grid.offset_right = half_width
	option_grid.offset_top = -74 if options.size() <= 2 else -104
	dialogue_help.visible = speaker == "暂停"
	for i in options.size():
		var option: Dictionary = options[i]
		var item := _action(option_grid, "%d   %s" % [i+1, str(option.get("text",""))])
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size.y = 39
		item.add_theme_font_size_override("font_size",16)
		item.pressed.connect(_choose.bind(str(option.get("id",""))))
	_switch(talk_screen)

func _choose(id: String) -> void:
	chosen.emit(id)

func show_ending(kind: String, title: String, line: String, action: String) -> void:
	_ensure_ui()
	var print_photo := kind == "win"
	end_paper.visible = print_photo
	end_vignette.visible = not print_photo
	if end_tween:
		end_tween.kill()
	var film_edge := end_paper if print_photo else end_vignette
	film_edge.modulate.a = 0.0
	end_tween = create_tween()
	end_tween.tween_property(film_edge,"modulate:a",1.0,0.38)
	end_action.add_theme_stylebox_override("normal", _style(INK if print_photo else PAPER, EDGE, 2))
	end_action.add_theme_stylebox_override("hover", _style(Color("#484237") if print_photo else Color("#fffdf7"), EDGE, 2))
	end_action.add_theme_stylebox_override("pressed", _style(Color("#383228") if print_photo else Color("#cdbfa9"), EDGE, 2))
	for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		end_action.add_theme_color_override(color,PAPER if print_photo else INK)
	for label in [end_name,end_line]:
		label.add_theme_color_override("font_color", INK if print_photo else PAPER)
		if print_photo:
			label.remove_theme_color_override("font_shadow_color")
		else:
			_text_shadow(label)
	end_name.text = title
	end_line.text = line
	end_action.text = action
	_switch(end_screen)
