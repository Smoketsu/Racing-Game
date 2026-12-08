extends Control
## A small drawn picture of an item, for the HUD and the Item button. Set `item` to an item's name, or "" for nothing.

var item := "":
	set(v):
		item = v
		queue_redraw()


func _draw() -> void:
	if item == "":
		return
	var c := size / 2.0  # middle of the icon
	var r := minf(size.x, size.y) * 0.42  # its radius
	var dark := Color("3a2a1a")
	match item:
		"catnip":  # a sprig: two green leaves on a stem
			draw_line(c + Vector2(0, r), c - Vector2(0, r * 0.2), Color("5d8a3a"), r * 0.16)
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c, c + Vector2(side * r, -r * 0.3), c + Vector2(side * r * 0.5, -r)]), Color("88b04b"))
		"yarn":  # a pink ball with strands across it
			draw_circle(c, r, Color("f06292"))
			for k in [-0.5, 0.0, 0.5]:
				draw_arc(c + Vector2(0, k * r * 2.2), r * 1.1, -2.4 if k >= 0 else 0.7, -0.7 if k >= 0 else 2.4, 12, Color("fce4ec"), r * 0.1)
		"boxfort":  # a cardboard box with its flaps open
			draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.3), Vector2(r * 1.6, r * 1.2)), Color("c9995c"))
			draw_line(c + Vector2(-r * 0.8, -r * 0.3), c + Vector2(-r * 1.1, -r * 0.9), Color("a67c45"), r * 0.2)
			draw_line(c + Vector2(r * 0.8, -r * 0.3), c + Vector2(r * 1.1, -r * 0.9), Color("a67c45"), r * 0.2)
		"hairball":  # a brown blob with eyes
			draw_circle(c, r * 0.9, Color("8d6e63"))
			draw_circle(c + Vector2(-r * 0.5, r * 0.4), r * 0.45, Color("8d6e63"))
			for side in [-1.0, 1.0]:
				draw_circle(c + Vector2(side * r * 0.3, -r * 0.15), r * 0.18, Color.WHITE)
				draw_circle(c + Vector2(side * r * 0.3, -r * 0.15), r * 0.08, dark)
		"cucumber":  # a green capsule on a slant
			draw_line(c + Vector2(-r * 0.7, r * 0.5), c + Vector2(r * 0.7, -r * 0.5), Color("558b2f"), r * 0.75)
			draw_circle(c + Vector2(-r * 0.7, r * 0.5), r * 0.37, Color("558b2f"))
			draw_circle(c + Vector2(r * 0.7, -r * 0.5), r * 0.37, Color("558b2f"))
			draw_line(c + Vector2(-r * 0.5, r * 0.2), c + Vector2(r * 0.4, -r * 0.45), Color("9ccc65"), r * 0.12)
		"laser":  # a red dot with rays
			for k in 8:
				var ray := Vector2.from_angle(k * TAU / 8.0)
				draw_line(c + ray * r * 0.55, c + ray * r, Color("ff8a80"), r * 0.12)
			draw_circle(c, r * 0.4, Color("ff1744"))
		"spray":  # a blue spray bottle with droplets
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.2), Vector2(r * 0.9, r * 1.2)), Color("42a5f5"))
			draw_rect(Rect2(c + Vector2(-r * 0.4, -r * 0.8), Vector2(r * 0.8, r * 0.6)), Color("1e88e5"))
			for k in 3:
				draw_circle(c + Vector2(r * (0.7 + 0.15 * k), -r * (0.75 - 0.3 * k)), r * 0.1, Color("b3e5fc"))
		"zoomies":  # a yellow lightning bolt
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
				c + Vector2(-r * 0.3, r), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), Color("ffd23f"))
