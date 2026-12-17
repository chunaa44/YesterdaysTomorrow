extends Control

const Progress = preload("res://core/progress.gd")
const Lobby = preload("res://ui/lobby.gd")
const Mist = preload("res://puzzles/memory_mist.gd")
const INTRO := [
	"Хуучин өрөөндөө ороогүй ямар их удсан юм бэ…",
	"Хаалга түгжигдчихэж.",
	"Би багадаа түлхүүрээ хаана нуудаг байлаа?"
]
enum Role { ADULT, CHILD }
@export_range(1, 2) var player_number: int = 1
var role := Role.ADULT
var progress := Progress.new()
var room: Control
var wall := 3
var line := 0
var pillow_open := false
var door_tween: Tween
var clouds: Array[Mist] = []

func _ready() -> void:
	$Inspect/Poster.setup(self)
	$Inspect/Poster.changed.connect(_refresh)
	# The paper sprites are decorative. Let clicks reach the whole board.
	for board in [$Child/Study/Board, $Adult/Study/Board]:
		for note in board.find_children("*", "Control"):
			if not note.has_meta("intent"):
				note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover($Child/Study/Notebook, Vector2(276, 105))
	_cover($Child/Study/Board, Vector2(378, 358))
	_cover($Child/Bedroom/Clock, Vector2(265, 226))
	_cover($Child/Library/Toy, Vector2(295, 135))
	for cell in [$Inventory/Battery, $Inventory/SpareBattery]:
		cell.set_drag_forwarding(_drag_battery, Callable(), Callable())
	$Adult/Bedroom/Clock.set_drag_forwarding(Callable(), _accept_battery, _insert_battery)
	$Child/Library.book_dropped.connect(_drop_book)
	for i in Progress.MISSING_BOOKS:
		var item := $Inventory.get_node("Book%d" % i) as TextureButton
		item.set_drag_forwarding(_drag_book.bind(item, i), Callable(), Callable())
	for button in get_tree().get_nodes_in_group("interact"):
		if is_ancestor_of(button):
			button.pressed.connect(_pressed.bind(button))
			if button is TextureButton:
				button.mouse_entered.connect(_hover.bind(button, true))
				button.mouse_exited.connect(_hover.bind(button, false))
	_select_player(player_number)
	Net.state_received.connect(_remote)
	add_child(Lobby.new())

func _cover(target: Control, extent: Vector2) -> void:
	var mist := Mist.new()
	mist.cover(target, extent)
	clouds.append(mist)

func _drag_battery(_point: Vector2) -> Variant:
	if $Inspect.visible or progress.battery_count() == 0 or progress.clock_powered:
		return null
	var preview := TextureRect.new()
	preview.texture = $Inventory/Battery.texture
	$Inventory/Battery.set_drag_preview(preview)
	return "battery"

func _accept_battery(_point: Vector2, data: Variant) -> bool:
	return data is String and data == "battery" and not progress.clock_powered

func _insert_battery(_point: Vector2, _data: Variant) -> void:
	_click("digital_clock", $Adult/Bedroom/Clock.get_global_rect())

func _drag_book(_point: Vector2, item: TextureButton, index: int) -> Variant:
	if $Inspect.visible or index not in progress.carried_books:
		return null
	var preview := TextureRect.new()
	preview.texture = item.texture_normal
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(47, 100)
	preview.position = -preview.size / 2
	var holder := Control.new()
	holder.add_child(preview)
	item.set_drag_preview(holder)
	return index

func _drop_book(index: int, slot: int) -> void:
	if index in progress.carried_books and not $Inspect.visible:
		progress.held_book = index
		_click("place%d" % slot, $Child/Library/Books.get_node("Gap%d" % slot).get_global_rect())

func _pressed(button: BaseButton) -> void:
	_click(str(button.get_meta("intent")), button.get_global_rect())

func _select_player(number: int) -> void:
	player_number = number
	$Menu/One.disabled = number == 1
	$Menu/Two.disabled = number == 2
	$Menu/Status.text = "Тоглогч %d сонгогдлоо" % number

func _remote(changes: Dictionary) -> void:
	Net.apply(progress, changes)
	if room != null and not $Story.visible:
		_refresh()

## Entry point. Later the lobby can supply the number instead of the menu.
func main(number: int) -> void:
	if number not in [1, 2]:
		return
	_select_player(number)
	role = Role.ADULT if number == 1 else Role.CHILD
	progress = Progress.new()
	wall = 3
	line = 0
	pillow_open = false
	if door_tween:
		door_tween.kill()
	for side in [$Adult, $Child]:
		side.get_node("Exit/Door").scale.x = 1.0
		side.get_node("Exit/Lock").show()
	$Inspect/Music.stop_audio()
	$Menu.hide()
	$Menu/Resume.show()
	$Menu/Play.text = "Шинээр эхлэх"
	$Feedback.dismiss()
	$HUD.hide()
	$Inventory.hide()
	$Inspect.hide()
	_show_room($Adult)
	$Story.show()
	$Story/Line.text = INTRO[0]
	$Story/Next.text = "Үргэлжлүүлэх"

