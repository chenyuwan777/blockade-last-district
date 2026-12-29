extends RefCounted
## A transient choice anchored beside the occupied seat. Mouse capture
## happens in _input, before a GUI button or the map can consume the release.
var box
var title
var rows=[]
var choices=[]
var current=0
var pressed=-1
var origin=Vector2.ZERO

func setup(h):
	box=h.panel(h.ui)
	var stack=VBoxContainer.new()
	box.add_child(stack)
	title=h.text(stack,"",14,h.GOLD)
	for i in 2:
		var row=h.button(stack,"",func():pass)
		row.add_theme_font_size_override("font_size",14)
		row.custom_minimum_size=Vector2(328,50)
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rows.append(row)
	h.text(stack,"↑ ↓ 选择    回车或点姓名换防    右键 / Esc 取消",12)
	box.hide()

func close():
	pressed=-1
	choices.clear()
	if box!=null:box.hide()

func highlight(i):
	current=i
	for j in 2:
		rows[j].self_modulate=Color("ffd99b") if j==i else Color("c3d4d1")

func seat(g,s):
	return ["南窗右","南窗左"][s[1]] if s[0]==1 else g.POSTS[s[0]]+str(s[1]+1)

func show_at(c,post,slot):
	close()
	var g=c.sim
	var h=c.hud
	var who=g.selected
	var anchor
	for j in 2:
		if slot>=0 and j!=slot:continue
		var id=g.relief.occupant(g,post,j)
		if id<0 or id==who:continue
		var p=g.relief.offer(g,who,id)
		if p.is_empty():continue
		if anchor==null:anchor=g.DEST[post][j]
		var a=g.team[p.ids[0]].name
		var b=g.team[p.ids[1]].name
		var row=rows[choices.size()]
		row.text="%s 先走 %.1f 秒到位    %s 后走 %.1f 秒到位\n%s 空窗约 %.1f 秒   %s 空窗约 %.1f 秒"%[
			a,p.eta[0]/60.,b,p.eta[1]/60.,seat(g,p.seats[0]),p.gap[0]/60.,seat(g,p.seats[1]),p.gap[1]/60.]
		choices.append(p)
	if choices.is_empty():
		g.notify("暂时无法换防 · 请等双方站稳、通路让开")
		c._refresh()
		return
	c.pointer.cancel(c)
	h.ui.show()
	h.names.hide()
	h.extra.hide()
	var note="按枪位计算" if post!=1 and g.team[who].station!=1 else ("右扇已封" if g.pane.boarded else "右扇玻璃遮挡" if g.pane.phase<2 else "右扇有破口")
	title.text="%s  ↔  %s    换防  ·  %s"%[g.team[who].name,g.POSTS[post],note]
	rows[1].visible=choices.size()==2
	highlight(0)
	box.show()
	box.move_to_front()
	box.size=box.get_combined_minimum_size()
	var pos=c.camera.unproject_position(anchor+Vector3.UP*.7)
	var edge=h.ui.size-Vector2(8,8)
	if c.camera.is_position_behind(anchor) or c.lower!=(post==3) or not Rect2(Vector2.ZERO,edge).has_point(pos):
		var tab=h.gate_order if post==3 else h.seats[maxi(0,1-slot)] if post==1 else h.posts[post]
		pos=tab.get_global_rect().get_center()
	pos.x+=22. if pos.x+box.size.x+22.<edge.x else -box.size.x-22.
	pos.y-=box.size.y*.5
	edge.y=minf(edge.y,h.bottom.position.y-5.)
	box.position=pos.clamp(Vector2(8,h.top.get_rect().end.y+6.),edge-box.size)

func accept(c,id):
	var p=choices[id]
	close()
	if c.sim.selected==p.who:c.edit_order(c.sim.relief.confirm.bind(c.sim,p))

func input(c,e):
	if box==null or not box.visible:return false
	if e is InputEventKey and e.pressed:
		if e.echo:return true
		match e.keycode:
			KEY_ENTER,KEY_KP_ENTER:accept(c,current)
			KEY_UP,KEY_DOWN,KEY_TAB:highlight((current+1)%choices.size())
			KEY_ESCAPE:close()
			_:
				close()
				return false
		return true
	if e is InputEventGesture:
		close()
		return true
	if not (e is InputEventMouseButton or e is InputEventMouseMotion):return false
	var hit=-1
	for i in choices.size():
		if rows[i].get_global_rect().has_point(e.position):hit=i
	if e is InputEventMouseMotion:
		if pressed>=0 and (hit!=pressed or e.position.distance_to(origin)>6.):close()
		elif hit>=0:highlight(hit)
		return true
	if e.button_index!=MOUSE_BUTTON_LEFT or e.canceled:
		close()
	elif e.pressed:
		if hit<0:close()
		else:
			origin=e.position
			pressed=hit
	elif pressed>=0:
		if hit==pressed and origin.distance_to(e.position)<=6.:accept(c,hit)
		else:close()
	return true
