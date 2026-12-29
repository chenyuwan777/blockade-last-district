extends CanvasLayer
const S=preload("res://hold/defense.gd")
const INK=Color("f3eedc")
const GOLD=Color("ffcc7e")
const MUTED=Color("bccbc3")
const SAGE=Color("abd9bd")
const ALERT=Color("ff9a72")
const PANEL=Color("15201ef5")
var ctl
var ui
var top
var bottom
var status
var detail
var posts=[]
var pins=[]
var view
var pause
var supply
var clarity
var tour
var face
var zoom
var restart
var timer
var door
var gate
var lives
var state
var audio
var summary
var outcome
var score
var briefing
var acknowledge
var selected_style
var default_style

func style(fill,edge=Color("4a5851"),margin=7):
	var b=StyleBoxFlat.new()
	b.bg_color=fill
	b.border_color=edge
	b.set_border_width_all(1)
	b.set_corner_radius_all(5)
	for side in 4:b.set_content_margin(side,margin)
	return b

func text(parent,caption,sz=14,tint=INK):
	var label=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",sz)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func button(parent,caption,cb,tip=""):
	var b=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.text=caption
	b.custom_minimum_size.y=35
	b.tooltip_text=tip
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func panel(parent):
	var surface=PanelContainer.new()
	parent.add_child(surface)
	surface.add_theme_stylebox_override("panel",style(PANEL))
	return surface

func row(parent,sep=8):
	var r=HBoxContainer.new()
	parent.add_child(r)
	r.add_theme_constant_override("separation",sep)
	return r

func setup(owner_game):
	ctl=owner_game
	ui=Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var theme=Theme.new()
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["PingFang SC","Noto Sans CJK SC","Microsoft YaHei","Arial"])
	theme.default_font=font
	theme.default_font_size=14
	default_style=style(Color("202e29"))
	selected_style=style(Color("433929"),GOLD)
	theme.set_stylebox("normal","Button",default_style)
	theme.set_stylebox("hover","Button",style(Color("354840"),SAGE))
	theme.set_stylebox("pressed","Button",selected_style)
	theme.set_stylebox("disabled","Button",style(Color("1a2320"),Color("3b4840")))
	for name in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
		theme.set_color(name,"Button",MUTED if name=="font_disabled_color" else INK)
	ui.theme=theme
	top=panel(ui)
	var bar=row(top,4)
	button(bar,"人物",ctl.study,"P 查看角色模型、皮肤和动作")
	state=text(bar,"部署",14,GOLD)
	timer=text(bar,"01:30",21)
	timer.custom_minimum_size.x=56
	view=button(bar,"1F 店面",ctl.change_floor,"F 切换一楼与二楼")
	zoom=button(bar,"近景",ctl.close_view,"Tab 观察当前防位，Home 复位")
	tour=button(bar,"房间",ctl.next_room,"C 轮看客厅、卧室、厨房、卫浴、餐厅和店门")
	face=button(bar,"队员",ctl.face_view,"V 看队员，1 / 2 / 3 切换防位")
	button(bar,"全景",ctl.home,"B 楼层特写 · H 隐藏界面 · 滚轮缩放 · 中键平移 · 右键旋转")
	clarity=button(bar,"清晰",ctl.cycle_clarity,"G 切换画质  ·  流畅 / 清晰 / 精细（最高 1.5 倍超采样）")
	audio=button(bar,"静音",ctl.toggle_audio,"F10 枪声")
	pause=button(bar,"开始防守",ctl.toggle,"空格开始、暂停或继续")
	pause.custom_minimum_size.x=83
	pause.add_theme_stylebox_override("normal",selected_style)
	briefing=panel(ui)
	var info=row(briefing,9)
	door=text(info,"店门 100%",15)
	gate=ProgressBar.new()
	gate.show_percentage=false
	gate.custom_minimum_size=Vector2(64,7)
	gate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	gate.add_theme_stylebox_override("background",style(Color("42534a"),Color.TRANSPARENT,0))
	gate.add_theme_stylebox_override("fill",style(SAGE,Color.TRANSPARENT,0))
	info.add_child(gate)
	lives=text(info,"闯入 0 / 3",15)
	bottom=panel(ui)
	var stack=VBoxContainer.new()
	bottom.add_child(stack)
	var meta=row(stack,10)
	status=text(meta,"",14,GOLD)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail=text(meta,"",13,MUTED)
	var controls=row(stack,6)
	for i in 3:
		var b=button(controls,"",ctl.order.bind(i),"派周岳支援此处，其他人保留各自防位")
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(184,59)
		posts.append(b)
		var pin=button(ui,"",ctl.order.bind(i))
		pin.custom_minimum_size=Vector2(82,33)
		pin.add_theme_font_size_override("font_size",13)
		pins.append(pin)
	supply=button(controls,"",ctl.reinforce,"周岳下楼后加固 1.6 秒，完成时恢复 45 点耐久。换防可取消。")
	supply.custom_minimum_size=Vector2(165,59)
	supply.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	restart=button(controls,"重开",ctl.confirm_reset)
	restart.custom_minimum_size.x=57
	summary=panel(ui)
	var box=VBoxContainer.new()
	box.add_theme_constant_override("separation",14)
	summary.add_child(box)
	outcome=text(box,"",23,GOLD)
	outcome.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	score=text(box,"",15)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var tools=row(box)
	acknowledge=button(tools,"继续防守",ctl.abort_reset)
	for b in [acknowledge,button(tools,"重新部署",ctl.reset),button(tools,"旧版街区",ctl.district)]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.add_theme_stylebox_override("panel",style(PANEL,GOLD,22))
	summary.hide()
	get_viewport().size_changed.connect(layout)
	layout()
	refresh()