func _resume() -> void:
	$Menu.hide()
	if role == player_number - 1:
		return
	role = player_number - 1
	$Inspect.hide()
	$Inspect/Music.stop_audio()
	$Feedback.dismiss()
	progress.reset_phrase()
	if not $Story.visible:
		_show_room($Adult if role == Role.ADULT else $Child)
		_refresh()

func _advance() -> void:
	line += 1
	if line < INTRO.size():
		$Story/Line.text = INTRO[line]
		if line == INTRO.size() - 1:
			$Story/Next.text = "Дурсах"
		return
	$Story.hide()
	_show_room($Adult if role == Role.ADULT else $Child)
	_refresh()

func _show_room(target: Control) -> void:
	if room:
		room.hide()
	room = target
	for i in range(room.get_child_count()):
		room.get_child(i).visible = i == wall
	room.show()

func _hover(button: TextureButton, on: bool) -> void:
	var tint := Color(1.18, 1.15, 1.06) if on else Color.WHITE
	if button == $Child/Bedroom/Plant:
		button.modulate = tint
	else:
		button.self_modulate = tint

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and room != null:
		$Feedback.dismiss()
		if $Menu.visible:
			_resume()
		else:
			_select_player(role + 1)
			$Menu.show()
		get_viewport().set_input_as_handled()
		return
	if $Menu.visible:
		return
	if $Story.visible:
		if event.keycode in [KEY_ENTER, KEY_SPACE]:
			_advance()
	elif $Inspect.visible:
		if event.keycode == KEY_DOWN:
			_click("close")
		elif $Inspect.page == "pc":
			if progress.computer:
				if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
					_click("listen")
			elif event.keycode in [KEY_BACKSPACE, KEY_DELETE]:
				_click("backspace")
			elif event.keycode >= KEY_0 and event.keycode <= KEY_9:
				_click("digit%d" % (event.keycode - KEY_0))
			elif event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
				_click("digit%d" % (event.keycode - KEY_KP_0))
	elif event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_click("left" if event.keycode == KEY_LEFT else "right")

func _click(action: String, target := Rect2()) -> void:
	if $Menu.visible:
		match action:
			"one": _select_player(1)
			"two": _select_player(2)
			"play": main(player_number)
			"resume": _resume()
		return
	if $Story.visible:
		if action == "continue": _advance()
		return
	var adult := role == Role.ADULT
	var reason := ""
	match action:
		"left", "right":
			wall = wrapi(wall + (1 if action == "right" else -1), 0, room.get_child_count())
			_show_room(room)
		"close":
			$Inspect/Music.stop_audio()
			if not adult and $Inspect.page == "music":
				progress.reset_phrase()
			$Inspect.hide()
		"listen":
			if adult and progress.computer and $Inspect.visible and $Inspect.page == "pc":
				_submit("listen")
				$Inspect/Music.play_recording($Inspect/Computer/Recording)
		"insert_cross", "insert_ring":
			if $Inspect.visible and $Inspect.page == "compartment":
				reason = _submit(action)
		"take_cross", "key":
			if $Inspect.visible and $Inspect.page == ("music" if action == "take_cross" else "compartment"):
				reason = _submit(action)
		"pillow":
			pillow_open = not pillow_open
		"battery":
			if adult and $Inspect.visible:
				progress.take_battery($Inspect.page)
		"digital_clock":
			if progress.clock_powered:
				$Inspect.open_detail(action, $Adult/Bedroom/Clock, progress, room.modulate)
			else:
				reason = _submit(action)
		"plant":
			$Inspect.open_detail(action, $Child/Bedroom/Plant, progress)
		"mirror":
			$Inspect.open_detail(action, room.get_node("Exit/Mirror"), progress, room.modulate)
		"study_board":
			var source := room.get_node("Study/Board")
			$Inspect.open_detail(action, source, progress)
			if adult:
				var board := $Inspect/Detail.get_child(-1)
				for i in Progress.BOOK_ORDER.size():
					var paper := board.get_node_or_null("Paper%d" % (i + 1))
					if paper is TextureRect:
						paper.texture = $Adult/Library.get_node("Book%d" % Progress.BOOK_ORDER[i]).texture_normal
		"pc":
			$Inspect.open_page(action, progress, adult)
			$Inspect/Computer.open_from($Adult/Study/Laptop/Screen)
		"window", "diary", "music", "nightstand", "drawer", "desk_upper", "desk_lower", "case", "compartment", "note_hint":
			reason = $Inspect.blocked_reason(action, progress, adult)
			if reason.is_empty():
				if action == "note_hint":
					_submit("remember")
				$Inspect.open_page(action, progress, adult)
		"clock", "hour", "minute":
			if not $Inspect.visible:
				$Inspect.open_page("clock", progress, false)
				$Child/Bedroom/Clock.hide()
				$Inspect.visibility_changed.connect($Child/Bedroom/Clock.show, CONNECT_ONE_SHOT)
			elif $Inspect.page == "clock" and action != "clock" and not progress.night:
				reason = _submit(action)
				if progress.night:
					$Inspect.hide()
		"poster":
			$Inspect.open_page("poster", progress, adult)
		"door":
			if progress.key:
				if room.get_node("Exit/Lock").visible:
					room.get_node("Exit/Lock").hide()
					door_tween = create_tween()
					door_tween.tween_property(room.get_node("Exit/Door"), "scale:x", 0.12, 0.48)
			else:
				reason = "Хаалга түгжээтэй байна."
		_:
			if action.right(1).is_valid_int():
				var index := int(action.right(1))
				var operation := action.left(-1)
				match operation:
					"take":
						if not adult and $Inspect.visible:
							progress.take_book($Inspect.page, index)
					"hold":
						if index in progress.carried_books:
							progress.held_book = index
					"place":
						if not adult and index in Progress.MISSING_BOOKS and index not in progress.returned_books:
							reason = progress.place_book(index)
							if reason.is_empty():
								$Child/Library.placed(index, progress.shelf_complete())
					"note":
						$Inspect/Music.play_key(index)
						reason = _submit(operation, index)
					_:
						reason = _submit(operation, index)
						if operation == "book" and not adult and progress.raised_spine < 0:
							$Child/Library.tap(index)
			else:
				reason = _submit(action)
	_refresh()
	if $Inspect.visible and $Inspect.page == "pc":
		target = Rect2(600, 188, 80, 1)
	$Feedback.display(reason, target)

