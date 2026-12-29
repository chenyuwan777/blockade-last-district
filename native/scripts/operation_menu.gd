extends CanvasLayer
# A quiet operational dossier, built only when opened; no save writes on boot.
var controller
var backdrop:ColorRect
var panel:PanelContainer
var column:VBoxContainer
var message:Label
var rows:VBoxContainer
var resume_button:Button
var new_button:Button
var trial_button:Button
var scroll:ScrollContainer

func setup(owner_controller):
	controller=owner_controller
	layer=40
	backdrop=ColorRect.new();backdrop.color=Color(0.025,0.035,0.04,0.94)
	add_child(backdrop);backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.theme=controller.hud.ui_root.theme
	panel=PanelContainer.new();backdrop.add_child(panel)
	var style=StyleBoxFlat.new();style.bg_color=Color("192125");style.border_color=Color("535a52")
	style.border_width_top=2
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:style.set_content_margin(edge,22)
	panel.add_theme_stylebox_override("panel",style)
	column=VBoxContainer.new();column.add_theme_constant_override("separation",12);panel.add_child(column)
	column.add_child(_label("封锁线 · 最后街区",26,Color("e5e2d8")))
	column.add_child(_label("河港 / 第七区     行动档案",13,Color("a9b0a9")))
	var controls=HBoxContainer.new();controls.add_theme_constant_override("separation",12);column.add_child(controls)
	resume_button=_button("返回现场",func():controller.close_operation_menu());controls.add_child(resume_button)
	new_button=_button("新行动",func():controller.new_operation("action"));controls.add_child(new_button)
	trial_button=_button("诊所护送 · 2 分钟",func():controller.new_operation("trial"));controls.add_child(trial_button)
	controls.add_child(_button("单楼防守",_return_to_apartment))
	trial_button.tooltip_text="独立护送样段：四队各 4 人，接应 3 名诊所居民；可用医疗组跨队救治。不会覆盖正式行动。"
	message=_label("",13,Color("d9b678"));message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(message)
	scroll=ScrollContainer.new();scroll.custom_minimum_size.y=320;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;column.add_child(scroll)
	rows=VBoxContainer.new();rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rows.add_theme_constant_override("separation",12);scroll.add_child(rows)
	get_viewport().size_changed.connect(_layout)
	panel.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	backdrop.hide();_layout()

func _return_to_apartment():
	if controller.review_mode:return
	get_tree().auto_accept_quit=true
	get_tree().change_scene_to_file("res://hold.tscn")

func _label(text:String,size:int,color:Color)->Label:
	var label=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);label.add_theme_color_override("font_color",color);return label

func _button(text:String,action:Callable)->Button:
	var button=Button.new();button.text=text;button.focus_mode=Control.FOCUS_NONE;button.custom_minimum_size.y=32;button.pressed.connect(action);return button

func _layout():
	var extent=get_viewport().get_visible_rect().size
	panel.size=Vector2(minf(680,extent.x-80),minf(600,extent.y-80))
	panel.position=(extent-panel.size)/2
	scroll.custom_minimum_size.y=minf(350,extent.y-300)

func open():
	for child in rows.get_children():rows.remove_child(child);child.queue_free()
	resume_button.visible=controller.active_operation
	message.text="正式行动与试玩分别保存。继续或回退后暂停，确认部署再按空格。"
	var operations=controller.save_store.list_operations()
	for kind in ["action","trial"]:
		var items=operations.filter(func(item):return item.kind==kind)
		rows.add_child(_label("正式行动" if kind=="action" else "试玩演练 · 独立存档",14,Color("d9b678")))
		if items.is_empty():rows.add_child(_label("尚无行动记录" if kind=="action" else "尚未开始演练",12,Color("8f9b9b")))
		for item in items:_add_operation(item)
	for entry in controller.save_store.legacy_entries():
		var button=_button("导入旧版行动 · "+entry.path.get_file(),func():controller.import_legacy(entry.path))
		button.tooltip_text="只读取旧存档，新建独立行动；原文件保留。";rows.add_child(button)
	backdrop.show();_layout()

func _add_operation(item:Dictionary):
	var box=VBoxContainer.new();box.add_theme_constant_override("separation",5);rows.add_child(box)
	var state=item.sim;var living=0;var wounded=0;var positions=[]
	for squad in state.squads:
		var count=0
		for member in squad.members:
			if member.hp>0:
				living+=1;count+=1
				if member.hp<member.max_hp:wounded+=1
		var bid=squad.building_id if squad.building_id!="" else squad.target_building
		var location="街道"
		for building in state.buildings:
			if building.id==bid:location="%s %dF"%[building.name,(squad.floor if squad.building_id!="" else squad.target_floor)+1]
		positions.append("%s%d人 · %s"%[squad.name,count,location])
	var date=Time.get_datetime_string_from_unix_time(int(item.saved_at)).replace("T"," ")
	box.add_child(_label("第七区 · %02d:%02d · %d 人 / 伤员 %d"%[int(state.time)/60,int(state.time)%60,living,wounded],15,Color("e5e2d8")))
	var preview=_label("\n".join(positions),12,Color("a1acab"));box.add_child(preview)
	box.add_child(_label("%s · %s UTC"%[item.reason,date],11,Color("8a9695")))
	var actions=HBoxContainer.new();actions.add_theme_constant_override("separation",8);box.add_child(actions)
	actions.add_child(_button("继续行动" if item.kind=="action" else "继续演练",func():controller.resume_operation(item.kind,item.operation_id)))
	var previous=_button("回退检查点",func():controller.resume_operation(item.kind,item.operation_id,true));previous.disabled=not item.has_previous
	previous.tooltip_text="回到上一个行动里程碑。自动保存不会挤掉里程碑。";actions.add_child(previous)

func show_error(text:String):message.text=text
func close():backdrop.hide()
