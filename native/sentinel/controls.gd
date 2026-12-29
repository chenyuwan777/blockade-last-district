extends CanvasLayer
const GOLD=Color("edc88b")
const INK=Color("141a1d")
const PAPER=Color("edece6")
var host
var font=SystemFont.new()
var btn={}
var timeline=HSlider.new()
var stamp
var footer
var note
var top
var last=-1

func style(bg,edge=Color.TRANSPARENT):
	var st=StyleBoxFlat.new()
	st.bg_color=bg
	st.set_corner_radius_all(5)
	st.set_border_width_all(1)
	st.border_color=edge
	st.content_margin_left=12
	st.content_margin_right=12
	st.content_margin_top=7
	st.content_margin_bottom=7
	return st

func label(parent,txt,size,tint):
	var l=Label.new()
	parent.add_child(l)
	l.text=txt
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color",Color("000000a6"))
	l.add_theme_constant_override("shadow_offset_y",1)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func row(parent,space):
	var h=HBoxContainer.new()
	h.add_theme_constant_override("separation",space)
	parent.add_child(h)
	return h

func button(parent,id,txt):
	var b=Button.new()
	parent.add_child(b)
	b.text=txt
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_stylebox_override("hover",style(Color("384443"),Color("b5b097")))
	b.add_theme_stylebox_override("pressed",style(Color("4c5148")))
	b.add_theme_color_override("font_hover_color",PAPER)
	b.pressed.connect(host.command.bind(id))
	btn[id]=b

func toggle(id,active):
	var b=btn[id]
	b.add_theme_stylebox_override("normal",style(GOLD if active else Color("161e21ec"),Color("ffffff15")))
	b.add_theme_color_override("font_color",INK if active else PAPER)

func setup(actor):
	host=actor
	font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei UI","Noto Sans CJK SC","Helvetica Neue"])
	var mark=label(self,"01    /    封 锁 线",13,GOLD)
	mark.position=Vector2(32,24)
	label(self,"陆 骁",32,PAPER).position=Vector2(30,45)
	top=row(self,6)
	for a in [[KEY_N,""],[KEY_L,""],[KEY_R,"环绕  R"],[KEY_G,""],[KEY_H,"隐藏  H"]]:button(top,a[0],a[1])
	footer=VBoxContainer.new()
	footer.add_theme_constant_override("separation",9)
	add_child(footer)
	var h=row(footer,12)
	stamp=label(h,"00.00    /    00.00",13,GOLD)
	stamp.custom_minimum_size.x=114
	timeline.min_value=0.
	timeline.max_value=1.
	timeline.step=.00001
	timeline.focus_mode=Control.FOCUS_NONE
	timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	timeline.add_theme_stylebox_override("slider",style(Color("7b8387")))
	timeline.add_theme_stylebox_override("grabber_area",style(GOLD))
	timeline.add_theme_stylebox_override("grabber_area_highlight",style(PAPER))
	for key in ["slider","grabber_area","grabber_area_highlight"]:
		var bar=timeline.get_theme_stylebox(key)
		bar.content_margin_top=1.5
		bar.content_margin_bottom=1.5
	h.add_child(timeline)
	timeline.value_changed.connect(host.scrub)
	note=label(h,"左键旋转    右键平移    滚轮缩放",13,PAPER)
	var actions=row(footer,5)
	for j in 4:button(actions,KEY_1+j,["面部","右手","半身","全身"][j]+"  "+str(j+1))
	var gap=Control.new()
	gap.custom_minimum_size.x=14.
	actions.add_child(gap)
	for a in [[KEY_A,""],[KEY_SPACE,""],[KEY_S,"慢放  S"],[KEY_F,"复位  F"]]:button(actions,a[0],a[1])
	get_viewport().size_changed.connect(place)
	footer.minimum_size_changed.connect(place)
	top.minimum_size_changed.connect(place)
	refresh()
	place()

func place():
	var size=get_viewport().get_visible_rect().size
	var bar=footer.get_combined_minimum_size()
	footer.size=bar
	footer.position=Vector2(round((size.x-bar.x)/2),size.y-bar.y-22.)
	top.size=top.get_combined_minimum_size()
	top.position=Vector2(size.x-top.size.x-27,25)

func refresh():
	btn[KEY_N].text=["头盔","夜视上翻","夜视放下","摘盔"][host.gear]+"  N"
	btn[KEY_L].text=["柔光","日光","暮色"][host.light_mode]+"  L"
	btn[KEY_G].text=("精细" if host.high else "标准")+"  G"
	btn[KEY_A].text=["驻足观察","原地回望","戒备姿态","俯身搜索"][host.take.clip]+"  A"
	btn[KEY_SPACE].text="暂停  空格" if host.playing else "播放  空格"
	btn[KEY_S].text="0.32 ×  S" if host.slow else "慢放  S"
	for id in btn:toggle(id,id==KEY_1+host.framing or id==KEY_S and host.slow or id==KEY_R and host.orbit)
	last=-1
	tick()

func tick():
	var frame=int(host.take.time*60.)
	if last==frame:return
	last=frame
	var length=host.take.lengths[host.take.clip]
	timeline.set_value_no_signal(float(frame)/(length-1))
	stamp.text="%05.2f   /   %05.2f"%[host.take.time,length/60.]
