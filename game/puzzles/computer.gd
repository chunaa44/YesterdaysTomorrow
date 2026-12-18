extends Control

const Progress = preload("res://core/progress.gd")
const WALLPAPER = preload("res://assets/adult/study/wallpaper.png")
const CHEST = preload("res://assets/adult/library/chest.png")
const LID = preload("res://assets/adult/library/chest_lid.png")
const MINT := Color("#93efda")
const GOLD := Color("#ffe19a")
const BEZEL := Color("#191d2a")
var digits := ""
var zoom: Tween

func open_from(screen: Control) -> void:
	if zoom:
		zoom.kill()
	position = screen.global_position
	scale = screen.size / size
	zoom = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	zoom.tween_property(self, "position", Vector2(160, 61), 0.24)
	zoom.tween_property(self, "scale", Vector2.ONE, 0.24)

func refresh(state: Progress) -> void:
	digits = state.digits
	$Keypad.visible = not state.computer
	$Recording.visible = state.computer
	queue_redraw()

func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	draw_rect(screen.grow(14), BEZEL)
	draw_rect(screen.grow(6), Color("#363d4c"))
	draw_texture_rect(WALLPAPER, screen, false)
	if $Recording.visible:
		draw_rect(Rect2(330, 447, 300, 66), Color("#101b32"))
		draw_rect(Rect2(331, 448, 298, 64), GOLD, false, 2)
		draw_texture_rect(LID, Rect2(350, 458, 96, 11), false)
		draw_texture_rect(CHEST, Rect2(351, 469, 94, 32), false)
		for i in Progress.CHEST_CODE.length():
			draw_string(get_theme_default_font(), Vector2(463 + 36*i, 493), Progress.CHEST_CODE[i], HORIZONTAL_ALIGNMENT_CENTER, 36, 36, GOLD)
		return
	# A small padlock and one slot per code digit.
	draw_rect(Rect2(465, 46, 30, 23), GOLD, false, 6)
	draw_rect(Rect2(457, 62, 46, 32), GOLD)
	draw_rect(Rect2(476, 71, 8, 12), BEZEL)
	var count := Progress.ORDER.size()
	for i in count:
		var x := (size.x - count * 74) * 0.5 + i * 74
		var ink := MINT if i == digits.length() else Color("#829abc")
		draw_rect(Rect2(x + 9, 163, 56, 5), ink)
		if i < digits.length():
			draw_string(get_theme_default_font(), Vector2(x, 152), digits[i], HORIZONTAL_ALIGNMENT_CENTER, 74, 38, GOLD)
