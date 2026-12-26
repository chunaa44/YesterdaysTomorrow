extends Node

const Progress = preload("res://core/progress.gd")
const INK := Color("#352638")
const IVORY := Color("#fff2ce")
const SCRAP_TEXT := ["Н", "УУ", "Ц", "ҮГ"]
signal changed
signal read_scraps
var state: Progress
var is_adult := false
var keys: Array[TextureButton] = []
var parts: Array[TextureButton] = []
var scraps: Array[Button] = []
var slips: Array[Button] = []
var notes := Control.new()
var reading := -1
var slots: Array[ColorRect] = []
var tray: Control
var toy: TextureButton
var panel: Control
var child_photo: TextureButton
var book_row: Control
var row_rest: Array[float] = []
var shifted := false
var slide: Tween
var falling: Tween
var dropped := false
var page := ""

func setup(game: Control) -> void:
	var inventory := game.get_node("Inventory")
	tray = game.get_node("Inspect/Container/Tray")
	panel = game.get_node("Inspect/Music")
	toy = game.get_node("Child/Library/Toy")
	child_photo = game.get_node("Child/Library/Photo")
	child_photo.pivot_offset = child_photo.size * 0.5
	book_row = game.get_node("Adult/Library/Books")
	for i in range(4,8):
		row_rest.append(book_row.get_node("Book%d" % i).position.x)
	# Mask the baked-in buttons in the room and its blurred snapshot.
	for i in 2:
		var slot := ColorRect.new()
		slot.color = INK
		slot.position = Vector2(25 + 86*i, 22)
		slot.size = Vector2(84, 41)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		toy.add_child(slot)
		slots.append(slot)
		var key := panel.get_node("Lid/Key%d" % i) as TextureButton
		var pickup := _part(key.texture_normal)
		pickup.name = "LooseKey%d" % i
		pickup.size = Vector2(83,39) if i == 0 else Vector2(118,56)
		pickup.position = Vector2(566,654) if i == 0 else Vector2(581,332)
		pickup.pivot_offset = pickup.size * 0.5
		if i == 0:
			child_photo.get_parent().add_child(pickup)
			pickup.get_parent().move_child(pickup, child_photo.get_index())
		else:
			tray.add_child(pickup)
		pickup.pressed.connect(_take_key.bind(i))
		keys.append(pickup)
		var icon := _part(key.texture_normal)
		icon.name = "MusicKey%d" % i
		icon.custom_minimum_size = Vector2(68,32)
		inventory.add_child(icon)
		icon.pressed.connect(_install.bind(i))
		icon.set_drag_forwarding(_drag.bind(i), Callable(), Callable())
		key.set_drag_forwarding(Callable(), _accept.bind(i), _drop.bind(i))
		parts.append(icon)
	var locations := [Vector2(859,385), Vector2(384,553), Vector2(942,226), Vector2(857,431)]
	for i in Progress.SCRAP_POSITIONS.size():
		var scrap := _paper(i)
		scrap.name = "CodePiece%d" % i
		scrap.size = Vector2(100,53) if i == 0 else Vector2(68,39)
		scrap.position = locations[i]
		scrap.rotation = -0.08 if i in [Progress.Scrap.ROCKET, Progress.Scrap.CLOCK] else 0.06
		var wall := book_row.get_parent() if Progress.owns_scrap(true,i) else game.get_node("Child/Bedroom")
		wall.add_child(scrap)
		if i == Progress.Scrap.ROCKET:
			wall.move_child(scrap, wall.get_node("Photo").get_index())
		elif i == Progress.Scrap.CLOCK:
			wall.move_child(scrap, wall.get_node("Clock").get_index())
		scrap.pressed.connect(_take_scrap.bind(i))
		scraps.append(scrap)
		var slip := _paper(i)
		slip.custom_minimum_size = Vector2(74,40)
		inventory.add_child(slip)
		slip.pressed.connect(_read.bind(i))
		slips.append(slip)
	notes.name = "CodeScraps"
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.get_node("Inspect").add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notes.draw.connect(_draw_notes)

func _part(tex: Texture2D) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.texture_normal = tex
	_prepare(b)
	return b

func _paper(i: int) -> Button:
	var b := Button.new()
	b.flat = true
	b.draw.connect(_draw_fold.bind(b, i))
	_prepare(b)
	return b

func _prepare(b: BaseButton) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.hide()

func _draw_fold(b: Button, i: int) -> void:
	var rect := Rect2(Vector2.ZERO, b.size)
	b.draw_rect(rect, INK)
	b.draw_rect(rect.grow(-2), IVORY)
	var left := i in [Progress.Scrap.ROCKET, Progress.Scrap.CLOCK]
	var bottom := Progress.owns_scrap(false, i)
	var corner := Vector2(2 if left else b.size.x-2, b.size.y-2 if bottom else 2)
	var fold := Vector2(14 if left else -14, 0)
	b.draw_colored_polygon(PackedVector2Array([corner, corner+fold, corner+Vector2(0,-14 if bottom else 14)]), Color("dcad73"))
	for j in 2:
		b.draw_rect(Rect2(b.size * Vector2(0.21,0.42+j*0.21), Vector2(b.size.x*(0.58-j*0.16),2)), Color("a5785b"))

