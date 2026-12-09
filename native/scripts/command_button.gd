extends Button
# Small action glyphs, drawn locally and paired with a readable label and key.
var action=""
var caption=""
var key_label=""
func configure(kind,label,key):
	action=kind;caption=label;key_label=key
	custom_minimum_size=Vector2(58,48)
	focus_mode=Control.FOCUS_NONE
	tooltip_text=label+(" · "+key if key!="" else "")
func _draw():
	var c=Color("ddd8c7") if not disabled else Color("67706d")
	var p=Vector2(size.x/2,16)
	var w=1.5
	match action:
		"move":
			draw_line(p+Vector2(-9,5),p+Vector2(8,-5),c,w)
			draw_polyline(PackedVector2Array([p+Vector2(0,-5),p+Vector2(8,-5),p+Vector2(6,3)]),c,w)
		"attack_move":
			draw_arc(p,7,0,TAU,16,c,w)
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:draw_line(p+d*4,p+d*11,c,w)
		"garrison":
			draw_rect(Rect2(p-Vector2(8,8),Vector2(16,16)),c,false,w)
			draw_line(p+Vector2(-8,0),p+Vector2(8,0),c,w)
			draw_line(p+Vector2(0,-8),p+Vector2(0,8),c,w)
		"hold":
			draw_polyline(PackedVector2Array([p+Vector2(-8,-8),p+Vector2(8,-8),p+Vector2(7,4),p+Vector2(0,10),p+Vector2(-7,4),p+Vector2(-8,-8)]),c,w)
		"retreat":
			draw_polyline(PackedVector2Array([p+Vector2(8,7),p+Vector2(8,-4),p+Vector2(-8,-4),p+Vector2(-2,-9),p+Vector2(-8,-4),p+Vector2(-2,2)]),c,w)
		"heal":
			draw_line(p+Vector2(-8,0),p+Vector2(8,0),c,5)
			draw_line(p+Vector2(0,-8),p+Vector2(0,8),c,5)
		"resupply":
			draw_rect(Rect2(p-Vector2(9,7),Vector2(18,14)),c,false,w)
			for x in [-4,0,4]:draw_line(p+Vector2(x,-4),p+Vector2(x,4),c,2)
		"repair":
			draw_line(p+Vector2(-7,8),p+Vector2(5,-4),c,3)
			draw_arc(p+Vector2(5,-5),5,0.0,PI*1.45,12,c,w)
		"grenade":
			draw_circle(p+Vector2(0,2),7,c,false,w)
			draw_line(p+Vector2(-2,-5),p+Vector2(2,-9),c,w)
			draw_line(p+Vector2(2,-9),p+Vector2(7,-6),c,w)
	var font=get_theme_default_font()
	draw_string(font,Vector2(0,size.y-6),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,11,c)
	if key_label!="":draw_string(font,Vector2(size.x-13,11),key_label,HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("90998e"))
