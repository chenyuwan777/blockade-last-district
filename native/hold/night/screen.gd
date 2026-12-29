extends "res://hold/interface.gd"
var roster=[]
var sector_button
var street_button
var gate_order
var planks
var undo_order
var redo_order
var switcher
var south
var gait
var drill_bar
var power
var inspect
var extra
var treat
var names
var relief=preload("res://hold/night/relief_menu.gd").new()
var stop
var blood
var follow_button
var seats=[]
var held_name=-1
var built=false
const STYLES={"rush":"跑步","walk":"慢行","back":"倒退","crouch":"低姿","limp":"拖步"}
const ROLES=["步枪","机枪","工兵","医疗"]

func setup(game):
	super.setup(game)
	var stack=bottom.get_child(0)
	var strip=row(stack,5)
	stack.move_child(strip,0)
	for i in 4:
		var b=button(strip,"",ctl.select.bind(i),"选择队员 · 按住 O 观察 · F"+str(i+1))
		b.custom_minimum_size=Vector2(118,39)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",13)
		roster.append(b)
		posts[mini(i,2)].custom_minimum_size=Vector2(141,43)
		if i<3:
			posts[i].tooltip_text="查看射界和预计用时，点击派遣选中队员"
			for a in [posts[i],pins[i]]:
				a.mouse_entered.connect(over.bind(i))
				a.mouse_exited.connect(over.bind(-1))
	gate_order=button(strip,"4  去店门",ctl.order.bind(3),"下楼到入口，R 加固店门")
	gate_order.mouse_entered.connect(over.bind(3))
	gate_order.mouse_exited.connect(over.bind(-1))
	planks=button(strip,"T  封南窗",ctl.panel,"到南窗工作 1.6 秒，消耗一份材料")
	gait=button(strip,"跑步",ctl.cycle_gait,"Z 切换选中队员步态 · Shift+Z 倒退，再按恢复跑步")
	follow_button=button(strip,"跟随",ctl.follow,"按住 O 短暂观察 · Esc 退出")
	stop=button(strip,"停止",ctl.halt,"退格键 · 楼梯上先让出通道")
	supply.custom_minimum_size=Vector2(151,43)
	supply.tooltip_text="选中队员下楼加固，施工前可召回"
	extra=panel(ui)
	var pages=VBoxContainer.new()
	extra.add_child(pages)
	var tools_row=row(pages,5)
	var bar=top.get_child(0)
	for child in bar.get_children():
		if child not in [state,timer,pause]:child.reparent(tools_row)
	restart.reparent(tools_row)
	undo_order=button(bar,"撤销",ctl.revise.bind(false),"⌘Z 或 Ctrl+Z · 撤销本次暂停中的命令")
	redo_order=button(bar,"重做",ctl.revise.bind(true),"⌘⇧Z 或 Ctrl+Shift+Z · 恢复命令")
	button(bar,"菜单",menu,"演练、观察机位、画质、重开")
	var options=row(pages,4)
	extra.hide()
	names=panel(ui)
	names.hide()
	names.add_child(VBoxContainer.new())
	var controls=posts[1].get_parent()
	for slot in [1,0]:
		var b=button(controls,"",ctl.order.bind(1,slot))
		controls.move_child(b,2-slot)
		b.custom_minimum_size=Vector2(114,43)
		b.mouse_entered.connect(show_seat.bind(slot))
		b.mouse_exited.connect(over.bind(-1))
		seats.append(b)
	posts[1].hide()
	gate_order.reparent(controls)
	gate_order.custom_minimum_size=Vector2(104,43)
	switcher=button(options,"",ctl.switch_drill,"M 换到另一种情景，从部署开始")
	south=button(options,"",ctl.window_view,"5 南窗近景 · Option/Alt+5 餐桌 · Shift+5 看窗外街面")
	button(options,"6  楼梯",ctl.landing_view,"6 固定楼梯 · U 跟拍双脚 · Shift+6 看梯段 · 演练 J 或 K 看来敌撞开灯罩")
	button(options,"U  脚步",ctl.boot_view)
	button(options,"7  店门",ctl.door_view,"屋内观察加固梁 · Shift+7 到门外，再按返回")
	button(options,"8  手部",ctl.hand_view,"跟拍换弹或施工时的双手 · 再按 8 返回之前的视角")
	button(options,"9  装备",ctl.equipment_view,"跟拍装备或陈川淋湿的肩袖 · 再按 9 返回之前的视角")
	power=button(options,"",ctl.lights,"L 切换室内电路，应急灯始终开启")
	var display=row(pages,4)
	sector_button=button(display,"南窗优先",ctl.sector,"I · 选中南窗守卫，循环自动、店门方向、东街方向。仅对看得见的目标生效，射击冷却不变")
	street_button=button(display,"门外近景",ctl.outside,"Shift+7 · 查看门外撞击或返回原机位，仍可选择队员并加固")
	blood=button(display,"",cycle_blood,"切换完整、减少、关闭血液表现")
	drill_bar=row(pages,4)
	for i in 3:button(drill_bar,["X  撞窗","击框","击原点"][i],ctl.strike.bind(i))
	treat=button(ui,"",ctl.call_medic,"选中受伤队员，按 Y 派周岳包扎肩臂 · 改令即中止")
	treat.custom_minimum_size=Vector2(176,36)
	var tools=acknowledge.get_parent()
	inspect=button(tools,"查看现场",ctl.examine)
	button(tools,"基准战",ctl.original,"保留原有四人岗位和支援规则")
	status.clip_text=true
	detail.clip_text=true
	detail.custom_minimum_size.x=226
	relief.setup(self)
	built=true
	refresh()

