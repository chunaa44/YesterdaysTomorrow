extends Control

const Progress = preload("res://core/progress.gd")
const WindowArt = preload("res://puzzles/evening_window.gd")
const Shape = Progress.Shape
const EQUATIONS := [
	[Shape.SQUARE, Shape.TRIANGLE, 7],
	[Shape.SQUARE, Shape.CIRCLE, 5],
	[Shape.TRIANGLE, Shape.CIRCLE, 4],
	[Shape.SQUARE, Shape.CIRCLE, -1],
]
const BLOOM = preload("res://assets/items/bloom.png")
const POT = preload("res://assets/adult/library/pot.png")
const LEFT_LEAF = preload("res://assets/adult/library/leaf_left.png")
const RIGHT_LEAF = preload("res://assets/adult/library/leaf_right.png")
const STEM = preload("res://assets/adult/library/stem.png")
const INK := Color("#37324b")
# Red pin center within the paper texture, independent of the scene layout.
const PIN_UV := Vector2(0.5, 0.105)
const DRAG_THRESHOLD := 3.0

signal rearranged
var state: Progress
var adult := false
var active := -1
var grab := Vector2.ZERO
var press_point := Vector2.ZERO
var layout: Layout
var child_layout: Layout
var adult_layout: Layout

# Capture the authored transforms once, before any player moves a sheet.
class Layout:
	var zoom: TextureButton
	var sheets: Array[Control] = []
	var copies: Array[Control] = []
	var origins: Array[Vector2] = []
	var pins: Array[int] = []
	var order: Array[int] = []

	func place(piece: int, pin: Vector2, preview := false) -> void:
		var start := Vector2(pins[2 * piece], pins[2 * piece + 1])
		var pos := origins[piece] + (pin - start) / zoom.scale
		copies[piece].position = pos
		if not preview:
			sheets[piece].position = pos

	func sync(progress: Progress, older: bool) -> void:
		var points := progress.adult_pins if older else progress.child_pins
		var layers := progress.paper_layers(older)
		if points.is_empty():
			points.assign(pins)
		if layers.is_empty():
			layers.assign(order)
		for piece in layers:
			place(piece, progress.pin_at(older, piece))
			sheets[piece].move_to_front()
			copies[piece].move_to_front()

func setup(child: TextureButton, older: TextureButton) -> void:
	child_layout = _layout(child, false)
	adult_layout = _layout(older, true)
	visibility_changed.connect(_cancel)

func _layout(wall: TextureButton, older: bool) -> Layout:
	var result := Layout.new()
	var zoom := wall.duplicate(0) as TextureButton
	add_child(zoom)
	zoom.position = Vector2.ZERO
	zoom.scale = size / wall.size
	zoom.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	zoom.hide()
	for i in Progress.WORD.length():
		var path := NodePath(("paper%d" if older else "Paper%d") % (i + 1))
		var sheet := wall.get_node(path) as Control
		var copy := zoom.get_node(path) as Control
		sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		result.sheets.append(sheet)
		result.copies.append(copy)
		result.origins.append(sheet.position)
		result.order.append(i)
		var art := sheet.get_node("TextureButton") as TextureButton
		var pin := zoom.scale * (sheet.get_transform() * art.get_transform() * (art.size * PIN_UV))
		result.pins.append(roundi(pin.x))
		result.pins.append(roundi(pin.y))
		for node in [sheet, copy]:
			var paper := node.get_node("TextureButton") as TextureButton
			paper.draw.connect(_ink.bind(paper, older, i))
			paper.queue_redraw()
	result.order.sort_custom(func(a, b): return result.sheets[a].get_index() < result.sheets[b].get_index())
	result.zoom = zoom
	return result

func refresh(progress: Progress, is_adult: bool) -> void:
	if progress != state or adult != is_adult:
		_cancel()
	state = progress
	adult = is_adult
	layout = adult_layout if adult else child_layout
	child_layout.zoom.visible = not adult
	adult_layout.zoom.visible = adult
	child_layout.sync(state, false)
	adult_layout.sync(state, true)
	if active >= 0:
		_preview(get_local_mouse_position())

func _cancel() -> void:
	if active >= 0:
		layout.sync(state, adult)
	active = -1
	mouse_default_cursor_shape = CURSOR_ARROW

func _hit(point: Vector2) -> int:
	if not state:
		return -1
	var layers := state.paper_layers(adult)
	for i in range(layers.size() - 1, -1, -1):
		var piece := layers[i]
		var sheet := layout.copies[piece]
		var art := sheet.get_node("TextureButton") as TextureButton
		var transform_at_paper := layout.zoom.get_transform() * sheet.get_transform() * art.get_transform()
		var uv := (transform_at_paper.affine_inverse() * point) / art.size
		if Rect2(0, 0, 1, 1).has_point(uv) and (uv.y >= .12 or absf(uv.x - .5) <= .11):
			return piece
	return -1

