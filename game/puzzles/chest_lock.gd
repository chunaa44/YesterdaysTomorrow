extends Control

const Progress = preload("res://core/progress.gd")
const FRONT = preload("res://assets/adult/library/chest.png")
const TOP = preload("res://assets/adult/library/chest_lid.png")
const DARK := Color("#19181f")
const BRASS := Color("#cea861")
signal unlocked
signal cue(sound: StringName)
var state: Progress
var wheels := [0, 0, 0, 0]
var caret := 0

func _ready() -> void:
	for i in 4:
		for direction in [-1, 1]:
			var button := Button.new()
			button.name = ("Up" if direction == 1 else "Down") + str(i)
			button.flat = true
			button.focus_mode = FOCUS_NONE
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			button.position = Vector2(204 + 80*i, 75 if direction == 1 else 180)
			button.size = Vector2(72, 105)
			button.pressed.connect(_turn.bind(i, direction))
			add_child(button)

func refresh(progress: Progress) -> void:
	if state != progress:
		wheels.fill(0)
		state = progress
		caret = 0
	queue_redraw()

func _turn(index: int, step: int) -> void:
	cue.emit(&"tick")
	wheels[index] = posmod(wheels[index] + step, 10)
	caret = 0
	_check()

func type_key(value: int) -> void:
	if value < 0:
		caret = maxi(0, caret-1)
		wheels[caret] = 0
	else:
		wheels[caret] = value
		caret = (caret + 1) % 4
	_check()
	if not state.chest_open:
		cue.emit(&"error" if value >= 0 and caret == 0 else &"tick")

func _check() -> void:
	queue_redraw()
	state.try_chest("".join(wheels))
	if state.chest_open:
		unlocked.emit()

func _draw() -> void:
	draw_texture_rect(TOP, Rect2(0, 16, 720, 78), false)
	draw_texture_rect(FRONT, Rect2(6, 86, 708, 246), false)
	draw_rect(Rect2(174, 62, 372, 230), DARK)
	draw_rect(Rect2(182, 70, 356, 214), BRASS)
	draw_rect(Rect2(188, 76, 344, 202), Color("#58463b"))
	for i in 4:
		var x := 240 + 80*i
		draw_rect(Rect2(x-35, 123, 70, 104), DARK)
		draw_rect(Rect2(x-30, 128, 60, 94), Color("#fff1c4") if i == caret else Color("#e8cf94"))
		draw_string(get_theme_default_font(), Vector2(x-32,195), str(wheels[i]), HORIZONTAL_ALIGNMENT_CENTER, 64, 55, DARK)
		for direction in [-1, 1]:
			var c := Vector2(x, 103 if direction == 1 else 251)
			draw_colored_polygon(PackedVector2Array([c+Vector2(-15,8*direction),c+Vector2(0,-9*direction),c+Vector2(15,8*direction)]), Color("#ffdf94"))