func _submit(action: String, index := 0) -> String:
	return progress.apply(role == Role.ADULT, action, index)

func _refresh() -> void:
	var adult := role == Role.ADULT
	var s := progress
	$HUD.visible = not $Inspect.visible
	$Inspect/Poster.refresh(s, adult, $Inspect.page if $Inspect.visible else "", pillow_open)
	for cloud in clouds:
		cloud.restore(s.poster_done())
	$Inventory/Cross.visible = s.cross_taken and not s.cross_set
	$Inventory/Ring.visible = s.ring_taken and not s.ring_set
	$Inventory/Battery.visible = adult and s.battery_count() > 0
	$Inventory/SpareBattery.visible = adult and s.battery_count() > 1
	$Inventory/Torch.visible = adult and s.torch
	$Inventory/Key.visible = s.key
	if adult and $Inspect.visible and $Inspect.page == "poster":
		for item in $Inventory.get_children():
			if item is TextureButton or item is TextureRect:
				item.hide()
	for i in Progress.MISSING_BOOKS:
		var item := $Inventory.get_node("Book%d" % i) as TextureButton
		item.visible = not adult and i in s.carried_books
		item.modulate = Color.WHITE if i == s.held_book else Color(0.72, 0.72, 0.72)
		item.custom_minimum_size.y = 64 if i == s.held_book else 48
		item.size_flags_vertical = Control.SIZE_SHRINK_END
	$Inventory.visible = $Inventory.get_children().any(func(item): return item.visible)
	if adult:
		$Adult/Bedroom/Pillow.position = Vector2(355, 443) if pillow_open else Vector2(193, 482)
		$Adult/Bedroom/Clock/Display.visible = s.clock_powered
		$Adult/Library/Torch.visible = s.torch
		$Adult/Library/Torch.modulate = Color(1.4, 1.35, 1.2) if s.light else Color.WHITE
		var raised: int = Progress.BOOK_LINK[s.book] if s.book >= 0 else -1
		for i in range(4):
			$Adult/Library.get_node("Book%d" % i).position.y = 344 if i == raised else 368
	else:
		$Child/Bedroom/Pillow.position = Vector2(358, 436) if pillow_open else Vector2(198, 475)
		$Child/Library.refresh(s)
		$Child/Bedroom/Clock/Hour.rotation_degrees = s.hour_angle()
		$Child/Bedroom/Clock/Minute.rotation_degrees = s.tick * 30
		$Child.modulate = Color(0.53, 0.63, 0.88) if s.night else Color.WHITE
		$Child/Study/Day.visible = not s.night
		$Child/Study/Night.visible = s.night
	if $Inspect.visible:
		$Inspect.show_page($Inspect.page, s, adult)
	Net.push(progress)
