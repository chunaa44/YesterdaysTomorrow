extends Control

const Progress = preload("res://core/progress.gd")
const Lobby = preload("res://ui/lobby.gd")
const Pickup = preload("res://puzzles/hidden_item.gd")
const Mist = preload("res://puzzles/memory_mist.gd")
const WindowArt = preload("res://puzzles/evening_window.gd")
const Rewards = preload("res://puzzles/rewards.gd")
const SoundEffects = preload("res://core/sfx.gd")
var sfx := SoundEffects.new()
var rewards := Rewards.new()
const NIGHT_TINT := Color(0.53, 0.63, 0.88)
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
var return_page := ""
var door_tweens: Array[Tween] = []
var memory_blurs := {}
var memory_tween: Tween
var memory_target := -1.0
const ADULT_START := Color(0.85, 0.91, 1.0)
const ADULT_WARM := Color(1.0, 0.985, 0.96)
@onready var adult_plant := $Adult/Library/Plant
@onready var child_plant := $Child/Bedroom/Plant
var water_timer := Timer.new()
var book_retry := Timer.new()
var online := false
var seed := TextureButton.new()
var seed_icon := TextureRect.new()
var pickups: Array[Pickup] = []

func _ready() -> void:
	sfx.name = "SFX"
	add_child(sfx)
	Net.joined.connect(sfx.reset.unbind(1))
	$Inspect/Poster.cue.connect(sfx.play)
	$Inspect/ChestLock.cue.connect(sfx.play)
	$Inspect/Music/Recording.pressed.connect(sfx.stop.bind(&"error"))
	$Inspect/Board.rearranged.connect(sfx.play.bind(&"click"))
	$Inspect/Worksheet.changed.connect(_sheet_sound)
	$Inspect/Worksheet.changed.connect(_refresh)
	$Inspect/Worksheet.collected.connect(_click.bind("close"))
	$Inspect/Worksheet.unlocked.connect(_open_child_drawer)
	add_child(rewards)
	rewards.setup(self)
	rewards.changed.connect(_refresh)
	rewards.read_scraps.connect(_click.bind("scraps"))
	$Inspect/Poster.setup(self)
	$Inspect/Poster.changed.connect(_refresh)
	$Inspect/Board.setup($Child/Study/Board, $Adult/Study/Board)
	$Inspect/Board.rearranged.connect(_refresh)
	$Inspect/Worksheet.setup($Child/Study/Board/Worksheet, $Inspect/Board.child_layout.zoom.get_node("Worksheet"), $Inventory/Worksheet, $Inspect/Container/Tray)
	$Inspect/Worksheet.box_pressed.connect(_click.bind("drawer_lock"))
	$Inspect/Worksheet.note_pressed.connect(_click.bind("worksheet"))
	$Inspect/ChestLock.unlocked.connect(_open_chest)
	var sky := $Child/Study/Night
	# Keep the neon overlay out of the glass shader and night tint.
	var symbols := Control.new()
	symbols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbols.self_modulate = Color.WHITE / NIGHT_TINT
	sky.add_child(symbols)
	symbols.draw.connect(WindowArt.marks.bind(symbols, Rect2(Vector2.ZERO, sky.size)))
	_cover($Child/Study/Notebook)
	_cover($Child/Study/Board)
	_cover($Child/Bedroom/Clock)
	_cover($Child/Library/Toy)
	for node in find_children("*", "TextureButton", true, false):
		if node is Pickup:
			pickups.append(node)
			node.pressed.connect(_collect.bind(node))
	_setup_seed()
	water_timer.one_shot = true
	water_timer.timeout.connect(_stop_watering)
	add_child(water_timer)
	book_retry.wait_time = 2.5
	book_retry.timeout.connect(_retry_book)
	add_child(book_retry)
	$Inventory/WateringCan.set_drag_forwarding(_drag_can, Callable(), Callable())
	adult_plant.set_drag_forwarding(Callable(), _accept_can, _pour_can)
	$Inventory/Battery.set_drag_forwarding(_drag_battery, Callable(), Callable())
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

func _sheet_sound() -> void:
	sfx.play(&"tick" if $Inspect.page == "drawer_lock" else &"click")

func _open_child_drawer() -> void:
	sfx.play(&"drawer")
	return_page = ""
	$Inspect.show_page("drawer", progress, false)
	_refresh()

