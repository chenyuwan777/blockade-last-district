extends RefCounted
class_name CityData

const WORLD_SIZE = Vector2(96.0, 88.0)
const GRID_STEP = 2.0
const FLOOR_HEIGHT = 3.4

static func surface_patches() -> Array[Dictionary]:
	return [
		{"kind": "rubble", "pos": Vector2(32, 30), "size": Vector2(3.5, 5.0)},
		{"kind": "puddle", "pos": Vector2(64, 57), "size": Vector2(3.8, 5.5)},
		{"kind": "rubble", "pos": Vector2(89, 70), "size": Vector2(3.5, 4.0)},
		{"kind": "puddle", "pos": Vector2(32, 76), "size": Vector2(3.0, 4.5)}]

static func surface_at(point: Vector2) -> String:
	for patch in surface_patches():
		if Rect2(patch.pos - patch.size * 0.5, patch.size).has_point(point): return patch.kind
	for x in [16.0, 48.0, 80.0]:
		for y in [23.0, 65.0]:
			if Rect2(Vector2(x - 13, y - 14), Vector2(26, 28)).has_point(point): return "sidewalk"
	return "asphalt"

static func street_obstacles() -> Array[Dictionary]:
	return [
		{"pos": Vector2(27.6,18), "size": Vector2(1.9,4.2)},
		{"pos": Vector2(36.5,65), "size": Vector2(1.9,4.2)},
		{"pos": Vector2(61.3,19), "size": Vector2(1.9,4.2)},
		{"pos": Vector2(68,73), "size": Vector2(1.9,4.2)},
		{"pos": Vector2(8,48.3), "size": Vector2(4.2,1.9)},
		{"pos": Vector2(89,39.7), "size": Vector2(4.2,1.9)},
		{"pos": Vector2(54.4,51.5), "size": Vector2(5,1.9)},
		{"pos":Vector2(58.3,54.4),"size":Vector2(0.82,2.4)},
		food_cart()]

