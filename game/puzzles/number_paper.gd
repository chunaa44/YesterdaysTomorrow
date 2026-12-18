extends BaseButton
## The same blank reverse is used in the room, inventory and poster.
const DIGITS := [
	[], [4, 12, 4, 4, 4, 4, 14], [14, 17, 1, 2, 4, 8, 31],
	[30, 1, 1, 14, 1, 1, 30], [2, 6, 10, 18, 31, 2, 2],
	[31, 16, 16, 30, 1, 1, 30], [6, 8, 16, 30, 17, 17, 14]
]
var number := 0
var selected := false

func _init() -> void:
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func update_face(value: int, active := false) -> void:
	number = value
	selected = active
	queue_redraw()

func _draw() -> void:
	var hover := is_hovered() and number != 1
	var edge := Color("ecae51") if selected else Color("443842")
	if hover and not selected:
		edge = Color("ad8455")
	var border := maxf(2, roundf(size.x * 0.022))
	var face := Rect2(Vector2.ZERO, size)
	draw_rect(face, edge)
	if number == 0:
		draw_rect(face.grow(-border), Color("8a796f") if hover else Color("716660"))
		return
	draw_rect(face.grow(-border), Color("fff5d6") if selected else Color("fffdf5"))
	var fold := border * 3
	draw_colored_polygon(PackedVector2Array([Vector2(size.x-border, size.y-fold-border),
		size-Vector2.ONE*border, Vector2(size.x-fold-border, size.y-border)]), Color("d9cfbd"))
	var unit := maxf(2, floorf(minf(size.x, size.y) / 15.0))
	var origin := ((size - Vector2(5, 7) * unit) * 0.5).round()
	for y in 7:
		for x in 5:
			if DIGITS[number][y] & (16 >> x):
				draw_rect(Rect2(origin + Vector2(x, y) * unit, Vector2.ONE * unit), Color("413945"))
	if number == 1:
		var pin := Vector2(size.x * 0.5, border * 2.8).round()
		draw_rect(Rect2(pin - Vector2.ONE * border * 1.6, Vector2.ONE * border * 3.2), Color("713738"))
		draw_rect(Rect2(pin - Vector2.ONE * border, Vector2.ONE * border * 2), Color("e27050"))
