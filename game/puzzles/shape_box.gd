extends Control

const Progress = preload("res://core/progress.gd")
var opening: Tween
var opened := false

func refresh(state: Progress, adult: bool) -> void:
	$Lid/Cross.visible = state.adult_cross_set if adult else state.cross_set
	$Lid/Ring.visible = state.adult_ring_set if adult else state.ring_set
	var unlocked := state.box_open()
	$Key.visible = unlocked and not state.has_key(adult)
	if opened == unlocked:
		return
	opened = unlocked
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