func _open_chest() -> void:
	sfx.play(&"drawer")
	$Inspect.open_page("case", progress, true)
	_refresh()

func _cover(target: Control) -> void:
	var mist := Mist.new()
	mist.cover(target)
	mist.attempted.connect(func():
		$Feedback.display("Санахгүй байна…", target.get_global_rect())
	)
	memory_blurs[target.name] = mist

func _restore_memories(s: Progress, adult: bool) -> void:
	memory_blurs[&"Board"].restore(s.constellation_done)
	memory_blurs[&"Clock"].restore(s.poster_done())
	memory_blurs[&"Notebook"].restore(s.poster_done())
	memory_blurs[&"Toy"].restore(s.computer)
	$Child/Study/Notebook.visible = s.poster_done() and 0 not in s.carried_books and 0 not in s.returned_books
	# Independent milestones keep the same result for any puzzle order or reconnect.
	var milestones := [s.constellation_done, s.poster_done(), s.bloomed(), s.night,
		s.computer, s.music, s.books_solved(), s.box_open()]
	var amount := float(milestones.count(true)) / milestones.size()
	$MemoryColor.visible = not adult
	if amount == memory_target:
		return
	if memory_tween:
		memory_tween.kill()
	var tint := ADULT_START.lerp(ADULT_WARM, amount)
	if memory_target < 0.0:
		$MemoryColor.material.set_shader_parameter("restored", amount)
		$Adult.modulate = tint
	else:
		memory_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		memory_tween.tween_property($MemoryColor.material, "shader_parameter/restored", amount, 0.95)
		memory_tween.tween_property($Adult, "modulate", tint, 0.95)
	memory_target = amount

func _collect(pickup: Pickup) -> void:
	if role != Role.ADULT or not pickup.is_visible_in_tree():
		return
	if pickup.item == Pickup.BATTERY:
		progress.battery_taken = true
	elif pickup.item == Pickup.CAN:
		progress.can_taken = true
	else:
		progress.collect_paper(pickup.item)
	_refresh()

func _setup_seed() -> void:
	seed.texture_normal = child_plant.seed_texture()
	seed.texture_filter = TEXTURE_FILTER_NEAREST
	seed.ignore_texture_size = true
	seed.stretch_mode = TextureButton.STRETCH_SCALE
	seed.size = Vector2(44, 44)
	seed.position = Vector2(240, 510)
	seed.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	seed.hide()
	$Child/Bedroom.add_child(seed)
	seed.pressed.connect(_take_seed)
	seed_icon.texture = seed.texture_normal
	seed_icon.texture_filter = TEXTURE_FILTER_NEAREST
	seed_icon.custom_minimum_size = Vector2(44, 44)
	seed_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_icon.mouse_filter = Control.MOUSE_FILTER_STOP
	seed_icon.mouse_default_cursor_shape = Control.CURSOR_DRAG
	seed_icon.hide()
	$Inventory.add_child(seed_icon)
	seed_icon.set_drag_forwarding(_drag_seed, Callable(), Callable())
	child_plant.set_drag_forwarding(Callable(), _accept_seed, _plant_seed)

func _take_seed() -> void:
	if role == Role.CHILD and seed.is_visible_in_tree() and not $Inspect.visible:
		progress.seed_taken = true
		_refresh()

func _drag_seed(_point: Vector2) -> Variant:
	if not _accept_seed(_point, "seed"):
		return null
	var preview := TextureRect.new()
	preview.texture = seed_icon.texture
	preview.texture_filter = TEXTURE_FILTER_NEAREST
	preview.size = Vector2(33, 33)
	seed_icon.set_drag_preview(preview)
	return "seed"

func _accept_seed(_point: Vector2, data: Variant) -> bool:
	return (data is String and data == "seed" and role == Role.CHILD and progress.seed_taken
		and not progress.seed_planted and not progress.sprouted() and (not $Inspect.visible or $Inspect.page == "plant"))

func _plant_seed(point: Vector2, data: Variant) -> void:
	if _accept_seed(point, data):
		_submit("plant")
		_refresh()

func _drag_can(_point: Vector2) -> Variant:
	if ($Inspect.visible and $Inspect.page != "plant") or not progress.can_taken or progress.watered or progress.watering or progress.sprouted():
		return null
	var preview := TextureRect.new()
	preview.texture = $Inventory/WateringCan.texture
	$Inventory/WateringCan.set_drag_preview(preview)
	return "watering_can"

