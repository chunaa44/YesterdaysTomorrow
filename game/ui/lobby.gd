extends Control
## Lobby overlay. main.gd adds it in _ready().
## Create or join a room, then the game starts once both players are in.

const PAPER := Color("#e8e4d9")
const GOLD := Color("#ddb76a")
const MAX_TRIES := 40

var started := false
var joined_ok := false
var role := "adult"
var code := ""
var tries := 0

var panel: ColorRect
var form: VBoxContainer
var status: Label
var banner: Label
var code_input: LineEdit


func _ready() -> void:
	name = "Lobby"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Net.room_created.connect(_on_created)
	Net.joined.connect(_on_joined)
	Net.partner_changed.connect(_on_partner)
	Net.failed.connect(_on_failed)
	Net.connection_lost.connect(_on_lost)


func _build() -> void:
	panel = ColorRect.new()
	panel.name = "Panel"
	panel.color = Color("#141414")
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	form = VBoxContainer.new()
	form.custom_minimum_size = Vector2(600, 0)
	form.add_theme_constant_override("separation", 16)
	center.add_child(form)

	_label("Yesterday's Tomorrow", 45, PAPER)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	form.add_child(gap)

	var roles := HBoxContainer.new()
	roles.alignment = BoxContainer.ALIGNMENT_CENTER
	roles.add_theme_constant_override("separation", 27)
	form.add_child(roles)
	var group := ButtonGroup.new()
	for entry in [["Adult", "Том хүн", "adult"], ["Child", "Хүүхэд", "child"]]:
		var caption: String = entry[1]
		var pick := _button(entry[0], caption)
		pick.toggle_mode = true
		pick.button_group = group
		pick.custom_minimum_size.x = 176
		pick.toggled.connect(func(active: bool):
			pick.text = ("▶ " if active else "") + caption
		)
		pick.button_pressed = entry[2] == role
		pick.pressed.connect(func(): role = entry[2])
		roles.add_child(pick)

	var create := _button("Create", "Өрөө үүсгэх")
	create.pressed.connect(_create_pressed)
	form.add_child(create)

	var join_row := HBoxContainer.new()
	join_row.alignment = BoxContainer.ALIGNMENT_CENTER
	join_row.add_theme_constant_override("separation", 24)
	form.add_child(join_row)
	code_input = LineEdit.new()
	code_input.name = "CodeInput"
	code_input.placeholder_text = "_ _ _ _"
	code_input.tooltip_text = "Өрөөний код"
	code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_input.caret_blink = true
	code_input.max_length = 4
	code_input.custom_minimum_size = Vector2(144, 52)
	code_input.add_theme_font_size_override("font_size", 27)
	code_input.add_theme_color_override("font_color", PAPER)
	code_input.add_theme_color_override("font_placeholder_color", PAPER)
	code_input.add_theme_color_override("caret_color", GOLD)
	for state in ["normal", "focus", "read_only"]:
		code_input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	code_input.text_submitted.connect(func(_text): _join_pressed())
	join_row.add_child(code_input)
	var join := _button("Join", "Нэгдэх")
	join.pressed.connect(_join_pressed)
	join_row.add_child(join)

	var offline := _button("Offline", "Дотооддоо турших")
	offline.add_theme_font_size_override("font_size", 24)
	offline.pressed.connect(queue_free)
	form.add_child(offline)

	status = _label("", 20, GOLD)
	status.custom_minimum_size = Vector2(0, 84)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	banner = Label.new()
	banner.name = "Banner"
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position = Vector2(16, 12)
	banner.add_theme_font_size_override("font_size", 20)
	banner.add_theme_color_override("font_color", GOLD)
	banner.add_theme_color_override("font_outline_color", Color(0.09, 0.1, 0.16))
	banner.add_theme_constant_override("outline_size", 8)
	add_child(banner)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	form.add_child(label)
	return label


func _button(button_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 27)
	button.add_theme_color_override("font_color", PAPER)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_color_override("font_" + state + "_color", GOLD)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0, 52)
	return button

func _set_form_enabled(enabled: bool) -> void:
	for button in panel.find_children("*", "Button", true, false):
		button.disabled = not enabled
	code_input.editable = enabled


func _start_connecting() -> void:
	tries = 0
	_set_form_enabled(false)
	status.text = "Сервертэй холбогдож байна…\n(Анх удаа нэг минут хүртэл үргэлжилж болно)"
	Net.queue.clear()
	Net.connect_to_server()


func _create_pressed() -> void:
	_start_connecting()
	Net.create_room()


func _join_pressed() -> void:
	code = code_input.text.strip_edges().to_upper()
	if code.length() != 4:
		status.text = "Өрөөний код 4 үсэгтэй байна."
		return
	_start_connecting()
	Net.join_room(code, role)


func _on_created(new_code: String) -> void:
	code = new_code
	Net.join_room(code, role)


func _on_joined(partner_here: bool) -> void:
	joined_ok = true
	if started:
		# reconnected: the server's saved state wins
		_show_partner(partner_here)
		Net.state_received.emit(Net.last.duplicate())
	elif partner_here:
		_start_game()
	else:
		status.text = "Өрөөний код: %s\nХамтрагчаа хүлээж байна…" % code


func _on_partner(here: bool) -> void:
	if started:
		_show_partner(here)
	elif here:
		_start_game()


func _show_partner(here: bool) -> void:
	banner.text = "Хамтрагч гарчихлаа. Буцаж ирэхийг хүлээж байна…"
	banner.visible = not here


func _start_game() -> void:
	started = true
	panel.hide()
	var game = get_parent()
	game.main(1 if role == "adult" else 2)
	Net.state_received.emit(Net.last.duplicate())


func _on_failed(reason: String) -> void:
	if started:
		# our old connection may still hold the seat, try again shortly
		await get_tree().create_timer(3.0).timeout
		Net.join_room(code, role)
		return
	_set_form_enabled(true)
	match reason:
		"no_room":
			status.text = "Ийм код бүхий өрөө олдсонгүй."
		"version_mismatch":
			status.text = "Тоглоомын хувилбар зөрж байна. Хуудсаа шинэчилнэ үү."
		"role_taken":
			status.text = "Энэ дүрийг өөр хүн сонгочихсон байна."
		_:
			status.text = "Алдаа гарлаа. Дахин оролдоно уу."


func _on_lost() -> void:
	if joined_ok:
		joined_ok = false
		Net.join_room(code, role)  # queued, sent after reconnecting
	if started:
		banner.text = "Холболт тасарлаа. Дахин холбогдож байна…"
		banner.show()
	else:
		tries += 1
		if tries > MAX_TRIES:
			Net.queue.clear()
			_set_form_enabled(true)
			status.text = "Сервертэй холбогдож чадсангүй."
			return
	await get_tree().create_timer(2.0).timeout
	Net.connect_to_server()