func cycle_blood():
	ctl.blood_mode=(ctl.blood_mode+2)%3
	ctl.shot_fx.mode=ctl.blood_mode
	if ctl.blood_mode==0:
		ctl.shot_fx.pieces=ctl.shot_fx.pieces.filter(func(bit):return not bit.red)
		ctl.shot_fx.dirty=true
		ctl.shot_fx.sync(ctl.lower)
		for actor in ctl.infected.values():actor.hide_spray()
		for body in ctl.fallen:body.node.hide_spray()
	refresh()

func menu():
	extra.visible=not extra.visible
	layout()

func close_menu():
	if relief.box!=null and relief.box.visible:
		relief.close()
		return true
	if names.visible:
		names.hide()
		return true
	if extra.visible:
		extra.hide()
		return true
	return false

func choose(ids,at):
	var list=names.get_child(0)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for id in ids:button(list,ctl.sim.team[id].name,ctl.select.bind(id))
	names.show()
	names.size=names.get_combined_minimum_size()
	names.position=at.clamp(Vector2(8.,8.),ui.size-names.size-Vector2(12.,12.))

func highlight(index):
	if held_name>=0:roster[held_name].self_modulate=Color.WHITE
	held_name=index
	if index>=0:roster[index].self_modulate=Color("f6cc85")

func show_seat(slot):
	ctl.preview_post(1,slot)
	refresh()

func pin_positions():
	for pin in pins:pin.hide()

func over(id):
	ctl.preview_post(id)
	refresh()

func layout():
	super.layout()
	if extra==null:return
	extra.size=extra.get_combined_minimum_size()
	extra.position=Vector2(12,top.position.y+top.size.y+5)
	if built:
		aid_position()
		for pin in pins:
			if pin.visible and pin.get_rect().intersects(extra.get_rect()):pin.hide()

func aid_position():
	if not built or not treat.visible:return
	var g=ctl.sim
	var p=ctl.guards[g.selected].global_position+Vector3.UP*1.81
	var area=ui.get_viewport_rect().size
	var at=ctl.camera.unproject_position(p)-Vector2(treat.size.x*.5,47.)
	var low=extra.position.y+(extra.size.y if extra.visible else 0.)+6.
	var high=maxf(low,bottom.position.y-maxf(44.,treat.size.y+6.))
	if ctl.camera.is_position_behind(p) or ctl.hands_view or ctl.gear_view or ctl.portrait:at=Vector2(16.,high)
	treat.position=at.clamp(Vector2(12.,low),Vector2(maxf(12.,area.x-treat.size.x-12.),high))