func _accept_can(_point: Vector2, data: Variant) -> bool:
	return data is String and data == "watering_can" and not progress.watered and not progress.watering and not progress.sprouted()

func _pour_can(_point: Vector2, _data: Variant) -> void:
	_click("pour", adult_plant.get_global_rect())

func _stop_watering() -> void:
	progress.watering = false
	progress.watered = true
	_refresh()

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
	$Menu/One.disabled = online or number == 1
	$Menu/Two.disabled = online or number == 2
	$Menu/Status.text = "Тоглогч %d сонгогдлоо" % number

func _remote(changes: Dictionary) -> void:
	Net.apply(progress, changes)
	if room != null and not $Story.visible:
		_refresh()

## Entry point. Later the lobby can supply the number instead of the menu.
func main(number: int) -> void:
	if number not in [1, 2]:
		return
	online = Net.in_room
	sfx.reset()
	book_retry.stop()
	_select_player(number)
	role = Role.ADULT if number == 1 else Role.CHILD
	progress = Progress.new()
	if memory_tween:
		memory_tween.kill()
	memory_target = -1.0
	$MemoryColor.hide()
	$Adult.modulate = ADULT_START
	water_timer.stop()
	wall = 3
	line = 0
	pillow_open = false
	return_page = ""
	for tween in door_tweens:
		tween.kill()
	door_tweens.clear()
	for side in [$Adult, $Child]:
		side.get_node("Exit/Door").scale.x = 1.0
		side.get_node("Exit/Lock").show()
	$Inspect/Music.stop_audio()
	$Menu.hide()
	$Menu/Resume.show()
	$Menu/Play.visible = not online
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
	sfx.reset()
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
	if button.get_parent() == $Inspect/Music/Lid:
		return
	if button == child_plant or button == adult_plant:
		button.modulate = tint
	else:
		button.self_modulate = tint

