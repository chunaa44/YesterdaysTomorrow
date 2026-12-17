extends Control

const Progress = preload("res://core/progress.gd")
var opening: Tween
var opened := false

func refresh(state: Progress) -> void:
	$Lid/Cross.visible = state.cross_set
	$Lid/Ring.visible = state.ring_set
	$Key.visible = state.box_open() and not state.key
	if opened == state.box_open():
		return
	opened = state.box_open()
	if opening:
		opening.kill()
	$Lid.show()
	$Lid.scale.y = 1.0
	$Key.disabled = opened
	if opened:
		opening = create_tween().set_trans(Tween.TRANS_SINE)
		opening.tween_interval(0.35)
		opening.tween_property($Lid, "scale:y", 0.01, 0.36)
		opening.tween_callback($Lid.hide)
		opening.tween_callback($Key.set_disabled.bind(false))
