extends Node2D

var controller
var font = SystemFont.new()

func _ready():
	z_index=60
	font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","Arial"])

func _process(_dt):
	queue_redraw()

func _draw():
	if controller==null or controller.hud==null or controller.hud.modal_open: return
	var markers=controller.room_markers()
	var hover=controller.room_marker_at(get_viewport().get_mouse_position())
	for marker in markers:
		if controller.camera.is_position_behind(marker.world): continue
		var p=controller.camera.unproject_position(marker.world)
		if not get_viewport_rect().grow(-30).has_point(p): continue
		var highlighted=not hover.is_empty() and marker.id==hover.id
		if controller.camera_mode=="close" and not highlighted: continue
		var color=Color("d2b47a") if highlighted else Color("c6c2b2")
		var ink=Color(0.07,0.09,0.09,0.86)
		if marker.kind=="object":
			if not highlighted:continue
			draw_circle(p,7,ink)
			draw_circle(p,5,color,false,1.2)
		elif marker.kind=="window":
			for side in [-1,1]:
				draw_line(p+Vector2(side*5,-4),p+Vector2(side*5,4),ink,3)
				draw_line(p+Vector2(side*5,4),p+Vector2(side*2,4),ink,3)
				draw_line(p+Vector2(side*5,-4),p+Vector2(side*5,4),color,1)
				draw_line(p+Vector2(side*5,4),p+Vector2(side*2,4),color,1)
		else:
			var extent=font.get_string_size(marker.symbol,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
			draw_rect(Rect2(p+Vector2(-13,-12),Vector2(extent.x+6,19)),ink)
			draw_string(font,p+Vector2(-10,3),marker.symbol,HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
		if highlighted:
			var text=marker.label+" · 右键"
			var size=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
			var rect=Rect2(p+Vector2(12,-size.y/2-4),size+Vector2(12,8))
			draw_rect(rect,Color(0.07,0.08,0.08,0.92))
			draw_string(font,rect.position+Vector2(6,17),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("e0d8c7"))
