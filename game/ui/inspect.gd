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
		"music":
			if not s.reed: return "Хөгжмийн нэг товч дутуу байна."
			if not s.computer: return "Аяны бичлэг алга."
		"note_hint":
			if not s.light: return "Бичиг нь бүдэг, уншигдахгүй байна."
	return ""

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
	var tray := id in ["drawer", "compartment", "case"]
	$Shade.color.a = 0.34 if tray else 0.62
	$Card.visible = not tray
	$Title.visible = not tray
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
	$Container.visible = tray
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
		"music":
			$Title.text = "Хөгжмийн хайрцаг"
