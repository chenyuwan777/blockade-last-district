extends Control

# The plan uses the same world geometry and unit state as movement and combat.
const City = preload("res://scripts/world_data.gd")
var controller
var building: Dictionary = {}
var floor_index = 0
var layout: Dictionary = {}
var font = SystemFont.new()

func _ready():
	custom_minimum_size = Vector2(190,156)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	font.font_names = PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	resized.connect(queue_redraw)

func setup(game_controller):
	controller = game_controller

func set_floor(value: Dictionary, level: int):
	building = value
	floor_index = level
	layout = City.floor_layout(building,floor_index) if not building.is_empty() else {}
	queue_redraw()

func _floor_rect() -> Rect2:
	if building.is_empty(): return Rect2()
	var factor = minf((size.x-18)/building.size.x,(size.y-18)/building.size.y)
	var extent = building.size*factor
	return Rect2((size-extent)/2,extent)

func point_to_screen(point: Vector2) -> Vector2:
	var rect = _floor_rect()
	return rect.position + (point-(building.pos-building.size/2))/building.size*rect.size

func screen_to_point(point: Vector2) -> Vector2:
	var rect = _floor_rect()
	return building.pos-building.size/2 + (point-rect.position)/rect.size*building.size

func floor_members() -> Array:
	var result: Array = []
	if building.is_empty() or controller == null: return result
	for squad in controller.sim.squads:
		for member in squad.members:
			if member.hp > 0 and member.get("building_id","") == building.id and int(member.get("floor",0)) == floor_index:
				result.append({"member":member,"squad_id":squad.id,"color":squad.color})
	return result

func floor_enemies() -> Array:
	var result: Array = []
	if building.is_empty() or controller == null: return result
	for enemy in controller.sim.enemies:
		if enemy.hp > 0 and enemy.get("building_id","") == building.id and int(enemy.get("floor",0)) == floor_index:
			result.append(enemy)
	return result

func occupied_windows() -> int:
	var occupied = 0
	for entry in floor_members():
		var member = entry.member
		var slot = int(member.get("slot",-1))
		if slot >= 0 and slot < building.slots.size() and member.pos.distance_to(building.slots[slot]) < 1.0:
			occupied += 1
	return occupied

func _member_at(point: Vector2) -> Dictionary:
	var picked = {}
	var distance = 8.0
	for entry in floor_members():
		var delta = point.distance_to(point_to_screen(entry.member.pos))
		if delta < distance:
			distance = delta
			picked = entry
	return picked

func _gui_input(event: InputEvent):
	accept_event()
	if controller == null or building.is_empty() or controller.hud.modal_open: return
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _member_at(event.position).is_empty() else Control.CURSOR_CROSS
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var unit = _member_at(event.position)
		if not unit.is_empty():
			if controller.has_method("focus_member") and not event.shift_pressed:controller.focus_member(unit.member.id,true)
			else:controller.select_squad(unit.squad_id,event.shift_pressed)
			queue_redraw()
			return
	if _floor_rect().has_point(event.position) and controller.has_method("order_interior_position"):
		var point=screen_to_point(event.position)
		var object_id=""
		for item in layout.furniture:
			if item.action!="" and Rect2(item.pos-item.size/2,item.size).has_point(point):object_id=item.id
		if object_id!="":
			var result=controller.sim.issue_interaction(controller.selected_ids,object_id)
			controller.command_feedback(result) if controller.has_method("command_feedback") else controller.hud.show_notice(result.get("message",""))
		else:controller.order_interior_position(point)
		queue_redraw()

func _get_tooltip(at_position: Vector2) -> String:
	if building.is_empty(): return ""
	var unit = _member_at(at_position)
	if not unit.is_empty():
		var m = unit.member
		return "%s · %s\n生命 %d/%d · 弹匣 %d/%d\n%s\n点击定位并查看此人" % [m.get("name","队员"),m.get("rank_name","新兵"),m.hp,m.max_hp,m.get("ammo",0),m.get("max_ammo",0),m.get("task","")]
	var point = screen_to_point(at_position)
	if building.floors > 1 and layout.stair_void.has_point(point): return "楼梯 · 楼层调动会经过此处"
	for item in layout.furniture:
		if Rect2(item.pos-item.size/2,item.size).has_point(point):
			return item.label+(" · 点击安排搜索，队员会走到物件旁操作" if item.action!="" else " · 阻挡通行")
	return "%dF · %s\n点击空地：已选小队在本层移动\n点击队员：选择所属小队" % [floor_index+1,layout.get("floor_name","楼层")]

func _world_rect(rect: Rect2) -> Rect2:
	return Rect2(point_to_screen(rect.position),rect.size/building.size*_floor_rect().size)

func _draw():
	if building.is_empty(): return
	var rect = _floor_rect()
	draw_rect(rect,Color("252c2c"))
	draw_rect(rect,Color("8c9388"),false,1.4)
	for wall in layout.walls:
		draw_rect(_world_rect(wall),Color("a4a99c"))
	for item in layout.furniture:
		var bounds = _world_rect(Rect2(item.pos-item.size/2,item.size))
		draw_rect(bounds,Color("4b5350"))
		draw_rect(bounds,Color("788078"),false,0.7)
		if item.kind in ["bed","sofa"]:
			draw_line(bounds.position+Vector2(0,bounds.size.y*0.22),bounds.position+Vector2(bounds.size.x,bounds.size.y*0.22),Color("a1a69a"),1)
	if building.floors > 1:
		var stairs = _world_rect(layout.stair_void)
		draw_rect(stairs,Color("161d1e"))
		for step in range(9):
			var y = stairs.position.y+stairs.size.y*step/8
			draw_line(Vector2(stairs.position.x,y),Vector2(stairs.end.x,y),Color("7d887e"),0.8)
		var middle = stairs.get_center()
		draw_line(middle+Vector2(0,8),middle-Vector2(0,8),Color("c2c5b4"),1.1)
		draw_line(middle-Vector2(0,8),middle+Vector2(-3,-3),Color("c2c5b4"),1.1)
		draw_line(middle-Vector2(0,8),middle+Vector2(3,-3),Color("c2c5b4"),1.1)
	for slot in building.slots:
		var window = point_to_screen(slot)
		draw_line(window-Vector2(3,0),window+Vector2(3,0),Color("a6b8bd"),1.8)
	var entrance = point_to_screen(building.pos+Vector2(0,building.door_side*building.size.y/2))
	draw_line(entrance-Vector2(7,0),entrance+Vector2(7,0),Color("d9b678") if floor_index == 0 else Color("8c9388"),2)
	for entry in floor_members():
		var point = point_to_screen(entry.member.pos)
		var selected = entry.squad_id in controller.selected_ids
		draw_circle(point,5.3 if selected else 4.0,Color("d9b678") if selected else Color("bdc6b2"))
		draw_circle(point,2.4,Color("283437"))
		var heading = float(entry.member.get("heading",0))
		draw_line(point,point+Vector2(sin(heading),cos(heading))*7,Color("e2e1cb"),1.2)
	for enemy in floor_enemies():
		var point = point_to_screen(enemy.pos)
		draw_colored_polygon(PackedVector2Array([point+Vector2(0,-4),point+Vector2(-4,3),point+Vector2(4,3)]),Color("cc7f6c"))