func refresh():
	super.refresh()
	if not built:return
	var g=ctl.sim
	if g.finished() or ctl.confirming:relief.close()
	var who=g.team[g.selected]
	undo_order.visible=not g.edits.past.is_empty() and not ctl.confirming
	redo_order.visible=not g.edits.future.is_empty() and not ctl.confirming
	sector_button.disabled=not ctl.has_selection or who.hp<=0 or who.goal!=1 or who.job!="" or g.finished()
	sector_button.text="I 南窗优先 · "+g.SECTORS[who.sector]
	street_button.text="返回原机位" if ctl.street_view else "门外近景"
	blood.text="血液表现 · "+["关闭","减少","完整"][ctl.blood_mode]
	var counts=g.counts()
	var aid=g.aid
	treat.visible=ctl.has_selection and not g.finished() and ((who.has("wound") and who.hp>0 and who.wound.part=="shoulder" and g.selected!=3) or (aid.patient>=0 and g.selected==3))
	treat.disabled=not aid.reason(g,g.selected).is_empty()
	treat.text=aid.preview(g,g.selected) if aid.patient<0 else ("%s  ·  %d 卷"%[g.team[3].task,aid.stocked()])
	treat.tooltip_text=treat.text+" · 选中伤员按 Y，退格停步或中止"
	for i in 4:
		var man=g.team[i]
		var b=roster[i]
		b.text="F%d  %s   %d%%\n%s · %s"%[i+1,man.name,man.hp,(g.SECTORS[man.sector] if man.goal==1 and man.sector!=0 else ROLES[i]+" ×"+str(aid.stocked()) if i==3 else ROLES[i]),man.task]
		b.add_theme_stylebox_override("normal",selected_style if ctl.has_selection and g.selected==i else default_style)
		b.add_theme_color_override("font_color",ALERT if man.hp<55 else GOLD if ctl.has_selection and g.selected==i else INK)
		if i==3:continue
		var members=[]
		for other in g.team:
			if other.station==i and other.hp>0:members.append(other.name)
		var desc="空缺" if members.is_empty() else "  ".join(members)
		posts[i].text="%d    %s    %d 敌\n%s"%[i+1,S.POSTS[i],counts[i],desc]
		for btn in [posts[i],pins[i]]:
			btn.disabled=g.finished() or who.hp<=0 or ctl.confirming
			btn.add_theme_stylebox_override("normal",selected_style if who.slot>=0 and who.goal==i else default_style)
			btn.add_theme_color_override("font_color",ALERT if members.is_empty() or counts[i]>2 else GOLD if who.slot>=0 and who.goal==i else INK)
	for i in 2:
		var slot=1-i
		var occupant="空位"
		for man in g.team:
			if man.hp>0 and man.goal==1 and man.slot==slot:occupant=man.name
		seats[i].text=("南窗左" if i==0 else "南窗右")+"\n"+occupant
		seats[i].tooltip_text=g.forecast(g.selected,1,slot)
		seats[i].disabled=not ctl.has_selection or g.finished() or ctl.confirming
	for node in [gait,follow_button,posts[0].get_parent()]:node.visible=ctl.has_selection
	follow_button.text="退出跟随" if ctl.following else "跟随"
	stop.visible=ctl.has_selection and (g.relief.contains(who.id) or who.moving or who.job!="" or who.interacting)
	supply.visible=ctl.has_selection and g.door<100. and not g.repair
	planks.visible=ctl.has_selection and g.pane.phase>=2 and not g.pane.boarded
	planks.text="T  封窗 · 耗 1 份"
	if g.panel.active:
		planks.text="T  %s\n剩 %.1f 秒"%[g.WindowPanel.label(g.panel.elapsed),maxf(.1,g.GateBrace.FINISH-g.panel.elapsed)]
	elif g.pane.boarded:planks.text="南窗已封板"
	planks.disabled=g.finished() or who.hp<=0 or g.pane.boarded or g.available_kits(g.selected)<=0 or g.board_worker>=0
	supply.disabled=g.finished() or who.hp<=0 or g.door>=100 or g.available_kits(g.selected)<=0 or g.repair
	gate_order.disabled=g.finished() or who.hp<=0
	var progress="耐久已满" if g.door>=100 else "完成后 +45"
	if g.repair:
		var worker=g.team[g.door_worker]
		progress=worker.name+"前往店门"
		if g.work>0.:
			progress=worker.task
			if not "等待" in progress:progress+=" %.1f 秒"%maxf(.1,g.GateBrace.FINISH-g.work)
	supply.text="R 加固 · 耗 1 / 可用 %d\n%s"%[g.available_kits(g.selected),progress]
	switcher.text="退出演练" if ctl.drill else "M  进入演练"
	south.text="5  南窗 · "+("已封板" if g.pane.boarded else g.Pane.LABEL[g.pane.phase])
	gait.text=g.STYLES[g.style_of(who)]+"  Z"
	drill_bar.visible=ctl.drill
	for b in drill_bar.get_children():b.disabled=g.mode!="running"
	power.text="停电  L" if g.power else "送电  L"
	inspect.visible=g.finished()
	detail.text="%s  ·  %d / 18 发   %s"%[who.name,who.ammo,"换弹 %.1f 秒"%who.reload if who.reload>0 else who.task]
	if not ctl.has_selection:
		detail.text=""
		status.text="先选择队员，再点防位"
	elif ctl.preview>=0:status.text=g.forecast(g.selected,ctl.preview,ctl.preview_slot)
	elif g.notice_left>0:status.text=g.last_notice
	elif ctl.aftermath:status.text="现场已冻结  ·  5 南窗  6 楼梯  7 店门  H 隐藏  Esc 返回"
	elif g.mode=="ready":status.text="选人再点防位 · 按住 O 跟随 · 空格开始 90 秒防守"
	elif g.mode=="paused":status.text="战术暂停 · 仍可下令，空格继续"
	elif g.door<36:status.text="店门告急 · R 派 "+who.name+" 修门，或按 3 守平台"
	elif g.rehearsal:status.text="演练 · J 游荡者   K 奔跑者   Shift+6 看灯罩   U 跟脚"
	else:status.text="三人闯入即失守  ·  已拦截 %d   B 总览   V 面部   H 隐藏"%g.stopped
	if ctl.pending_switch:outcome.text="切换情景并重新部署？"
	if ctl.aftermath and not ctl.confirming:summary.hide()
	layout()
	pin_positions()
	for pin in pins:
		if pin.visible and pin.get_rect().intersects(extra.get_rect()):pin.hide()
