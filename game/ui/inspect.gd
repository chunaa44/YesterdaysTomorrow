extends Control

const Progress = preload("res://core/progress.gd")
var page := ""
var opening: Tween

func blocked_reason(id: String, s: Progress, adult: bool) -> String:
	match id:
		"clock":
			if not adult: return "Цаг зогсчихож."
		"pc":
			if not s.night: return "Компьютер асахгүй байна."
		"window":
			if not adult or not s.night: return "Гадаа хэт гэрэлтэй байна."
		"note_hint":
			if not s.light: return "Бичиг нь бүдэг, уншигдахгүй байна."
	return ""

func open_detail(id: String, source: TextureButton, s: Progress) -> void:
	# Keep all visible parts of the room object in its close-up.
	for previous in $Detail.get_children():
		previous.queue_free()
	var art := source.duplicate(0) as TextureButton
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.self_modulate = Color.WHITE
	art.modulate = Color.WHITE
	$Detail.add_child(art)
	var zoom := minf(800.0 / source.size.x, 520.0 / source.size.y)
	art.scale = Vector2.ONE * zoom
	art.position = (Vector2(640, 331) - source.size * zoom / 2.0).round()
	show_page(id, s, false)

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
	var tray := desk_drawer or id in ["drawer", "compartment", "case"]
	$Detail.visible = id in ["study_board", "study_photo", "plant"]
	$Shade.color.a = 0.34 if tray else 0.62
	$Card.visible = not tray and not $Detail.visible and id != "music"
	$Title.visible = $Card.visible
	$Title.text = ""
	$Body.text = ""
	$Body.visible = id in ["diary", "note_hint"] or (id == "pc" and s.computer)
	$Clock.visible = id == "clock"
	$HourStep.visible = $Clock.visible and not s.night
	$MinuteStep.visible = $HourStep.visible
	$Time.visible = $Clock.visible
	$Stars.visible = id == "window"
	$Computer.visible = id == "pc" and not s.computer
	$Music.visible = id == "music"
	$Music/Key1.visible = s.reed
	$Music/EmptySlot.visible = not s.reed
	$Container.visible = tray
	$Container/Tray/Papers.visible = not desk_drawer and (adult or id == "compartment")
	for index in Progress.MISSING_BOOKS:
		var available: bool = not adult and id == Progress.MISSING_BOOKS[index]
		$Container/Tray.get_node("Book%d" % index).visible = available and index not in s.carried_books and index not in s.returned_books
	$Container/Lid.visible = id == "case"
	$Container/Tray/Battery.visible = id == "drawer" and adult and not s.battery
	$Container/Tray/Note.visible = id == "case" and not adult
	$Container/Tray/FalseBottom.visible = id == "compartment" and adult and not s.lifted
	$Container/Tray/Key.visible = id == "compartment" and adult and s.lifted and not s.key
	match id:
		"note_hint":
			$Title.text = "Зургийн ард"
			$Body.text = "Миний нууц газар\n\nҮүдний шургуулганы давхар ёроол."
		"clock":
			$Title.text = "Ханын цаг"
			$Clock/Hour.rotation_degrees = s.hour * 30
			$Clock/Minute.rotation_degrees = s.tick * 30
			$Time.text = "%02d:%02d" % [s.hour, s.tick * 5]
		"diary":
			if adult:
				$Title.text = "Самбар дээрх тэмдэглэл"
				var order := PackedStringArray()
				for index in Progress.BOOK_ORDER:
					order.append(Progress.COLORS[index])
				$Body.text = "Миний дөрвөн ном\n\n" + "   ·   ".join(order)
			else:
				$Title.text = "Тэмдэглэлийн дэвтэр"
				$Body.text = "Орой %02d:%02d-д гэрэл унтардаг.\n\nНэг мөрийн оддын нийлбэр = нэг цифр" % [Progress.TARGET_HOUR, Progress.TARGET_TICK * 5]
		"window":
			$Title.text = "Цонхны цаана"
			for row in range(4):
				for col in range(4):
					var bit := 8 >> col
					$Stars.get_node("Star%d%d" % [row, col]).visible = (int(Progress.PIN[row]) & bit) != 0
		"pc":
			$Title.text = "Компьютер"
			if s.computer:
				$Body.text = "Хүүхэд насны аялгуу\n\n" + s.melody_text()
			else:
				$Computer/Display.text = s.digits + "_".repeat(Progress.PIN.length() - s.digits.length())
