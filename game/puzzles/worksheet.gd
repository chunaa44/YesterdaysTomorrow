extends Control

const Progress = preload("res://core/progress.gd")
const Art = preload("res://puzzles/evening_window.gd")
const INK := Color("#403242")
const PAPER := Color("#fff1d3")
const Board = preload("res://puzzles/evening_board.gd")
const GREEN := Color("#31705a")
const ROWS := Board.ROWS
signal changed
signal collected
signal unlocked
signal note_pressed
signal box_pressed
var pinned: Array[Button] = []
var box := Button.new()
var state: Progress
var lock_mode := false
var side_mode := false
var extended := false
var slide: Tween
var fields: Array[Button] = []
var selected := -1
var sheet := Button.new()
var steps: Array[Button] = []

func _ready() -> void:
	sheet.flat = true
	sheet.focus_mode = FOCUS_NONE
	sheet.size = Vector2(370, 458)
	sheet.draw.connect(_draw_sheet)
	sheet.pressed.connect(_take)
	add_child(sheet)
	for i in 4:
		var field := Button.new()
		field.flat = true
		field.size = Vector2(75,66)
		field.focus_mode = FOCUS_NONE
		field.mouse_default_cursor_shape = CURSOR_IBEAM
		field.pressed.connect(_focus_field.bind(i))
		fields.append(field)
		add_child(field)
		for d in [-1, 1]:
			var b := Button.new()
			b.size = Vector2(54, 56)
			b.flat = true
			b.focus_mode = FOCUS_NONE
			b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			b.draw.connect(_draw_step.bind(b, d))
			b.pressed.connect(_adjust.bind(i, d))
			b.mouse_entered.connect(b.queue_redraw)
			b.mouse_exited.connect(b.queue_redraw)
			add_child(b)
			steps.append(b)

func setup(wall: Button, zoom: Button, icon: Button, tray: Control) -> void:
	pinned.assign([wall, zoom])
	zoom.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	zoom.pressed.connect(note_pressed.emit)
	for b in pinned:
		b.draw.connect(_tab.bind(b))
	icon.draw.connect(_icon.bind(icon))
	box.name = "WindowBox"
	box.flat = true
	box.position = Vector2(560, 290)
	box.scale = Vector2.ONE * 0.73
	box.size = Vector2(220, 208)
	box.focus_mode = FOCUS_NONE
	box.texture_filter = TEXTURE_FILTER_NEAREST
	box.draw.connect(_draw_box)
	box.pressed.connect(box_pressed.emit)
	tray.add_child(box)
	tray.move_child(box, tray.get_node("LooseKey1").get_index())

func update_items(s: Progress, in_drawer: bool) -> void:
	state = s
	for b in pinned:
		b.visible = not s.notes_taken and not (b == pinned[1] and extended)
		b.move_to_front()
	box.visible = in_drawer
	box.disabled = s.drawer_open
	box.mouse_default_cursor_shape = CURSOR_ARROW if s.drawer_open else CURSOR_POINTING_HAND
	box.queue_redraw()

func _draw_box() -> void:
	if not state:
		return
	var face := Rect2(0,0,220,192)
	box.draw_rect(Rect2(4,12,212,195), INK)
	box.draw_rect(Rect2(10,17,200,183), Color("95502f"))
	if state.drawer_open:
		box.draw_rect(face, INK)
		box.draw_rect(face.grow(-6), Color("de8a41"))
		box.draw_rect(face.grow(-15), Color("351f30"))
		box.draw_rect(face.grow(-24), Color("754035"))
	else:
		_wood(box, face)
		box.draw_rect(Rect2(91,161,38,38), INK)
		box.draw_rect(Rect2(96,166,28,28), Color("e7ac59"))
		box.draw_rect(Rect2(104,174,12,12), INK)