func layout():
	var size=get_viewport().get_visible_rect().size
	top.position=Vector2(12,12)
	top.size=top.get_combined_minimum_size()
	briefing.size=briefing.get_combined_minimum_size()
	briefing.position=Vector2(size.x-briefing.size.x-12,12)
	bottom.size=Vector2(minf(size.x-24,1110),0)
	bottom.position=Vector2(roundf((size.x-bottom.size.x)/2.),size.y-bottom.size.y-12)
	summary.size=Vector2(440,0)
	summary.position=(size-summary.size)*.5

func pin_positions():
	var seen=[]
	for i in 3:
		var mark=S.STATIONS[i]+Vector3.UP*2.51
		var p=ctl.camera.unproject_position(mark)
		var pin=pins[i]
		pin.size=pin.get_combined_minimum_size()
		pin.position=(p-pin.size/2.).round()
		var rect=pin.get_rect()
		pin.visible=not ctl.lower and not ctl.closeup and not summary.visible and not ctl.camera.is_position_behind(mark) and rect.position.y>71 and rect.end.y<bottom.position.y-7 and rect.position.x>=5 and rect.end.x<ui.size.x-5 and not seen.any(func(r):return r.intersects(rect))
		if pin.visible:seen.append(rect)

func refresh():
	var g=ctl.sim
	var supply_man=g.team[3]
	var secs=ceili(maxf(0,S.DURATION-g.time))
	timer.text="%02d:%02d"%[int(secs/60),secs%60]
	state.text={"ready":"部署","running":"防守","paused":"暂停","won":"守住","lost":"失守"}[g.mode]
	pause.text="开始防守" if g.mode=="ready" else "暂停" if g.mode=="running" else "继续"
	pause.disabled=g.finished()
	view.text="返回 2F" if ctl.lower else "查看 1F"
	zoom.text="退出" if ctl.closeup and ctl.room<0 and not ctl.portrait else "近景"
	tour.text=ctl.ROOMS[ctl.room][0]+" ›" if ctl.room>=0 else "房间"
	face.text="返回" if ctl.portrait else "队员"
	for b in [tour,face]:
		b.add_theme_stylebox_override("normal",selected_style if (ctl.portrait if b==face else ctl.room>=0) else default_style)
	clarity.text=["流畅","清晰","精细"][ctl.clarity]
	audio.text="枪声开" if ctl.sound else "静音"
	gate.value=g.door
	door.text="店门 %d%%"%ceili(g.door) if g.door>0 else "门已破开"
	door.add_theme_color_override("font_color",ALERT if g.door<35 else INK)
	lives.text="闯入 %d / 3"%g.breaches
	var counts=g.counts()
	for i in 3:
		var man=g.team[i]
		var active=g.focus==i and not g.repair and supply_man.hp>0
		var desc="倒下" if man.hp<=0 else "换弹 %.1f 秒"%man.reload if man.reload>0 else "%s · %d 发"%[man.task,man.ammo]
		if man.hp>0 and man.hp<100:desc="%s · 伤 %d%%"%[man.task,100-int(man.hp)]
		posts[i].text="%d   %s    %d 敌\n%s  %s"%[i+1,S.POSTS[i],counts[i],man.name,desc]
		pins[i].text="%s  %d"%[S.POSTS[i],counts[i]]
		for b in [posts[i],pins[i]]:
			b.disabled=g.finished() or supply_man.hp<=0 or ctl.confirming
			b.add_theme_stylebox_override("normal",selected_style if active else default_style)
			b.add_theme_color_override("font_color",GOLD if active else ALERT if counts[i]>2 else INK)
	supply.text="R   加固店门  ×%d\n%s"%[g.kits,"加固 %.1f 秒"%maxf(0,1.6-g.work) if g.work>0 else "正在下楼" if g.repair else "耐久已满" if g.door>=100 else "修复 +45"]
	supply.disabled=g.repair or g.kits==0 or g.door>=100 or g.finished() or supply_man.hp<=0 or ctl.confirming
	var support="周岳 · "+("倒下" if supply_man.hp<=0 else "加固店门" if g.repair else S.POSTS[g.focus]+"支援" if supply_man.station==g.focus else "前往"+S.POSTS[g.focus])
	detail.text=support+"    拦截 %d"%g.stopped
	if ctl.room>=0 and g.mode!="running":
		status.text=ctl.ROOMS[ctl.room][0]+"  ·  C 下一处   B 整栋楼   Home 全景"
	elif ctl.portrait and g.mode!="running":
		status.text=S.NAMES[g.focus]+"  ·  "+S.POSTS[g.focus]+"   V 返回全景   右键拖动环视"
	elif g.mode=="ready":status.text=g.last_notice if g.notice_left>0 else "守 90 秒 · 选防位派周岳支援，3 个闯入二楼即失守"
	elif g.mode=="paused":status.text="已暂停 · 可调整部署，空格继续"
	elif g.notice_left>0:status.text=g.last_notice
	elif counts[2]>0:status.text="楼内有 %d 个感染者  ·  按 3 守楼梯，F 查看店面"%counts[2]
	elif g.door<50 and g.kits>0:status.text="店门告急 · R 派周岳下楼加固"
	elif counts[1]>counts[0]:status.text="南侧来敌 · 2 支援南窗"
	elif counts[0]>0:status.text="西巷来敌 · 1 支援西窗"
	else:status.text="滚轮缩放 · 拖右键旋转 · 双指平移 · Tab 看防位"
	summary.visible=g.finished() or ctl.confirming
	if summary.visible:ui.show()
	if summary.visible:
		acknowledge.visible=ctl.confirming
		outcome.text="重开本轮？" if ctl.confirming else "滨河公寓守住了" if g.mode=="won" else "二楼失守"
		score.text="坚守 %d 秒    拦截 %d    闯入 %d"%[int(g.time),g.stopped,g.breaches]
	layout()
	pin_positions()
