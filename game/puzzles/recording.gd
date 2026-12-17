extends Button
## Show playback progress without revealing which of the two pitches is playing.
const Progress = preload("res://core/progress.gd")
const MINT := Color("#93efda")
const GOLD := Color("#ffe19a")
const DARK := Color("#101b32")
var beat := -1:
	set(value):
		beat = value
		queue_redraw()

func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _draw() -> void:
	# The reels turn in step with the recording.
	draw_set_transform(Vector2(100, -214), 0, Vector2(5, 5))
	draw_rect(Rect2(1, 1, 58, 35), DARK)
	draw_rect(Rect2(1, 0, 58, 34), MINT)
	draw_rect(Rect2(0, 1, 60, 32), MINT)
	draw_rect(Rect2(4, 4, 52, 21), Color("#30607a"))
	draw_rect(Rect2(4, 4, 52, 4), GOLD)
	draw_rect(Rect2(10, 11, 40, 11), DARK)
	draw_rect(Rect2(23, 14, 14, 5), Color("#517796"))
	draw_rect(Rect2(14, 28, 32, 6), Color("#30607a"))
	for x in [16, 44]:
		draw_rect(Rect2(x-4, 14, 8, 5), GOLD)
		draw_rect(Rect2(x-3, 13, 6, 7), GOLD)
		draw_rect(Rect2(x-1, 15, 2, 3), DARK)
		if beat in [1, 3]:
			draw_rect(Rect2(x-3, 16, 6, 1), DARK)
		else:
			draw_rect(Rect2(x-1, 13, 2, 7), DARK)
	draw_set_transform(Vector2.ZERO)
	var ink := GOLD if is_hovered() else Color("#f1aa57")
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#213c62"))
	draw_rect(Rect2(0, size.y - 6, size.x, 6), DARK)
	draw_circle(Vector2(72, 63), 39, ink)
	draw_colored_polygon(PackedVector2Array([Vector2(62,44), Vector2(62,82), Vector2(91,63)]), DARK)
	var spacing := 335.0 / Progress.MELODY.size()
	for i in Progress.MELODY.size():
		var color := GOLD if i == beat else MINT
		for j in 5:
			var h: int = [16, 36, 62, 42, 22][j]
			draw_rect(Rect2(143 + spacing*i + 11*j, 63 - h/2.0, 7, h), color)