func _wood(view: Control, face: Rect2) -> void:
	var u := face.size.x / 220.0
	view.draw_rect(face, INK)
	view.draw_rect(face.grow(-5*u), Color("98502c"))
	view.draw_rect(face.grow(-9*u), Color("efad62"))
	view.draw_rect(face.grow(-14*u), Color("bd7037"))
	view.draw_rect(face.grow(-17*u), Color("db8c49"))
	for i in [1,2]:
		var a := face.position + Vector2(18*u,face.size.y*i/3)
		view.draw_line(a,a+Vector2(184*u,0),Color("b66532"),1.4*u)
		view.draw_line(a+Vector2(0,2*u),a+Vector2(184*u,2*u),Color("ecaa60"),u)
	# Both lid sizes share the silhouettes of the study window.
	var cloud := PackedVector2Array([
		Vector2(30,55),Vector2(30,44),Vector2(36,44),Vector2(36,40),
		Vector2(46,40),Vector2(46,34),Vector2(51,34),Vector2(51,30),
		Vector2(55,30),Vector2(55,27),Vector2(73,27),Vector2(73,30),
		Vector2(78,30),Vector2(78,37),Vector2(85,37),Vector2(85,40),
		Vector2(94,40),Vector2(94,43),Vector2(101,43),Vector2(101,47),
		Vector2(105,47),Vector2(105,55),Vector2(100,55),Vector2(100,59),
		Vector2(34,59),Vector2(34,55),Vector2(30,55)])
	var hills := PackedVector2Array([
		Vector2(18,132),Vector2(25,132),Vector2(25,128),Vector2(32,128),
		Vector2(32,124),Vector2(40,124),Vector2(40,120),Vector2(57,120),
		Vector2(57,117),Vector2(67,117),Vector2(67,119),Vector2(76,119),
		Vector2(76,123),Vector2(84,123),Vector2(84,128),Vector2(93,128),
		Vector2(93,132),Vector2(104,132),Vector2(104,135),Vector2(116,135),
		Vector2(116,133),Vector2(126,133),Vector2(126,129),Vector2(137,129),
		Vector2(137,124),Vector2(146,124),Vector2(146,120),Vector2(155,120),
		Vector2(155,117),Vector2(165,117),Vector2(165,115),Vector2(180,115),
		Vector2(180,119),Vector2(190,119),Vector2(190,124),Vector2(202,124)])
	for highlight in [true,false]:
		var ink := Color("fab976") if highlight else Color("8f4825")
		var origin := face.position + Vector2(0,1.35*u if highlight else 0.0)
		view.draw_set_transform(origin,0,face.size/220.0)
		view.draw_polyline(cloud,ink,1.7)
		view.draw_polyline(hills,ink,1.9)
		view.draw_arc(Vector2(182,35),12,0,TAU,40,ink,1.9,true)
		for star in [Vector2(124,30),Vector2(134,42),Vector2(192,65)]:
			view.draw_rect(Rect2(star-Vector2(1,3),Vector2(2,6)),ink)
			view.draw_rect(Rect2(star-Vector2(3,1),Vector2(6,2)),ink)
	view.draw_set_transform_matrix(Transform2D.IDENTITY)

func _tab(b: Button) -> void:
	var rect := Rect2(Vector2.ZERO, b.size)
	b.draw_rect(rect, INK)
	b.draw_rect(rect.grow(-1.3), PAPER)
	b.draw_rect(Rect2(1,1,4,b.size.y-2),Color("dcbd90"))
	for i in 4:
		b.draw_rect(Rect2(8,12+25*i,9,10),INK,false,1.25)
	b.draw_colored_polygon(PackedVector2Array([Vector2(12,2),Vector2(21,2),Vector2(21,11)]),Color("e3bc88"))

func _icon(b: Button) -> void:
	b.draw_set_transform(Vector2.ZERO, 0, b.size / Vector2(60, 78))
	b.draw_rect(Rect2(0, 0, 60, 78), INK)
	b.draw_rect(Rect2(3, 3, 54, 72), PAPER)
	b.draw_line(Vector2(9, 9), Vector2(51, 9), Color("#ad5744"), 2)
	for i in 4:
		var y := 20 + i * 14
		Art.symbol(b, ROWS[i], Vector2(16, y), 4.5, INK, 2)
		for dy in [-2, 2]:
			b.draw_line(Vector2(26, y+dy), Vector2(33, y+dy), INK, 1.5)
		b.draw_line(Vector2(38, y+3), Vector2(50, y+3), INK, 2)
	b.draw_set_transform_matrix(Transform2D.IDENTITY)

func arrange(board: Control, expanded: bool) -> void:
	if extended == expanded:
		return
	extended = expanded
	pinned[1].visible = not expanded and not state.notes_taken
	if slide:
		slide.kill()
	if not expanded:
		position = Vector2.ZERO
		board.position.x = 270
		selected = -1
		return
	# Slide from behind the board without covering its draggable sheets.
	position = Vector2(-315,0)
	slide = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slide.tween_property(board,"position:x",104.0,0.26)
	slide.tween_property(self,"position:x",0.0,0.30)

func refresh(s: Progress, lock: bool, side: bool) -> void:
	state = s
	lock_mode = lock
	side_mode = side
	sheet.visible = not lock or s.notes_taken
	sheet.size = Vector2(272,458) if side else Vector2(370,458)
	sheet.position = Vector2(840,108) if side else Vector2(143 if lock else 455,109)
	var take := s.notes_correct() and not s.notes_taken and not lock
	sheet.mouse_filter = MOUSE_FILTER_STOP if take else MOUSE_FILTER_IGNORE
	sheet.mouse_default_cursor_shape = CURSOR_POINTING_HAND if take else CURSOR_ARROW
	for i in 4:
		fields[i].visible = side and not s.notes_correct()
		fields[i].position = sheet.position + Vector2(100,41+i*98)
	for j in steps.size():
		var i := j / 2
		var b := steps[j]
		b.visible = lock or not s.notes_correct()
		if lock:
			b.position = _cell(i) + Vector2(-27,-87 if j%2 else 29)
		else:
			b.position = sheet.position + Vector2(32 if j%2 == 0 else 188,46+i*98)
		b.queue_redraw()
	sheet.queue_redraw()
	queue_redraw()

