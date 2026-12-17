extends Control

const Progress = preload("res://core/progress.gd")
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
var child_night := false
var door_tween: Tween

func _ready() -> void:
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
	child_night = false
	if door_tween:
		door_tween.kill()
	$Adult/Exit/Door.scale.x = 1.0
	$Adult/Exit/Lock.show()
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
		_select_player(role + 1)
		$Menu.visible = not $Menu.visible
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
	elif event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_click("left" if event.keycode == KEY_LEFT else "right")

func _click(action: String, target := Rect2()) -> void:
	if $Menu.visible:
		match action:
			"one": _select_player(1)
			"two": _select_player(2)
			"play": main(player_number)
			"resume": $Menu.hide()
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
			$Inspect.hide()
		"missing_key":
			reason = "Хөгжмийн нэг товч дутуу байна."
		"pillow":
			pillow_open = not pillow_open
		"child_window":
			# The standalone child view never alters the adult clock or PIN puzzle.
			if not progress.night:
				child_night = not child_night
		"plant":
			$Inspect.open_detail(action, $Child/Bedroom/Plant, progress)
		"study_board", "study_photo":
			var source := $Child/Study/Board if action == "study_board" else $Child/Study/PhotoFrame
			$Inspect.open_detail(action, source, progress)
		"clock", "window", "diary", "pc", "music", "drawer", "desk_upper", "desk_lower", "case", "compartment", "note_hint":
			reason = $Inspect.blocked_reason(action, progress, adult)
			if reason.is_empty():
				if action == "note_hint":
					_submit("remember")
				$Inspect.open_page(action, progress, adult)
		"hour", "minute":
			if $Inspect.visible:
				reason = _submit(action)
			elif adult:
				$Inspect.open_page("clock", progress, true)
			else:
				reason = "Цаг зогсчихож."
		"poster":
			if not progress.light:
				reason = "Зураг дээрх бичиг бүдэг байна."
		"door":
			if adult and progress.key:
				if $Adult/Exit/Lock.visible:
					$Adult/Exit/Lock.hide()
					door_tween = create_tween()
					door_tween.tween_property($Adult/Exit/Door, "scale:x", 0.12, 0.48)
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
	$Feedback.display(reason, target)

func _submit(action: String, index := 0) -> String:
	return progress.apply(role == Role.ADULT, action, index)

func _refresh() -> void:
	var adult := role == Role.ADULT
	var s := progress
	$HUD.visible = not $Inspect.visible
	$Inventory/Reed.visible = not adult and s.reed
	$Inventory/Battery.visible = adult and s.battery
	$Inventory/Torch.visible = adult and s.torch
	$Inventory/Key.visible = adult and s.key
	for i in Progress.MISSING_BOOKS:
		var item := $Inventory.get_node("Book%d" % i) as TextureButton
		item.visible = not adult and i in s.carried_books
		item.modulate = Color.WHITE if i == s.held_book else Color(0.72, 0.72, 0.72)
		item.custom_minimum_size.y = 64 if i == s.held_book else 48
		item.size_flags_vertical = Control.SIZE_SHRINK_END
	$Inventory.visible = (s.battery or s.torch or s.key) if adult else (s.reed or not s.carried_books.is_empty())
	if adult:
		$Adult/Bedroom/Pillow.position.x = 362 if pillow_open else 223
		$Adult/Bedroom/Clock/Hour.rotation_degrees = s.hour * 30
		$Adult/Bedroom/Clock/Minute.rotation_degrees = s.tick * 30
		$Adult/Study/Night.visible = s.night
		$Adult/Study/Day.visible = not s.night
		$Adult/Library/Torch.visible = s.torch
		$Adult/Library/Torch.modulate = Color(1.4, 1.35, 1.2) if s.light else Color.WHITE
		var raised: int = Progress.BOOK_LINK[s.book] if s.book >= 0 else -1
		for i in range(4):
			$Adult/Library.get_node("Book%d" % i).position.y = 178 if i == raised else 202
	else:
		$Child/Bedroom/Pillow.position = Vector2(358, 436) if pillow_open else Vector2(198, 475)
		$Child/Bedroom/Reed.visible = pillow_open and not s.reed
		$Child/Library.refresh(s)
		var night := s.night or child_night
		$Child/Study/Day.visible = not night
		$Child/Study/Night.visible = night
		$Child/Study/Backdrop.modulate = Color(0.82, 0.84, 0.97) if night else Color.WHITE
	if $Inspect.visible:
		$Inspect.show_page($Inspect.page, s, adult)