# Shared by movement, combat and the renderer. Coordinates are in world X/Z.
# Keep the centre corridor and the eastern stairwell free of furniture.
static func floor_layout(b: Dictionary, floor_index: int = 0) -> Dictionary:
	if b.type=="market":return _restaurant_layout(b)
	var furniture: Array[Dictionary] = []
	var obstacles: Array[Rect2] = []
	var walls: Array[Rect2] = []
	var half_width: float = b.size.x * 0.5
	var half_depth: float = b.size.y * 0.5
	var partitioned: bool = b.type in ["apartments", "police", "clinic"]
	var left_divider = -1.8
	var right_divider = 4.6
	var configurations = {
		"police": [["counter", "desk", "desk", "cabinet"], ["desk", "shelf", "desk", "desk"], ["shelf", "desk", "shelf", "counter"]],
		"warehouse": [["shelf", "workbench", "shelf", "workbench"]],
		"apartments": [["counter", "shelf", "cabinet", "bathroom"], ["bed", "sofa", "kitchen", "bathroom"], ["sofa", "bed", "bathroom", "kitchen"], ["bed", "desk", "kitchen", "bathroom"]],
		"market": [["dining", "dining", "kitchen", "counter"]],
		"laundry": [["washer", "washer", "folding", "shelf"]],
		"clinic": [["counter", "desk", "bed", "bed"], ["bed", "bed", "bed", "cabinet"]],
		"power": [["generator", "generator", "generator", "generator"], ["desk", "generator", "cabinet", "desk"]]
	}
	var names = {
		"police": ["接警大厅", "侦查办公室", "证物与值班层"], "warehouse": ["汽修车间与物资仓"],
		"apartments": ["街角便利店与物业", "家庭公寓", "合租公寓", "顶层住户"], "market": ["餐厅 · 堂食与后厨"], "laundry": ["自助洗衣与布草间"],
		"clinic": ["药房与急诊", "住院护理"], "power": ["变压设备层", "供电控制室"]
	}
	var kinds: Array = configurations[b.type][mini(floor_index, configurations[b.type].size() - 1)]
	var rooms: Array = []
	var room_index = 0
	for side in [-1.0, 1.0]:
		var room_width = (half_width + left_divider if side < 0 else half_width - right_divider) if partitioned else half_width - 2.0
		var center_x = ((-half_width + left_divider) * 0.5 if side < 0 else (half_width + right_divider) * 0.5) if partitioned else side * half_width * 0.66
		for row in [-1.0, 1.0]:
			var kind: String = kinds[room_index]
			room_index += 1
			var room_rect=Rect2(b.pos+Vector2(center_x-room_width/2,row*half_depth/2-half_depth/2+0.35),Vector2(room_width,half_depth-0.7))
			rooms.append({"rect":room_rect,"kind":kind,"name":room_name(kind,b.type)})
			var depth = 2.8 if kind in ["bed", "generator", "kitchen", "bathroom"] else 1.7
			depth = minf(depth, half_depth * 0.42)
			var width = minf(2.7 if kind in ["bed", "generator"] else 3.2, room_width - 1.8)
			width = maxf(width, 1.1)
			var size = Vector2(width, depth)
			var row_z: float = row * (half_depth * 0.53 + (0.25 if floor_index % 2 else 0.0))
			if b.type == "power": row_z = row * maxf(absf(row_z), 3.5 + depth * 0.5)
			var p = b.pos + Vector2(center_x, row_z)
			furniture.append({"kind": kind, "pos": p, "size": size, "rotation": PI if floor_index % 2 and kind == "desk" else 0.0, "height": 0.9 if kind in ["bed", "sofa"] else 1.8 if kind in ["cabinet", "shelf", "workbench"] else 1.3})
			obstacles.append(Rect2(p - size * 0.5, size))
			# Secondary furniture leaves the centre corridor and door approaches clear.
			if half_depth>=6.5:
				var aux_kind="dining" if kind in ["sofa","kitchen"] else "desk" if kind=="bed" else "shelf" if kind in ["generator","shelf"] else "bench"
				var aux_size=Vector2(minf(1.6,room_width-1.3),0.9)
				var aux_pos=b.pos+Vector2(center_x,row*(half_depth-2.1))
				if absf(aux_pos.y-p.y)>(depth+aux_size.y)*0.5+0.6:
					furniture.append({"kind":aux_kind,"pos":aux_pos,"size":aux_size,"rotation":0.0,"height":0.9})
					obstacles.append(Rect2(aux_pos-aux_size/2,aux_size))
		var cabinet_pos = b.pos + Vector2(side * (half_width - 0.75), side * 1.8)
		furniture.append({"kind": "cabinet", "pos": cabinet_pos, "size": Vector2(0.7, 2.0), "rotation": 0.0, "height": 1.8})
		obstacles.append(Rect2(cabinet_pos - Vector2(0.35, 1.0), Vector2(0.7, 2.0)))
	if partitioned:
		# Room doors remain wide enough for both narrow apartments and short police floors.
		var door_far = minf(6.0, half_depth - 1.2)
		for wall_x in [left_divider, right_divider]:
			for span in [Vector2(-half_depth + 0.35, -door_far), Vector2(-3.0, 3.0), Vector2(door_far, half_depth - 0.35)]:
				if span.y > span.x:
					walls.append(Rect2(b.pos + Vector2(wall_x - 0.1, span.x), Vector2(0.2, span.y - span.x)))
		walls.append(Rect2(b.pos + Vector2(-half_width + 0.35, -0.1), Vector2(half_width + left_divider - 0.35, 0.2)))
		walls.append(Rect2(b.pos + Vector2(right_divider, -0.1), Vector2(half_width - right_divider - 0.35, 0.2)))
		obstacles.append_array(walls)
	for i in range(furniture.size()):
		var item=furniture[i]
		if item.kind=="kitchen":item.height=2.4
		item.id="%s/%d/%d" % [b.id,floor_index,i]
		item.label=room_name(item.kind,b.type)
		item.action="search" if item.kind in ["cabinet","shelf","kitchen","counter","folding","washer","desk","generator","workbench"] else ""
	return {"rooms":rooms,"floor": floor_index, "height": floor_index * FLOOR_HEIGHT,
		"floor_name": names[b.type][mini(floor_index, names[b.type].size() - 1)],
		"furniture": furniture, "obstacles": obstacles, "walls": walls,
		"stair_bottom": b.pos + Vector2(3.4, -3.0),
		"stair_top": b.pos + Vector2(3.4, 3.0),
		"stair_void": Rect2(b.pos + Vector2(2.5, -2.7), Vector2(1.8, 5.4)),
		"stair_width": 1.8, "corridor": Rect2(b.pos - Vector2(2.0, half_depth), Vector2(4.0, b.size.y))}

