extends Control

const Progress = preload("res://core/progress.gd")

signal book_dropped(book: int, slot: int)

var resting_y: Array[float] = []
var motions: Dictionary = {}
var raised := -1
var last_state: Progress

func _ready() -> void:
	for i in range(8):
		resting_y.append($Books.get_node("Book%d" % i).position.y)
	for i in Progress.MISSING_BOOKS:
		var gap := $Books.get_node("Gap%d" % i) as TextureButton
		gap.set_drag_forwarding(Callable(), _accepts_book, _drop_book.bind(i))

func _accepts_book(_point: Vector2, data: Variant) -> bool:
	return data is int and data in Progress.MISSING_BOOKS

func _drop_book(_point: Vector2, data: Variant, slot: int) -> void:
	book_dropped.emit(data, slot)

func refresh(state: Progress) -> void:
	if last_state != state:
		for motion in motions.values():
			motion.kill()
		motions.clear()
		for i in range(resting_y.size()):
			$Books.get_node("Book%d" % i).position.y = resting_y[i]
		raised = -1
		last_state = state
	for i in Progress.MISSING_BOOKS:
		var filled: bool = i in state.returned_books
		$Books.get_node("Book%d" % i).visible = filled
		$Books.get_node("Gap%d" % i).visible = not filled
	$Ring.visible = state.shelf_complete() and not state.ring_taken
	if raised != state.raised_spine:
		if raised >= 0:
			_move(raised, 0)
		raised = state.raised_spine
		if raised >= 0:
			_move(raised, 15)

func _move(index: int, lift: float, delay := 0.0) -> Tween:
	if motions.has(index):
		motions[index].kill()
	var book := $Books.get_node("Book%d" % index)
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motions[index] = tween
	tween.tween_property(book, "position:y", resting_y[index] - lift, 0.12).set_delay(delay)
	return tween

func tap(index: int, delay := 0.0) -> void:
	var tween := _move(index, 12, delay)
	tween.tween_property($Books.get_node("Book%d" % index), "position:y", resting_y[index], 0.16)

func placed(index: int, complete: bool) -> void:
	if complete:
		for i in range(8):
			tap(i, i * 0.07)
		$Ring.pivot_offset = $Ring.size / 2
		$Ring.scale = Vector2.ZERO
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property($Ring, "scale", Vector2.ONE, 0.35).set_delay(0.5)
	else:
		$Books.get_node("Book%d" % index).position.y = resting_y[index] - 18
		_move(index, 0)
