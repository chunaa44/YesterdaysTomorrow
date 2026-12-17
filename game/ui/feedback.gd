extends Label

var fade: Tween

func dismiss() -> void:
	if fade:
		fade.kill()
	hide()
	text = ""

func display(reason: String, target: Rect2) -> void:
	dismiss()
	if reason.is_empty():
		return
	text = reason
	reset_size()
	position.x = clampf(target.get_center().x - size.x / 2, 16, 1264 - size.x)
	position.y = maxf(18, target.position.y - size.y - 33)
	modulate.a = 0
	show()
	fade = create_tween()
	fade.tween_property(self, "modulate:a", 1.0, 0.12)
	fade.tween_interval(1.75)
	fade.tween_property(self, "modulate:a", 0.0, 0.35)
	fade.tween_callback(hide)
