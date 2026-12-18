extends Control
## Shared by the two shelves. The clue repeats until the partner answers.
var moving := -1
var motion: Tween
var resting_y: float

func show_clue(index: int) -> void:
	if moving == index:
		return
	if motion:
		motion.kill()
		get_node("Book%d" % moving).position.y = resting_y
		motion = null
	moving = index
	if moving < 0:
		return
	var book := get_node("Book%d" % moving) as TextureButton
	resting_y = book.position.y
	motion = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	motion.tween_property(book, "position:y", resting_y - 15, 0.27)
	motion.tween_interval(0.38)
	motion.tween_property(book, "position:y", resting_y, 0.29)
	motion.tween_interval(0.55)
