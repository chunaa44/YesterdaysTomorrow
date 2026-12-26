extends Control

const Progress = preload("res://core/progress.gd")

signal book_dropped(book: int, slot: int)

var resting_x: Array[float] = []
var revealed := false
var reveal: Tween

func _ready() -> void:
	for i in range(4, 8):
		resting_x.append($Books.get_node("Book%d" % i).position.x)
	$Ring.pivot_offset = $Ring.size / 2
	for i in Progress.MISSING_BOOKS:
		var gap := $Books.get_node("Gap%d" % i) as TextureButton
		gap.set_drag_forwarding(Callable(), _accepts_book, _drop_book.bind(i))

func _accepts_book(_point: Vector2, data: Variant) -> bool:
	return data is int and data in Progress.MISSING_BOOKS

func _drop_book(_point: Vector2, data: Variant, slot: int) -> void:
	book_dropped.emit(data, slot)

func refresh(state: Progress, show_motion: bool = true) -> void:
	for i in Progress.MISSING_BOOKS:
		var filled: bool = i in state.returned_books
		$Books.get_node("Book%d" % i).visible = filled
		$Books.get_node("Gap%d" % i).visible = not filled
	$Books.show_clue(state.visible_book(false) if show_motion else -1)
	var show_ring := state.books_solved() and not state.ring_taken
	if not state.books_solved():
		if reveal:
			reveal.kill()
			reveal = null
			for i in resting_x.size():
				$Books.get_node("Book%d" % (i + 4)).position.x = resting_x[i]
		$Ring.hide()
		revealed = false
		return
	if show_ring == revealed:
		return
	revealed = show_ring
	if reveal:
		reveal.kill()
	$Ring.visible = revealed
	$Ring.disabled = true
	# Slide the bottom row aside to uncover O next to the blue book.
	reveal = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in resting_x.size():
		var book := $Books.get_node("Book%d" % (i + 4))
		var shift := 13 + 7 * i if revealed else 0
		reveal.tween_property(book, "position:x", resting_x[i] - shift, 0.32)
	if revealed:
		$Ring.scale = Vector2.ZERO
		reveal.chain().tween_property($Ring, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		reveal.chain().tween_callback($Ring.set_disabled.bind(false))
