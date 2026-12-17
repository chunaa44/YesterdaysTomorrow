extends Button
## A replay control. The display follows the beat without disclosing the pitches.
var beat := -1:
	set(value):
		beat = value
		queue_redraw()

func _draw() -> void:
	var ink := Color("#f8ca78") if is_hovered() else Color("#f1aa57")
	draw_rect(Rect2(Vector2.ZERO, size), Color("#192136"))
	draw_rect(Rect2(0, size.y - 6, size.x, 6), Color("#0f1424"))
	draw_circle(Vector2(72, 63), 39, ink)
	draw_colored_polygon(PackedVector2Array([Vector2(62,44), Vector2(62,82), Vector2(91,63)]), Color("#22263c"))
	for i in range(5):
		var color := ink if i == beat else Color("#86daca")
		for j in range(5):
			var h: int = [16, 36, 62, 42, 22][j]
			draw_rect(Rect2(143 + 67*i + 11*j, 63 - h/2.0, 7, h), color)
