extends Button
## One transparent hit target for all three directions.
func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var angle := 0.0
	match get_meta("intent"):
		"left": angle = PI * 0.5
		"right": angle = -PI * 0.5
	var active := is_hovered() or button_pressed
	var center := size * 0.5
	var offset := Vector2.DOWN.rotated(angle) * (4 if active else 0)
	var points := PackedVector2Array()
	for p in [Vector2(-18, -8), Vector2(0, 8), Vector2(18, -8)]:
		points.append(center + p.rotated(angle) + offset)
	draw_polyline(points, Color(0.13, 0.09, 0.16, 0.82), 10, true)
	draw_polyline(points, Color("ffce76") if active else Color("ffefd2"), 5, true)
