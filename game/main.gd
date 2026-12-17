extends Control

const Progress = preload("res://core/progress.gd")
const Lobby = preload("res://ui/lobby.gd")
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

func _ready() -> void:
	for button in get_tree().get_nodes_in_group("interact"):
		if is_ancestor_of(button):
			button.pressed.connect(_pressed.bind(button))
			if button is TextureButton:
				button.mouse_entered.connect(_hover.bind(button, true))
				button.mouse_exited.connect(_hover.bind(button, false))
	_select_player(player_number)
	Net.state_received.connect(_remote)
	add_child(Lobby.new())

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
	button.self_modulate = Color(1.18, 1.15, 1.06) if on else Color.WHITE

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
		"pillow":
			pillow_open = not pillow_open
		"clock", "window", "diary", "pc", "music", "drawer", "case", "compartment", "note_hint":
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
				if action.begins_with("note"):
					var key := $Inspect/Music.get_node("Key%d" % index)
					key.position.y = 242
					create_tween().tween_property(key, "position:y", 229.0, 0.16)
				reason = _submit(action.left(-1), index)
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
	$Inventory.visible = (s.battery or s.torch or s.key) if adult else s.reed
	room.get_node("Bedroom/Pillow").position.x = 362 if pillow_open else (223 if adult else 219)
	if adult:
		$Adult/Bedroom/Clock/Hour.rotation_degrees = s.hour * 30
		$Adult/Bedroom/Clock/Minute.rotation_degrees = s.tick * 30
		$Adult/Study/Night.visible = s.night
		$Adult/Study/Day.visible = not s.night
		$Adult/Library/Torch.visible = s.torch
		$Adult/Library/Torch.modulate = Color(1.4, 1.35, 1.2) if s.light else Color.WHITE
	else:
		$Child/Bedroom/Reed.visible = pillow_open and not s.reed
	var raised := s.book
	if adult and raised >= 0:
		raised = Progress.BOOK_LINK[raised]
	for i in range(4):
		room.get_node("Library/Book%d" % i).position.y = 178 if i == raised else 202
	if $Inspect.visible:
		$Inspect.show_page($Inspect.page, s, adult)
	Net.push(progress)