func _draw_notes() -> void:
	if not notes.visible or not Progress.owns_scrap(is_adult, reading) or not state.has_scrap(reading):
		return
	var pos: int = Progress.SCRAP_POSITIONS[reading]
	var paper := PackedVector2Array([
		Vector2(489,113), Vector2(550,127), Vector2(773,139),
		Vector2(781,353), Vector2(797,566), Vector2(539,559),
		Vector2(518,548), Vector2(507,521), Vector2(485,330)])
	notes.draw_colored_polygon(paper, IVORY)
	paper.append(paper[0])
	notes.draw_polyline(paper, INK, 5, true)
	notes.draw_polyline(PackedVector2Array([Vector2(507,123),Vector2(548,137),
		Vector2(687,144)]), Color("#c39160"), 3, true)
	var font := notes.get_theme_default_font()
	notes.draw_string(font, Vector2(513,331), Progress.CHEST_CODE[pos], HORIZONTAL_ALIGNMENT_CENTER, 244, 156, INK)
	notes.draw_string(font, Vector2(524,492), SCRAP_TEXT[pos], HORIZONTAL_ALIGNMENT_CENTER, 244, 94, INK)

func _read(i: int) -> void:
	if slips[i].is_visible_in_tree() and Progress.owns_scrap(is_adult, i) and state.has_scrap(i):
		reading = i
		read_scraps.emit()

func _take_scrap(i: int) -> void:
	if scraps[i].is_visible_in_tree() and page.is_empty() and state.scrap_available(i):
		state.collect_scrap(is_adult,i)
		changed.emit()

func _take_key(i: int) -> void:
	if keys[i].is_visible_in_tree() and state.key_available(i) and page == ("" if i == 0 else "drawer"):
		state.music_parts[i] = 1
		changed.emit()

func _install(i: int) -> void:
	if page == "music" and state.music_parts[i] == 1:
		state.install_key(i)
		changed.emit()

func _drag(_point: Vector2, i: int) -> Variant:
	if page != "music" or state.music_parts[i] != 1:
		return null
	var preview := TextureRect.new()
	preview.texture = parts[i].texture_normal
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(144,68)
	parts[i].set_drag_preview(preview)
	return "music_key%d" % i

func _accept(_point: Vector2, data: Variant, i: int) -> bool:
	return page == "music" and data is String and data == "music_key%d" % i and state.music_parts[i] == 1

func _drop(point: Vector2, data: Variant, i: int) -> void:
	if _accept(point,data,i):
		_install(i)

func _fall() -> void:
	dropped = true
	var key := keys[0]
	key.disabled = true
	key.position = Vector2(780,316)
	key.rotation = -0.45
	falling = create_tween()
	falling.tween_property(child_photo,"rotation",0.075,0.21)
	falling.tween_property(key,"position:x",566.0,0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	falling.parallel().tween_property(key,"position:y",654.0,0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	falling.parallel().tween_property(key,"rotation",0.07,0.72)
	falling.parallel().tween_property(child_photo,"rotation",0.0,0.45)
	falling.tween_property(key,"position:y",640.0,0.11)
	falling.tween_property(key,"position:y",654.0,0.12)
	falling.tween_callback(key.set_disabled.bind(false))

func _shift(open: bool) -> void:
	shifted = open
	if slide:
		slide.kill()
	slide = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in 4:
		var book := book_row.get_node("Book%d" % (i+4))
		slide.tween_property(book,"position:x",row_rest[i] - (17*i+12 if open else 0),0.32)
	if open:
		scraps[1].pivot_offset = scraps[1].size/2
		slide.tween_property(scraps[1],"scale",Vector2.ONE,0.26).from(Vector2.ZERO).set_delay(0.29)

func refresh(s: Progress, adult: bool, current: String) -> void:
	if state != s:
		dropped = false
		if falling:
			falling.kill()
		child_photo.rotation = 0
		state = s
	is_adult = adult
	page = current
	if shifted != s.scrap_available(1):
		_shift(not shifted)
	for i in scraps.size():
		var mine := Progress.owns_scrap(adult,i)
		scraps[i].visible = mine and s.scrap_available(i)
		slips[i].visible = mine and s.has_scrap(i) and not s.chest_open and page in ["", "chest_lock", "scraps"]
	for i in 2:
		parts[i].visible = not adult and s.music_parts[i] == 1
	keys[1].visible = not adult and page == "drawer" and s.key_available(1)
	if not dropped and not adult and s.key_available(0) and page.is_empty() and child_photo.is_visible_in_tree():
		_fall()
	keys[0].visible = dropped and s.key_available(0) and not adult
	notes.visible = page == "scraps" and Progress.owns_scrap(adult,reading) and s.has_scrap(reading)
	notes.queue_redraw()
	toy.disabled = not s.can_open_music()
	toy.mouse_default_cursor_shape = Control.CURSOR_ARROW if toy.disabled else Control.CURSOR_POINTING_HAND
	for i in 2:
		slots[i].visible = s.music_parts[i] != 2
