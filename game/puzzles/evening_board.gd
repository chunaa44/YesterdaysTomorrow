extends Control

const Progress = preload("res://core/progress.gd")
const WindowArt = preload("res://puzzles/evening_window.gd")
const Shape = Progress.Shape
const EQUATIONS := [
	[Shape.SQUARE, Shape.TRIANGLE, 7],
	[Shape.SQUARE, Shape.CIRCLE, 5],
	[Shape.TRIANGLE, Shape.CIRCLE, 4],
	[Shape.CIRCLE, Shape.SQUARE, -1],
]
const BLOOM = preload("res://assets/items/bloom.png")
const POT = preload("res://assets/adult/library/pot.png")
const LEFT_LEAF = preload("res://assets/adult/library/leaf_left.png")
const RIGHT_LEAF = preload("res://assets/adult/library/leaf_right.png")
const STEM = preload("res://assets/adult/library/stem.png")
const INK := Color("#37324b")
# Red pin center within the paper texture, independent of the scene layout.
const PIN_UV := Vector2(0.5, 0.105)
const CHILD_PIN := Vector2(0.067, 0.115)
# Each pair lists the rows continued from above and below, respectively.
const FRAGMENTS := [[-1, 0], [3, -1], [0, 1], [-1, 2], [1, -1], [2, 3]]
const ROWS := [Shape.SQUARE, Shape.CIRCLE, Shape.MOON, Shape.TRIANGLE]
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
		if points.size() != pins.size():
			points.assign(pins)
		if layers.size() != order.size():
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
	if not older:
		wall.draw.connect(_symbols.bind(wall))
		zoom.draw.connect(_symbols.bind(zoom))
	for i in range(Progress.ADULT_PAPERS if older else Progress.CHILD_PAPERS):
		var path := NodePath(("paper%d" if older else "Paper%d") % (i + 1))
		var sheet := wall.get_node(path) as Control
		var copy := zoom.get_node(path) as Control
		sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		result.sheets.append(sheet)
		result.copies.append(copy)
		result.origins.append(sheet.position)
		result.order.append(i)
		var art := sheet.get_node("TextureButton") as TextureButton
		var pin := zoom.scale * (sheet.get_transform() * art.get_transform() * (art.size * (PIN_UV if older else CHILD_PIN)))
		result.pins.append(roundi(pin.x))
		result.pins.append(roundi(pin.y))
		for node in [sheet, copy]:
			var paper := node.get_node("TextureButton") as TextureButton
			if older:
				paper.draw.connect(_ink.bind(paper, i))
			else:
				_prepare_fragment(paper, i)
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
		if Rect2(0, 0, 1, 1).has_point(uv) and (not adult or uv.y >= .12 or absf(uv.x - .5) <= .11):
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
			var pin: Vector2 = event.position - grab if moved else state.pin_at(adult, active)
			state.move_paper(adult, active, pin)
			_cancel()
			rearranged.emit()
		accept_event()

func _ink(view: TextureButton, piece: int) -> void:
	var scale_to_paper := view.size / Vector2(220, 216)
	view.draw_set_transform(Vector2.ZERO, 0, scale_to_paper)
	if piece == 0:
		_order(view)
	elif piece in [1, 2]:
		_plant_hint(view, piece == 1)
	elif piece == 3:
		_star_wheel(view)
	view.draw_set_transform_matrix(Transform2D.IDENTITY)

func _symbols(view: TextureButton) -> void:
	view.draw_set_transform(Vector2.ZERO,0,view.size / Vector2(740,570))
	for i in ROWS.size():
		WindowArt.symbol(view, ROWS[i], Vector2(626,136+i*98), 19, Color("88411ecc"), 4)
	view.draw_set_transform_matrix(Transform2D.IDENTITY)

func _prepare_fragment(paper: TextureButton, piece: int) -> void:
	paper.draw.connect(_pin.bind(paper))
	for half in 2:
		var row: int = FRAGMENTS[piece][half]
		if row < 0:
			continue
		# A lower sheet covers the blank margin of the one above.
		var strip := Control.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		strip.clip_contents = true
		strip.size = Vector2(paper.size.x,16)
		strip.position.y = 0 if half == 0 else 38
		paper.add_child(strip)
		strip.draw.connect(_half_row.bind(strip, row, half))

func _pin(view: Control) -> void:
	# Keep the edges visible even when two identical paper colors meet.
	view.draw_rect(Rect2(0,0,view.size.x,view.size.y),Color("c7a77b"),false,0.7)
	view.draw_line(Vector2(0,view.size.y),view.size,Color("85592e66"),1.1)
	var p := view.size * CHILD_PIN
	view.draw_circle(p, 5.0, Color("872a29"))
	view.draw_circle(p-Vector2(0.6,0.9), 4.3, Color("c03931"))
	view.draw_circle(p-Vector2(1.5,2), 1.35, Color("ffdfac"))

func _half_row(strip: Control, row: int, half: int) -> void:
	var y := strip.size.y if half == 1 else 0.0
	strip.draw_set_transform(Vector2(0,y), 0, Vector2(strip.size.x/228.0,0.50))
	var terms: Array = EQUATIONS[row]
	var font := strip.get_theme_default_font()
	WindowArt.symbol(strip, terms[0], Vector2(47,0), 16, INK, 4)
	strip.draw_rect(Rect2(75,-2,22,4),INK)
	strip.draw_rect(Rect2(84,-11,4,22),INK)
	WindowArt.symbol(strip, terms[1], Vector2(121,0), 16, INK, 4)
	strip.draw_rect(Rect2(146,-7,22,4), INK)
	strip.draw_rect(Rect2(146,3,22,4), INK)
	if terms[2] == -1:
		WindowArt.symbol(strip, Shape.MOON, Vector2(194,0), 16, INK, 4)
	else:
		strip.draw_string(font, Vector2(174,14), str(terms[2]), HORIZONTAL_ALIGNMENT_CENTER, 40, 38, INK)
	strip.draw_set_transform_matrix(Transform2D.IDENTITY)

func _star_wheel(view: Control) -> void:
	var center := Vector2(110, 123)
	var star := PackedVector2Array()
	for i in 10:
		star.append(center + Vector2.UP.rotated(i * PI / 5) * (36 if i % 2 == 0 else 16))
	view.draw_colored_polygon(star, Color("ffc541"))
	star.append(star[0])
	view.draw_polyline(star, Color("994e25"), 3, true)
	var count := Progress.FLIGHT.size()
	var arc := TAU / count
	for i in count:
		# A closed loop, with no special mark on the first number.
		var angle := -PI / 2 + (i + 0.5) * arc
		var pos := center + Vector2.from_angle(angle) * 71
		var cluster: int = Progress.FLIGHT[(i + 4) % count]
		var number := str(Progress.STAR_COUNTS[cluster])
		view.draw_string(view.get_theme_default_font(), pos + Vector2(-19, 12), number, HORIZONTAL_ALIGNMENT_CENTER, 38, 33, INK)
		var end := angle + arc - 0.30
		view.draw_arc(center, 71, angle + 0.30, end, 16, INK, 3, true)
		var tip := center + Vector2.from_angle(end) * 71
		var dir := Vector2.from_angle(end + PI / 2)
		view.draw_polyline(PackedVector2Array([tip - dir.rotated(0.63) * 11, tip, tip - dir.rotated(-0.63) * 11]), INK, 3, true)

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