func _unhandled_key_input(event: InputEvent) -> void:
	if $Ending.visible or not event is InputEventKey or not event.pressed or event.echo:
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
		elif $Inspect.page == "chest_lock":
			if event.keycode in [KEY_BACKSPACE, KEY_DELETE]:
				$Inspect/ChestLock.type_key(-1)
			elif event.keycode >= KEY_0 and event.keycode <= KEY_9:
				$Inspect/ChestLock.type_key(event.keycode - KEY_0)
			elif event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
				$Inspect/ChestLock.type_key(event.keycode - KEY_KP_0)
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
	if $Ending.visible:
		return
	if $Menu.visible:
		if online and action != "resume":
			return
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
	var was_tray: bool = $Inspect.visible and $Inspect/Container.visible
	match action:
		"left", "right":
			wall = wrapi(wall + (1 if action == "right" else -1), 0, room.get_child_count())
			_show_room(room)
		"close":
			$Inspect/Music.stop_audio()
			if not adult and $Inspect.page == "music":
				progress.reset_phrase()
			if $Inspect.visible and $Inspect.page in ["worksheet", "scraps", "drawer_lock"] and not return_page.is_empty():
				$Inspect.show_page(return_page, progress, adult)
			else:
				$Inspect.hide()
			return_page = ""
		"listen":
			if adult and progress.computer and $Inspect.visible and $Inspect.page == "pc":
				_submit("listen")
				$Inspect/Music.play_recording($Inspect/Computer/Recording)
		"insert_cross", "insert_ring":
			if $Inspect.visible and $Inspect.page == "compartment":
				reason = _submit(action)
		"take_cross", "key":
			var page := "compartment" if action == "key" else ("case" if adult else "music")
			if $Inspect.visible and $Inspect.page == page:
				reason = _submit(action)
		"pillow":
			pillow_open = not pillow_open
			sfx.play(&"click")
		"digital_clock":
			if progress.clock_powered:
				$Inspect.open_detail(action, $Adult/Bedroom/Clock, progress, room.modulate)
			else:
				reason = _submit(action)
		"pour":
			if adult:
				reason = _submit("plant")
		"plant":
			if not $Inspect.visible:
				$Inspect.open_plant(adult_plant if adult else child_plant, progress, adult)
			elif $Inspect.page == "plant":
				reason = _submit(action)
		"mirror":
			$Inspect.open_detail(action, room.get_node("Exit/Mirror"), progress, room.modulate)
		"study_board":
			$Inspect.open_page(action, progress, adult)
		"pc":
			$Inspect.open_page(action, progress, adult)
			$Inspect/Computer.open_from($Adult/Study/Laptop/Screen)
		"case":
			var locked := adult and not progress.chest_open
			$Inspect.open_page("chest_lock" if locked else "case", progress, adult)
		"worksheet":
			if not adult and (not $Inspect.visible or $Inspect.page == "study_board"):
				return_page = "study_board" if not progress.notes_taken else ""
				$Inspect.open_page(action, progress, false)
		"scraps":
			if Progress.owns_scrap(adult, rewards.reading) and progress.has_scrap(rewards.reading):
				if not $Inspect.visible or $Inspect.page != "scraps":
					return_page = "chest_lock" if $Inspect.visible and $Inspect.page == "chest_lock" else ""
				$Inspect.open_page(action, progress, adult)
		"drawer":
			$Inspect.open_page("drawer", progress, adult)
		"drawer_lock":
			if not adult and not progress.drawer_open and $Inspect.visible and $Inspect.page == "drawer":
				return_page = "drawer"
				$Inspect.open_page(action, progress, false)
		"music":
			if not adult and progress.can_open_music():
				$Inspect.open_page(action, progress, false)
		"nightstand", "desk_upper", "desk_lower", "compartment":
			$Inspect.open_page(action, progress, adult)
		"clock", "hour", "minute":
			if not $Inspect.visible:
				$Inspect.open_page("clock", progress, false)
				$Child/Bedroom/Clock.hide()
				$Inspect.visibility_changed.connect($Child/Bedroom/Clock.show, CONNECT_ONE_SHOT)
			elif $Inspect.page == "clock" and action != "clock" and not progress.night:
				reason = _submit(action)
				sfx.play(&"tick")
				if progress.night:
					$Inspect.hide()
		"poster":
			$Inspect.open_page("poster", progress, adult)
		_:
			if action.right(1).is_valid_int():
				var index := int(action.right(1))
				var operation := action.left(-1)
				match operation:
					"take":
						if not adult:
							progress.take_book($Inspect.page if $Inspect.visible else "desk", index)
					"hold":
						if index in progress.carried_books:
							progress.held_book = index
							sfx.play(&"click")
					"place":
						if not adult and index in Progress.MISSING_BOOKS and index not in progress.returned_books:
							reason = progress.place_book(index)
					"book":
						# Ignore wrong and out-of-turn presses without refreshing or sending a patch.
						if (online and (not Net.in_room or not Net.partner_here)) or progress.visible_book(not adult) != index:
							return
						sfx.play(&"click")
						_submit(operation, index)
					"note":
						if adult or not $Inspect.visible or $Inspect.page != "music":
							return
						if progress.music_parts[index] == 1:
							progress.install_key(index)
						elif progress.keys_ready():
							if progress.notes == 0:
								sfx.stop(&"error")
							$Inspect/Music.play_key(index)
							reason = _submit(operation, index)
							if not reason.is_empty():
								sfx.later(&"error", 0.46)
						else:
							reason = "Хөгжмийн товч дутуу байна."
					"digit":
						if adult and not progress.computer:
							if progress.digits.is_empty():
								sfx.stop(&"error")
							sfx.play(&"click")
							reason = _submit(operation, index)
							if not reason.is_empty():
								sfx.later(&"error", 0.09)
					_:
						reason = _submit(operation, index)
			else:
				reason = _submit(action)
	if action == "close" and was_tray:
		sfx.play(&"drawer", 1.14)
	elif not was_tray and $Inspect.visible and $Inspect/Container.visible and action != "close":
		sfx.play(&"drawer")
	elif action in ["clear", "backspace", "drawer_lock", "worksheet", "scraps"]:
		sfx.play(&"click")
	_refresh()
	if $Inspect.visible and $Inspect.page == "pc":
		target = Rect2(600, 188, 80, 1)
	$Feedback.display(reason, target)

func _submit(action: String, index := 0) -> String:
	if action in ["plant", "reset_plant"] and Net.in_room and role == Role.CHILD and progress.sprouted():
		if not progress.bloomed():
			progress.child_plant_taps += 1
			if action == "reset_plant":
				progress.child_reset_at = progress.child_plant_taps
		return ""
	return progress.apply(role == Role.ADULT, action, index)

func _retry_book() -> void:
	if online and Net.in_room and Net.partner_here:
		Net.retry_books(progress)

