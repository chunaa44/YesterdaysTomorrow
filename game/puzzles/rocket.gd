extends Control

const Progress = preload("res://core/progress.gd")
const Paper = preload("res://puzzles/number_paper.gd")
const PHOTO = preload("res://assets/child/door/poster.png")
const RESTORED = preload("res://assets/adult/library/poster.png")
const CLUSTERS := [Vector2(.18,.24), Vector2(.46,.15), Vector2(.873,.375),
	Vector2(.127,.619), Vector2(.621,.858), Vector2(.838,.738)]
const STAR := [
	".....#.....",
	"....#+#....",
	"....#+#....",
	"####+++####",
	".#+++++++#.",
	"..#+++++#..",
	"...#+++#...",
	"..#+++++#..",
	"..#++#++#..",
	"..#+#.#+#..",
	"..##...##..",
]
const STARS := [
	[], [Vector2.ZERO], [Vector2(-.55,.16),Vector2(.55,-.16)],
	[Vector2(-.62,.4),Vector2(0,-.55),Vector2(.62,.45)],
	[Vector2(-.62,-.42),Vector2(.47,-.62),Vector2(-.48,.66),Vector2(.62,.46)],
	[Vector2(-1,-.62),Vector2(.94,-.81),Vector2.ZERO,Vector2(-.9,.76),Vector2(1.06,.58)],
	[Vector2(-1.18,-.42),Vector2(-.08,-.64),Vector2(1.04,-.51),
		Vector2(-1.02,.68),Vector2(.13,.47),Vector2(1.23,.61)]
]

signal changed
var state: Progress
var selected := 0
var is_adult := false
var pocket := {}
var zoom: Control
var wall: Control
var reference: TextureRect
var reveal: Tween
var completed := false
var marks: Control
var chart := Control.new()
var undo := Button.new()
var route: Array[int] = []
var clusters: Array[Button] = []
const GOLD := Color("ffc441")
const INK := Color("443047")
const TEAL := Color("248779")

func setup(game: Control) -> void:
	var child_photo := game.get_node("Child/Library/Photo")
	marks = Control.new()
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	child_photo.add_child(marks)
	marks.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	marks.draw.connect(_stars.bind(marks))
	reference = TextureRect.new()
	reference.texture = PHOTO
	reference.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reference.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(reference)
	reference.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reference.draw.connect(_stars.bind(reference))
	wall = _make_board(game.get_node("Adult/Library/Photo"), false)
	zoom = _make_board(self, true)
	_setup_route()
	for n in range(2, 7):
		var icon := Paper.new()
		icon.name = "Paper%d" % n
		icon.custom_minimum_size = Vector2(52, 58)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		game.get_node("Inventory").add_child(icon)
		game.get_node("Inventory").move_child(icon, n - 2)
		icon.pressed.connect(_select.bind(n))
		icon.set_drag_forwarding(_drag.bind(icon), Callable(), Callable())
		pocket[n] = icon

func _setup_route() -> void:
	chart.position = Vector2(738, 126)
	chart.size = Vector2(240, 200)
	chart.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(chart)
	chart.draw.connect(_draw_chart)
	for i in CLUSTERS.size():
		var button := Button.new()
		button.flat = true
		button.focus_mode = FOCUS_NONE
		button.size = Vector2(122, 100)
		button.position = CLUSTERS[i] * size - button.size / 2
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.pressed.connect(_connect_star.bind(i))
		button.mouse_entered.connect(reference.queue_redraw)
		button.mouse_exited.connect(reference.queue_redraw)
		# Keep the poster art visible under the invisible hit area.
		button.self_modulate.a = 0
		reference.add_child(button)
		clusters.append(button)
	undo.position = Vector2(744, 244)
	undo.size = Vector2(172, 54)
	undo.text = "Буцаах"
	undo.focus_mode = FOCUS_NONE
	undo.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	undo.pressed.connect(_undo)
	reference.add_child(undo)

func _draw_chart() -> void:
	chart.draw_rect(Rect2(Vector2.ZERO, chart.size), INK)
	chart.draw_rect(Rect2(Vector2.ZERO, chart.size).grow(-6), Color("fff1cb"), false, 2)
	var points := PackedVector2Array()
	for i in Progress.FLIGHT:
		points.append(CLUSTERS[i] * chart.size)
	chart.draw_polyline(points, Color("fff1cb"), 3, true)
	for point in points:
		chart.draw_circle(point, 7, GOLD)
	chart.draw_arc(points[0], 13, 0, TAU, 32, GOLD, 3, true)

func _connect_star(i: int) -> void:
	if is_adult or state.constellation_done or i in route:
		return
	route.append(i)
	if route == Progress.FLIGHT:
		state.constellation_done = true
		changed.emit()
	else:
		_update_route()

func _undo() -> void:
	if route.is_empty() or state.constellation_done:
		return
	route.pop_back()
	_update_route()

func _update_route() -> void:
	undo.visible = not state.constellation_done and not route.is_empty()
	for i in clusters.size():
		clusters[i].disabled = state.constellation_done or i in route
	reference.queue_redraw()
	marks.queue_redraw()

