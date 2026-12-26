extends Control

const Progress = preload("res://core/progress.gd")
const Pickup = preload("res://puzzles/hidden_item.gd")
var page := ""
var opening: Tween

func _ready() -> void:
	$ResetPlant.draw.connect(_draw_reset)

func _draw_reset() -> void:
	var button := $ResetPlant as Button
	var center := button.size * 0.5
	button.draw_circle(center, 27, Color(0.1, 0.07, 0.06, 0.66))
	var ink := Color("#fff2d6")
	button.draw_arc(center, 14, -PI * 0.52, PI * 1.22, 32, ink, 4, true)
	button.draw_colored_polygon(PackedVector2Array([Vector2(17, 14), Vector2(17, 29), Vector2(32, 29)]), ink)

# Move the live plant so drops, leaves and the falling ring keep animating across zoom.
func open_plant(plant: TextureButton, s: Progress, adult: bool) -> void:
	var parent := plant.get_parent()
	var index := plant.get_index()
	var start := plant.position
	var original_scale := plant.scale
	var tint := plant.modulate
	var z := minf(780.0 / plant.size.x, 478.0 / plant.size.y)
	show_page("plant", s, adult)
	plant.reparent(self, false)
	plant.modulate = parent.modulate * parent.get_parent().modulate
	plant.scale = Vector2.ONE * z
	plant.position = (Vector2(640, 343) - plant.size * z * 0.5).round()
	visibility_changed.connect(func():
		plant.reparent(parent, false)
		parent.move_child(plant, index)
		plant.position = start
		plant.scale = original_scale
		plant.modulate = tint
	, CONNECT_ONE_SHOT)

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
	var body: Control = $Container/AdultChest if $Container/AdultChest.visible else $Container
	var tray: Control = body.get_node("Tray")
	var lid: Control = body.get_node("Lid")
	opening = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opening.tween_property(tray, "position:y", 0.0, 0.24).from(-56.0)
	if lid.visible:
		lid.pivot_offset = Vector2(640, 245)
		opening.tween_property(lid, "scale:y", 1.0, 0.24).from(0.05)

func show_page(id: String, s: Progress, adult: bool) -> void:
	page = id
	show()
	var tray := id in ["desk_upper", "desk_lower", "drawer", "nightstand", "compartment", "case"]
	$ResetPlant.visible = id == "plant" and s.sprouted() and not s.bloomed() and s.plant_display(adult) != Vector2i(0, 1)
	$Detail.visible = id in ["mirror", "digital_clock"]
	var side_sheet := id == "worksheet" and not s.notes_taken
	$Board.visible = id == "study_board" or side_sheet
	$Worksheet.visible = id in ["worksheet", "drawer_lock"]
	if $Worksheet.visible:
		$Worksheet.refresh(s, id == "drawer_lock", side_sheet)
	$Worksheet.arrange($Board, side_sheet)
	$ChestLock.visible = id == "chest_lock"
	$ChestCross.visible = id == "case" and adult and s.chest_open and not s.adult_cross_taken
	if $ChestLock.visible:
		$ChestLock.refresh(s)
	$Poster.visible = id == "poster"
	$Shade.color.a = 0.34 if tray or id in ["plant", "mirror", "clock", "digital_clock", "pc"] else 0.62
	$Clock.visible = id == "clock"
	$Computer.visible = id == "pc" and adult
	if $Computer.visible:
		$Computer.refresh(s)
	$Music.visible = id == "music"
	if $Music.visible:
		$Music.refresh(s)
	$Container.visible = tray
	var adult_chest := adult and id == "case"
	$Container/AdultChest.visible = adult_chest
	$Container/Tray.visible = not adult_chest
	$Container.modulate = Color(0.62, 0.78, 1.14) if adult and not adult_chest else Color.WHITE
	# Keep the backs of the numbered pieces white even under the drawer tint.
	for item in $Container/Tray.get_children():
		if item is Pickup and item.item > Pickup.CAN:
			item.self_modulate = Color.WHITE / $Container.modulate
	for index in Progress.MISSING_BOOKS:
		if Progress.MISSING_BOOKS[index] == "desk":
			continue
		var available: bool = not adult and id == Progress.MISSING_BOOKS[index]
		$Container/Tray.get_node("Book%d" % index).visible = available and index not in s.carried_books and index not in s.returned_books
	$Container/Lid.visible = id == "case" and not adult
	$Container/Tray/ShapeBox.visible = id == "compartment"
	if id == "compartment":
		$Container/Tray/ShapeBox.refresh(s, adult)
	if id == "clock":
		$Clock/Hour.rotation_degrees = s.hour_angle()
		$Clock/Minute.rotation_degrees = s.tick * 30