func _refresh() -> void:
	var adult := role == Role.ADULT
	var s := progress
	s.reconcile_poster()
	if adult or not Net.in_room:
		# Only the Adult resolves shared growth, even when both actions arrive together.
		if s.watered and s.seed_planted and not s.sprouted():
			s.sprout()
		s.apply_child_taps()
	# Send after resolving shared state, before refreshing room art and audio.
	var retry_books := s.sync_books(adult, online and not Net.direct_turns)
	Net.push(progress)
	$HUD.visible = not $Inspect.visible
	var page: String = $Inspect.page if $Inspect.visible else ""
	$Inspect/Poster.refresh(s, adult, page)
	for pickup in pickups:
		pickup.visible = adult and pickup.available(s, page, pillow_open)
	_restore_memories(s, adult)
	$Inspect/Board.refresh(s, adult)
	if retry_books:
		if book_retry.is_stopped():
			book_retry.start()
	else:
		book_retry.stop()
	$Adult/Library/Books.show_clue(s.visible_book(true) if adult or not online else -1)
	$Child/Library.refresh(s, not adult or not online)
	$Inventory/Cross.visible = (s.adult_cross_taken and not s.adult_cross_set) if adult else (s.cross_taken and not s.cross_set)
	$Inventory/Ring.visible = (s.adult_ring_taken and not s.adult_ring_set) if adult else (s.ring_taken and not s.ring_set)
	seed.visible = not adult and pillow_open and not s.seed_taken and not s.sprouted()
	seed_icon.visible = not adult and s.seed_taken and not s.seed_planted and not s.sprouted()
	$Inventory/WateringCan.visible = adult and s.can_taken and not s.watered and not s.sprouted() and not s.watering
	# Water stays in the soil after the animation finishes.
	if s.watering and water_timer.is_stopped() and (adult or not Net.in_room):
		water_timer.start(Progress.WATER_SECONDS)
	elif not s.watering:
		water_timer.stop()
	adult_plant.refresh(s)
	child_plant.refresh(s)
	$Inventory/Battery.visible = adult and s.battery_count() > 0
	$Inventory/Key.visible = s.has_key(adult)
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
	$Inspect/Worksheet.update_items(s, not adult and page == "drawer")
	$Inventory/Worksheet.visible = not adult and s.notes_taken
	rewards.refresh(s, adult, page)
	$Inventory.visible = $Inventory.get_children().any(func(item): return item.visible)
	if adult:
		$Adult/Bedroom/Pillow.position = Vector2(355, 443) if pillow_open else Vector2(193, 482)
		$Adult/Bedroom/Clock/Display.visible = s.clock_powered
	else:
		$Child/Bedroom/Pillow.position = Vector2(358, 436) if pillow_open else Vector2(198, 475)
		$Child/Bedroom/Clock/Hour.rotation_degrees = s.hour_angle()
		$Child/Bedroom/Clock/Minute.rotation_degrees = s.tick * 30
		$Child.modulate = NIGHT_TINT if s.night else Color.WHITE
		$Child/Study/Day.visible = not s.night
		$Child/Study/Night.visible = s.night
	if $Inspect.visible:
		$Inspect.show_page($Inspect.page, s, adult)
	sfx.sync(s, adult, (adult_plant if adult else child_plant).is_visible_in_tree())
	if s.adult_door_open:
		_open_door($Adult/Exit)
	if s.child_door_open:
		_open_door($Child/Exit)
	if s.adult_door_open and s.child_door_open and not $Ending.visible:
		_finish_game()

func _open_door(exit_wall: Control) -> void:
	var lock := exit_wall.get_node("Lock") as CanvasItem
	if not lock.visible:
		return
	lock.hide()
	var tween := create_tween()
	door_tweens.append(tween)
	tween.tween_property(exit_wall.get_node("Door"), "scale:x", 0.12, 0.48)

func _finish_game() -> void:
	$Feedback.dismiss()
	$Inspect/Music.stop_audio()
	$Inspect.hide()
	$Menu.hide()
	$HUD.hide()
	$Inventory.hide()
	if has_node("Lobby"):
		$Lobby.queue_free()
	$Ending.modulate.a = 0.0
	$Ending.show()
	var fade := create_tween()
	fade.tween_interval(0.65)
	fade.tween_property($Ending, "modulate:a", 1.0, 0.45)
	fade.tween_interval(2.0)
	await fade.finished
	Net.leave_room()
	get_tree().reload_current_scene()