func _focus_field(i: int) -> void:
	selected = i
	sheet.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not side_mode or selected < 0 or state.notes_correct():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var value := -1
	if event.keycode >= KEY_0 and event.keycode <= KEY_9:
		value = event.keycode - KEY_0
	elif event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
		value = event.keycode - KEY_KP_0
	elif event.keycode not in [KEY_BACKSPACE,KEY_DELETE]:
		return
	state.symbol_notes[ROWS[selected]] = value
	if value >= 0:
		selected = (selected+1)%4
	get_viewport().set_input_as_handled()
	changed.emit()

func _cell(i: int) -> Vector2:
	var x := 855 if state.notes_taken else 640
	return Vector2(x + (-102 if i%2 == 0 else 102), 350 + (-96 if i < 2 else 96))

func _take() -> void:
	if not lock_mode and state.notes_correct() and not state.notes_taken:
		state.notes_taken = true
		collected.emit()

func _adjust(i: int, delta: int) -> void:
	if not is_visible_in_tree():
		return
	if lock_mode:
		state.adjust_drawer(i, delta)
		if state.drawer_open:
			unlocked.emit()
			return
	elif not state.notes_correct():
		selected = i
		var kind: int = ROWS[i]
		state.symbol_notes[kind] = wrapi(state.symbol_notes[kind] + delta, -1, 10)
	changed.emit()

func _draw_step(b: Button, d: int) -> void:
	var mid := b.size * 0.5
	if lock_mode:
		var v := Vector2(0, 10*d)
		b.draw_colored_polygon(PackedVector2Array([mid-v,mid+v+Vector2(-16,0),mid+v+Vector2(16,0)]),
			Color.WHITE if b.is_hovered() else Color("#572e23"))
	else:
		b.draw_circle(mid, 21, Color("#ad5044") if b.is_hovered() else INK)
		b.draw_rect(Rect2(17,26,20,4), PAPER)
		if d > 0:
			b.draw_rect(Rect2(25,18,4,20), PAPER)

func _draw_sheet() -> void:
	if not state:
		return
	var rect := Rect2(Vector2.ZERO, sheet.size)
	sheet.draw_rect(rect.grow(6), INK)
	sheet.draw_rect(rect, PAPER)
	if side_mode:
		for i in 4:
			var at := Vector2(137,74+i*98)
			var color := GREEN if state.notes_correct() else INK
			var value := state.symbol_notes[ROWS[i]]
			sheet.draw_rect(Rect2(at-Vector2(37,33),Vector2(74,66)),color,false,4 if selected == i and not state.notes_correct() else 2)
			if value >= 0:
				sheet.draw_string(get_theme_default_font(),at+Vector2(-35,14),str(value),HORIZONTAL_ALIGNMENT_CENTER,70,40,color)
		if state.notes_correct():
			sheet.draw_polyline(PackedVector2Array([Vector2(121,422),Vector2(133,433),Vector2(155,409)]),GREEN,6,true)
		return
	sheet.draw_line(Vector2(28, 0), Vector2(28, 458), Color("#d9957b"), 2)
	for i in 4:
		var y := 75.0 + 90*i
		sheet.draw_line(Vector2(28, y+37), Vector2(370, y+37), Color("#a9b9c0"), 2)
		var kind: int = ROWS[i]
		Art.symbol(sheet, kind, Vector2(75,y), 18, INK, 4)
		for dy in [-5,5]:
			sheet.draw_rect(Rect2(114,y+dy-2,23,4), INK)
		var value := state.symbol_notes[kind]
		var ink := GREEN if state.notes_correct() else INK
		sheet.draw_string(get_theme_default_font(), Vector2(209,y+14), "_" if value < 0 else str(value),
			HORIZONTAL_ALIGNMENT_CENTER, 70, 40, ink)
	if state.notes_correct():
		sheet.draw_circle(Vector2(185,417), 26, GREEN)
		sheet.draw_polyline(PackedVector2Array([Vector2(172,417),Vector2(181,426),Vector2(199,407)]), PAPER, 5, true)

func _draw() -> void:
	if not state or not lock_mode:
		return
	var center := (_cell(0)+_cell(3))*0.5
	var face := Rect2(center-Vector2(257,257),Vector2(514,514))
	_wood(self,face)
	for i in 4:
		var p := _cell(i)
		draw_rect(Rect2(p-Vector2(49,44), Vector2(98,88)), INK)
		draw_rect(Rect2(p-Vector2(44,39), Vector2(88,78)), PAPER)
		draw_string(get_theme_default_font(), p+Vector2(-44,20), str(state.drawer_digits[i]), HORIZONTAL_ALIGNMENT_CENTER, 88, 56, INK)