func _preview(point: Vector2) -> void:
	layout.copies[active].move_to_front()
	var pin := state.pin_at(adult, active)
	if point.distance_to(press_point) >= DRAG_THRESHOLD:
		pin = state.clamp_pin(adult, point - grab)
	layout.place(active, pin, true)

func _has_point(point: Vector2) -> bool:
	# Paper edges can hang over the wood and should still be draggable.
	return Rect2(Vector2.ZERO, size).has_point(point) or _hit(point) >= 0

func _gui_input(event: InputEvent) -> void:
	if not state:
		return
	if event is InputEventMouseMotion:
		if active >= 0:
			_preview(event.position)
		else:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hit(event.position) >= 0 else CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active = _hit(event.position)
			if active >= 0:
				press_point = event.position
				grab = event.position - state.pin_at(adult, active)
				mouse_default_cursor_shape = CURSOR_DRAG
				layout.copies[active].move_to_front()
		elif active >= 0:
			var moved: bool = event.position.distance_to(press_point) >= DRAG_THRESHOLD
			if moved:
				state.move_paper(adult, active, event.position - grab)
			_cancel()
			if moved:
				rearranged.emit()
		accept_event()

func _ink(view: TextureButton, older: bool, piece: int) -> void:
	var scale_to_paper := view.size / Vector2(220, 216)
	view.draw_set_transform(Vector2.ZERO, 0, scale_to_paper)
	if not older:
		view.draw_string(view.get_theme_default_font(), Vector2(0, 151),
			Progress.WORD[piece], HORIZONTAL_ALIGNMENT_CENTER, 220, 78, INK)
	elif piece == 0:
		_order(view)
	elif piece in [1, 2]:
		_plant_hint(view, piece == 1)
	elif piece == 3:
		_equations(view)
	view.draw_set_transform_matrix(Transform2D.IDENTITY)

func _equations(view: Control) -> void:
	for i in EQUATIONS.size():
		var row: Array = EQUATIONS[i]
		var y := 67.0 + i * 39.0
		WindowArt.symbol(view, row[0], Vector2(34, y), 12, INK, 3)
		WindowArt.symbol(view, row[1], Vector2(110, y), 12, INK, 3)
		var font := view.get_theme_default_font()
		view.draw_string(font, Vector2(57, y+10), "+", HORIZONTAL_ALIGNMENT_CENTER, 30, 29, INK)
		view.draw_string(font, Vector2(133, y+10), "=", HORIZONTAL_ALIGNMENT_CENTER, 30, 29, INK)
		if row[2] == -1:
			WindowArt.symbol(view, Shape.MOON, Vector2(186, y), 12, INK, 3)
		else:
			view.draw_string(font, Vector2(171, y+11), str(row[2]), HORIZONTAL_ALIGNMENT_CENTER, 30, 30, INK)

func _order(view: Control) -> void:
	var origin := Vector2(36, 53)
	view.draw_rect(Rect2(origin, Vector2(148,148)), INK, false, 5)
	view.draw_line(origin+Vector2(74,0), origin+Vector2(74,148), INK, 4)
	view.draw_line(origin+Vector2(0,74), origin+Vector2(148,74), INK, 4)
	for pane in 4:
		var pos := origin + Vector2(74*(pane%2), 53 if pane < 2 else 127)
		view.draw_string(view.get_theme_default_font(), pos, str(Progress.ORDER.find(pane)+1), HORIZONTAL_ALIGNMENT_CENTER, 74, 44, INK)

# The stem meets at the paper edges when the two sheets overlap up to the pin.
func _plant_hint(view: Control, top: bool) -> void:
	if top:
		view.draw_texture_rect(STEM, Rect2(103, 93, 14, 123), false)
		view.draw_texture_rect(LEFT_LEAF, Rect2(60, 111, 48, 40), false)
		view.draw_texture_rect(RIGHT_LEAF, Rect2(112, 134, 48, 40), false)
		view.draw_texture_rect(LEFT_LEAF, Rect2(60, 157, 48, 40), false)
		view.draw_texture_rect(BLOOM, Rect2(73, 33, 74, 72), false)
	else:
		view.draw_texture_rect(STEM, Rect2(103, 25, 14, 105), false)
		for x in [68, 138]:
			view.draw_texture_rect(STEM, Rect2(x, 58, 14, 72), false)
		view.draw_texture_rect(LEFT_LEAF, Rect2(26, 32, 48, 40), false)
		view.draw_texture_rect(RIGHT_LEAF, Rect2(146, 32, 48, 40), false)
		view.draw_texture_rect(POT, Rect2(54, 121, 112, 83), false)
