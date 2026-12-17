extends Control

const Progress = preload("res://core/progress.gd")
const LED := Color("#94ffcf")
const SEGMENTS := [
	Rect2(1, 0, 4, 1), Rect2(5, 1, 1, 4), Rect2(5, 6, 1, 4),
	Rect2(1, 10, 4, 1), Rect2(0, 6, 1, 4), Rect2(0, 1, 1, 4), Rect2(1, 5, 4, 1)
]
const DIGITS := [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]

func _draw() -> void:
	var time := "%d:%02d" % [Progress.TARGET_HOUR, Progress.TARGET_TICK * 5]
	var width := (time.length() - 1) * 8 + 1
	draw_set_transform((size - Vector2(width, 11) * 3) * 0.5, 0.0, Vector2(3, 3))
	var x := 0
	for character in time:
		if character == ":":
			for y in [3, 7]:
				draw_rect(Rect2(x, y, 1, 1), LED)
			x += 3
		else:
			for i in SEGMENTS.size():
				if DIGITS[int(character)] & (1 << i):
					var segment: Rect2 = SEGMENTS[i]
					segment.position.x += x
					draw_rect(segment, LED)
			x += 8