static func create_buildings() -> Array:
	var specs = [
		["police", "第七区警署", "police", Vector2(16, 24), Vector2(20, 16), 3, Color("647b86")],
		["warehouse", "北岸汽修物资仓", "warehouse", Vector2(48, 24), Vector2(24, 12), 1, Color("a68e68")],
		["apartments", "滨河公寓", "apartments", Vector2(80, 24), Vector2(16, 24), 4, Color("947a6c")],
		["market", "桥街餐厅", "market", Vector2(16, 64), Vector2(24, 14), 1, Color("82936d")],
		["clinic", "圣安医疗站", "clinic", Vector2(48, 64), Vector2(18, 18), 2, Color("c2c3b7")],
		["power", "北岸变电站", "power", Vector2(80, 64), Vector2(12, 16), 2, Color("87919a")],
		["laundry", "蓝湾自助洗衣", "laundry", Vector2(48, 8), Vector2(16, 8), 1, Color("71989a")]
	]
	var result: Array = []
	for spec in specs:
		var pos: Vector2 = spec[3]
		var size: Vector2 = spec[4]
		var upper: bool = pos.y < 44
		var front: float = 1.0 if upper else -1.0
		var door = pos + Vector2(0, front * (size.y * 0.5 + 2.0))
		var slots: Array[Vector2] = []
		for side in [front, -front]:
			var edge := size.x * 0.5 - 1.5
			var inner := 2.0 if spec[2] in ["apartments", "police", "clinic"] else edge / 3.0
			for x_offset in [-edge, -inner, inner, edge]:
				slots.append(pos + Vector2(x_offset, side * (size.y * 0.5 - 0.65)))
		result.append({
			"id": spec[0], "name": spec[1], "type": spec[2], "pos": pos,
			"size": size, "floors": spec[5], "color": spec[6], "door": door,
			"exit": door + Vector2(4, front * 1.5), "slots": slots,
			"hp": 420.0 if spec[0] == "police" else 320.0, "max_hp": 420.0 if spec[0] == "police" else 320.0,
			"supply": 360 if spec[0] == "warehouse" else 160 if spec[0] == "market" else 0,
			"secured": spec[0] == "police" or spec[0] == "warehouse", "garrison_ids": [],
			"capture": 0.0, "capacity": 8, "door_side": front,
			"civilians": 12 if spec[0] == "apartments" else 6 if spec[0] == "market" else 0,
			"rescued": false, "attack_flash": 0.0,
			"door_hp": 150.0 if spec[0] == "police" else 110.0, "door_max_hp": 150.0 if spec[0] == "police" else 110.0, "breached": false
		})
	return result

static func squad_specs() -> Array:
	return [
		{"id": "alpha", "name": "阿尔法 · 步枪队", "role": "rifle", "color": Color("80b6c4"), "pos": Vector2(16, 43), "hp": 100.0, "mag": 30, "reserve": 90, "damage": 15.0, "interval": 0.46, "range": 23.0, "speed": 4.8},
		{"id": "bravo", "name": "布拉沃 · 火力组", "role": "support", "color": Color("d5b779"), "pos": Vector2(29, 44), "hp": 110.0, "mag": 50, "reserve": 150, "damage": 13.0, "interval": 0.25, "range": 27.0, "speed": 4.2},
		{"id": "charlie", "name": "查理 · 医疗组", "role": "medic", "color": Color("95c5a1"), "pos": Vector2(43, 44), "hp": 90.0, "mag": 24, "reserve": 72, "damage": 11.0, "interval": 0.55, "range": 21.0, "speed": 5.0},
		{"id": "delta", "name": "德尔塔 · 工程组", "role": "engineer", "color": Color("c59b77"), "pos": Vector2(59, 44), "hp": 100.0, "mag": 24, "reserve": 72, "damage": 14.0, "interval": 0.58, "range": 23.0, "speed": 4.7}
	]

