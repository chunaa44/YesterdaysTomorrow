extends Control

const Progress = preload("res://core/progress.gd")
var page := ""
var opening: Tween

func blocked_reason(id: String, s: Progress, adult: bool) -> String:
	match id:
		"pc":
			if not s.night: return "Компьютер асахгүй байна."
		"window":
			if adult or not s.night: return "Гадаа хэт гэрэлтэй байна."
		"note_hint":
			if not s.light: return "Бичиг нь бүдэг, уншигдахгүй байна."
	return ""

func open_detail(id: String, source: TextureButton, s: Progress, tint := Color.WHITE) -> void:
	# Keep all visible parts of the room object in its close-up.
	for previous in $Detail.get_children():
		previous.queue_free()
	var art := source.duplicate(Node.DUPLICATE_SCRIPTS if id == "digital_clock" else 0) as TextureButton
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.self_modulate = Color.WHITE
	art.modulate = tint
	$Detail.add_child(art)
	var zoom := minf(800.0 / source.size.x, 520.0 / source.size.y)
	art.scale = Vector2.ONE * zoom
	art.position = (Vector2(640, 331) - source.size * zoom / 2.0).round()
	show_page(id, s, false)
	if id in ["mirror", "digital_clock"]:
		var origin: Vector2 = $Detail.get_global_transform().affine_inverse() * source.global_position
		var reveal := art.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		reveal.tween_property(art, "position", art.position, 0.28).from(origin)
		reveal.tween_property(art, "scale", art.scale, 0.28).from(Vector2.ONE)
		if id == "mirror":
			var reflection := art.get_node("Reflection") as TextureRect
			reflection.modulate.a = 0.0
			reflection.show()
			reveal.tween_property(reflection, "modulate:a", 1.0, 0.3).set_delay(0.14)
		source.hide()
		visibility_changed.connect(source.show, CONNECT_ONE_SHOT)

func open_page(id: String, s: Progress, adult: bool) -> void:
	show_page(id, s, adult)
	if not $Container.visible:
		return
	if opening:
		opening.kill()
	$Container/Tray.position.y = -56
	$Container/Lid.pivot_offset = Vector2(640, 245)
	$Container/Lid.scale.y = 0.05
	opening = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opening.tween_property($Container/Tray, "position:y", 0.0, 0.24)
	opening.tween_property($Container/Lid, "scale:y", 1.0, 0.24)

func show_page(id: String, s: Progress, adult: bool) -> void:
	page = id
	show()
	var desk_drawer := id in ["desk_upper", "desk_lower"]
	var tray := desk_drawer or id in ["drawer", "nightstand", "compartment", "case"]
	$Detail.visible = id in ["study_board", "study_photo", "plant", "mirror", "digital_clock"]
	$Shade.color.a = 0.34 if tray or id in ["mirror", "clock", "digital_clock"] else 0.62
	$Card.visible = not tray and not $Detail.visible and id not in ["music", "clock"]
	$Title.visible = $Card.visible
	$Title.text = ""
	$Body.text = ""
	$Body.visible = id in ["diary", "note_hint"]
	$Clock.visible = id == "clock"
	$Stars.visible = id == "window"
	$Computer.visible = id == "pc" and not s.computer
	$Recording.visible = id == "pc" and s.computer and adult
	$Music.visible = id == "music"
	if $Music.visible:
		$Music.refresh(s)
	$Container.visible = tray
	$Container.modulate = Color(0.62, 0.78, 1.14) if adult and id in ["compartment", "nightstand"] else Color.WHITE
	$Container/Tray/Papers.visible = not desk_drawer and adult and id not in ["compartment", "nightstand"]
	for index in Progress.MISSING_BOOKS:
		var available: bool = not adult and id == Progress.MISSING_BOOKS[index]
		$Container/Tray.get_node("Book%d" % index).visible = available and index not in s.carried_books and index not in s.returned_books
	$Container/Lid.visible = id == "case"
	$Container/Tray/Battery.visible = adult and id in ["drawer", "nightstand"] and id not in s.battery_sources
	$Container/Tray/Battery.position.x = 558 if id == "nightstand" else 673
	$Container/Tray/Note.visible = id == "case" and not adult
	$Container/Tray/ShapeBox.visible = id == "compartment"
	if id == "compartment":
		$Container/Tray/ShapeBox.refresh(s)
	match id:
		"note_hint":
			$Title.text = "Зургийн ард"
			$Body.text = "Миний нууц газар\n\nҮүдний шургуулган дахь хайрцаг."
		"clock":
			$Clock/Hour.rotation_degrees = s.hour_angle()
			$Clock/Minute.rotation_degrees = s.tick * 30
		"diary":
			if adult:
				$Title.text = "Самбар дээрх тэмдэглэл"
				var order := PackedStringArray()
				for index in Progress.BOOK_ORDER:
					order.append(Progress.COLORS[index])
				$Body.text = "Миний дөрвөн ном\n\n" + "   ·   ".join(order)
			else:
				$Title.text = "Тэмдэглэлийн дэвтэр"
				$Body.text = "Нэг мөрийн оддын нийлбэр = нэг цифр"
		"window":
			$Title.text = "Цонхны цаана"
			for row in range(4):
				for col in range(4):
					var bit := 8 >> col
					$Stars.get_node("Star%d%d" % [row, col]).visible = (int(Progress.PIN[row]) & bit) != 0
		"pc":
			$Title.text = "Компьютер"
			if not s.computer:
				$Computer/Display.text = s.digits + "_".repeat(Progress.PIN.length() - s.digits.length())
