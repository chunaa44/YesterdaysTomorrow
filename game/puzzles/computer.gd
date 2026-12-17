extends Control

const Progress = preload("res://core/progress.gd")
const WALLPAPER = preload("res://assets/adult/study/wallpaper.png")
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
	$Keypad.modulate.a = 1.0 if state.night else 0.48
	$Recording.visible = state.computer
	queue_redraw()

func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	draw_rect(screen.grow(14), BEZEL)
	draw_rect(screen.grow(6), Color("#363d4c"))
	draw_texture_rect(WALLPAPER, screen, false)
	if $Recording.visible:
		return
	# A small padlock and one slot per code digit.
	draw_rect(Rect2(465, 46, 30, 23), GOLD, false, 6)
	draw_rect(Rect2(457, 62, 46, 32), GOLD)
	draw_rect(Rect2(476, 71, 8, 12), BEZEL)
	var count := Progress.PIN.length()
	for i in count:
		var x := (size.x - count * 74) * 0.5 + i * 74
		var ink := MINT if i == digits.length() else Color("#829abc")
		draw_rect(Rect2(x + 9, 163, 56, 5), ink)
		if i < digits.length():
			draw_string(get_theme_default_font(), Vector2(x, 152), digits[i], HORIZONTAL_ALIGNMENT_CENTER, 74, 38, GOLD)