static func room_name(kind: String, business="") -> String:
	return {"bed":"住院床位" if business=="clinic" else "卧室", "sofa":"起居室", "kitchen":"后厨备餐区", "bathroom":"洗手间", "cabinet":"储物柜", "desk":"工作台", "shelf":"物资货架", "generator":"配电设备", "workbench":"汽修工作台", "counter":"药品柜台" if business=="clinic" else "收银与储物", "dining":"用餐区", "washer":"洗衣机组", "folding":"布草折衣台", "bench":"等候座椅"}.get(kind,"室内设施")

static func food_cart() -> Dictionary:
	return {"pos":Vector2(14,51.4),"size":Vector2(4.6,1.9)}

static func civilian_spawns() -> Array:
	return [Vector2(30,12),Vector2(34,22),Vector2(62,14),Vector2(66,31),Vector2(12,40),Vector2(24,49),Vector2(41,47),Vector2(58,40),Vector2(70,49),Vector2(90,46),Vector2(62,74),Vector2(34,73)]

static func _restaurant_layout(b: Dictionary) -> Dictionary:
	var room_scale:Vector2=b.size/Vector2(24,14)
	var furniture: Array[Dictionary]=[]
	var obstacles: Array[Rect2]=[]
	var walls: Array[Rect2]=[]
	for x in [-9.0,-5.2]:
		for z in [-3.8,0.0,3.8]:
			furniture.append({"kind":"dining","pos":b.pos+Vector2(x,z),"size":Vector2(2.65,2.0),"height":0.85,"rotation":0.0})
	for z in [-3.6,3.6]:
		furniture.append({"kind":"kitchen","pos":b.pos+Vector2(8.0,z),"size":Vector2(3.5,2.0),"height":1.3,"rotation":0.0})
	furniture.append({"kind":"counter","pos":b.pos+Vector2(5.2,0),"size":Vector2(2.0,2.4),"height":1.0,"rotation":0.0})
	furniture.append({"kind":"shelf","pos":b.pos+Vector2(10.8,0),"size":Vector2(0.8,2.6),"height":1.8,"rotation":0.0})
	for z in [-6.5,2.2]:walls.append(Rect2(b.pos+Vector2(2.7,z),Vector2(0.2,4.3)))
	for i in range(walls.size()):walls[i]=Rect2(b.pos+(walls[i].position-b.pos)*room_scale,walls[i].size*room_scale)
	for i in range(furniture.size()):
		var item=furniture[i]
		if item.kind=="kitchen":item.height=2.4
		item.pos=b.pos+(item.pos-b.pos)*room_scale
		item.size*=room_scale
		item.id="%s/0/%d"%[b.id,i]
		item.label=room_name(item.kind,b.type)
		item.action="search" if item.kind!="dining" else ""
		obstacles.append(Rect2(item.pos-item.size/2,item.size))
	obstacles.append_array(walls)
	return {"floor":0,"height":0.0,"floor_name":"桥街餐厅 · 堂食 / 后厨", "furniture":furniture,"obstacles":obstacles,"walls":walls,
		"rooms":[{"rect":Rect2(b.pos+Vector2(-11.6,-6.6)*room_scale,Vector2(8.7,13.2)*room_scale),"kind":"dining","name":"堂食区"},{"rect":Rect2(b.pos+Vector2(2.9,-6.6)*room_scale,Vector2(8.7,13.2)*room_scale),"kind":"kitchen","name":"后厨 / 食品库"}],
		"stair_bottom":b.pos+Vector2(3.4,-3),"stair_top":b.pos+Vector2(3.4,3),"stair_void":Rect2(b.pos+Vector2(2.5,-2.7),Vector2(1.8,5.4)),"stair_width":1.8,"corridor":Rect2(b.pos+Vector2(-2.6,-7),Vector2(5.2,14))}
