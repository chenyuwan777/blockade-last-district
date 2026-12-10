extends Control
## Stencilled quarantine marker. The red lamp is fed by actual nearby threats.
var contacts := 0:
	set(value):
		contacts = value
		queue_redraw()

func _init():
	custom_minimum_size = Vector2(32,32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw():
	var ink = Color("c69763") if contacts == 0 else Color("d88b72")
	var center = Vector2(16,16)
	draw_circle(center,13,Color(0.10,0.12,0.12,0.9))
	# Three broken rings, rather than a font-dependent emoji.
	for index in range(3):
		var angle = -PI/2 + index*TAU/3
		var lobe = center + Vector2.from_angle(angle)*5.4
		draw_arc(lobe,6.2,angle+0.55,angle+TAU-0.55,24,ink,1.5,true)
	draw_circle(center,2.3,ink)
	draw_line(Vector2(2,30),Vector2(11,30),ink,1)
	draw_line(Vector2(21,30),Vector2(30,30),ink,1)