func _draw_route(view: Control) -> void:
	if not state:
		return
	var unit := view.size.x / 720.0
	var color := TEAL if state.constellation_done else INK
	if route.size() == CLUSTERS.size() and not state.constellation_done:
		color = Color("bf3934")
	for j in range(1, route.size()):
		var start: Vector2 = CLUSTERS[route[j-1]] * view.size
		var end: Vector2 = CLUSTERS[route[j]] * view.size
		view.draw_line(start, end, Color("fff1cb"), 9*unit, true)
		view.draw_line(start, end, color, 5*unit, true)
	if view != reference:
		return
	for i in CLUSTERS.size():
		var center: Vector2 = CLUSTERS[i] * view.size
		if i in route or clusters[i].is_hovered():
			view.draw_arc(center, 59, 0, TAU, 48, color if i in route else GOLD, 3, true)
		if i == Progress.FLIGHT[0]:
			# Lead from the rocket nose to the double-ringed start on the chart.
			view.draw_arc(center, 66, 0, TAU, 48, INK, 3, true)
			view.draw_colored_polygon(PackedVector2Array([center+Vector2(-10,-86),
				center+Vector2(10,-86), center+Vector2(0,-71)]), INK)

func _make_board(parent: Control, interactive: bool) -> Control:
	var board := ColorRect.new()
	board.name = "Board"
	board.color = Color("302731")
	board.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(board)
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := Vector2(12, 14) if interactive else Vector2(5, 5)
	var cell := (parent.size - 2 * margin) / Vector2(3, 2)
	for i in 6:
		var tile := Paper.new()
		tile.name = "Slot%d" % i
		board.add_child(tile)
		tile.position = margin + cell * Vector2(i % 3, floori(i / 3.0))
		tile.size = cell
		if interactive and i != 1:
			tile.pressed.connect(_tap.bind(i))
			tile.set_drag_forwarding(_drag.bind(tile), _can_drop, _drop.bind(i))
		else:
			tile.mouse_filter = MOUSE_FILTER_IGNORE
	var photo := TextureRect.new()
	photo.name = "Restored"
	photo.mouse_filter = MOUSE_FILTER_IGNORE
	photo.texture = RESTORED
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.add_child(photo)
	photo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return board

func _stars(view: Control) -> void:
	_draw_route(view)
	# Tiny stepped stars; the amounts and the answer share one definition.
	var step := view.size.x / 240.0
	var px := view.size.x / 288.0
	for i in 6:
		var center: Vector2 = CLUSTERS[i] * view.size
		for offset: Vector2 in STARS[Progress.STAR_COUNTS[i]]:
			var pos := (center + offset * 11 * step).round()
			for y in STAR.size():
				for x in STAR[y].length():
					var pixel: String = STAR[y][x]
					if pixel == ".":
						continue
					var color := Color("8c482b") if pixel == "#" else Color("ffc441")
					view.draw_rect(Rect2(pos + Vector2(x-5, y-5)*px, Vector2.ONE*px), color)

func _select(n: int) -> void:
	selected = 0 if selected == n else n
	changed.emit()

func _tap(i: int) -> void:
	if selected:
		if state.poster_slots[i] == selected:
			_select(selected)
		else:
			_move(selected, i)
	elif state.poster_slots[i]:
		_select(state.poster_slots[i])

func _move(n: int, slot: int) -> void:
	if not is_adult or not is_visible_in_tree() or not state.place_paper(n, slot):
		return
	selected = 0
	changed.emit()
	if not state.papers_correct() and 0 not in state.poster_slots:
		var shake := create_tween()
		for x in [-6, 6, -3, 0]:
			shake.tween_property(zoom, "position:x", x, .055)

func _drag(_point: Vector2, paper: Paper) -> Variant:
	if not is_visible_in_tree() or not is_adult or paper.number < 2 or state.poster_done():
		return null
	var preview := Paper.new()
	preview.size = Vector2(80, 88)
	preview.update_face(paper.number, true)
	preview.position = -preview.size / 2
	var holder := Control.new()
	holder.add_child(preview)
	paper.set_drag_preview(holder)
	return {"paper": paper.number}

func _can_drop(_point: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("paper") and data.paper in state.found_papers

func _drop(_point: Vector2, data: Dictionary, i: int) -> void:
	_move(data.paper, i)

func refresh(s: Progress, adult: bool, page: String) -> void:
	if state != s:
		route.clear()
	if s.constellation_done:
		route.assign(Progress.FLIGHT)
	if state != s or is_adult != adult:
		selected = 0
		completed = s.poster_done()
		if reveal:
			reveal.kill()
		zoom.get_node("Restored").modulate.a = 1
	state = s
	is_adult = adult
	if page != "poster" and selected in s.poster_slots:
		selected = 0
	reference.visible = not adult
	zoom.visible = adult
	chart.visible = adult and not s.poster_done()
	_update_route()
	for n in pocket:
		pocket[n].visible = adult and n in s.found_papers and n not in s.poster_slots
		pocket[n].update_face(n, selected == n)
	var done := s.poster_done()
	for board in [wall, zoom]:
		board.color = Color.TRANSPARENT if done else Color("302731")
		for i in 6:
			var tile: Paper = board.get_child(i)
			tile.update_face(s.poster_slots[i], board == zoom and selected != 0 and selected == s.poster_slots[i])
			tile.disabled = done
			tile.visible = not done
		board.get_node("Restored").visible = done
	if adult and done and not completed:
		reveal = create_tween()
		reveal.tween_property(zoom.get_node("Restored"), "modulate:a", 1.0, .65).from(0.0)
	completed = done
