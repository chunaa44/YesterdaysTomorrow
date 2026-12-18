@tool
extends TextureButton
## Edit position, size and rotation directly in the room or in Container/Tray.
## "drawer" is the top desk drawer and "compartment" is the exit cabinet.
const BATTERY := 0
const CAN := 1
const WATERING_CAN = preload("res://assets/items/watering_can.png")
const CELL = preload("res://assets/items/battery.svg")
const PAPER_SIDE = preload("res://assets/items/paper_side.png")

@export_enum("Battery:0", "Watering can:1", "Paper 2:2", "Paper 3:3", "Paper 4:4", "Paper 5:5", "Paper 6:6")
var item: int = 2:
	set(value):
		item = value
		queue_redraw()

@export_enum("room", "pillow", "drawer", "desk_lower", "nightstand", "compartment")
var hiding_place: String = "room"

## A narrow edge with extra clickable space on both sides.
@export var side_view := false:
	set(value):
		side_view = value
		queue_redraw()

func available(state, page: String, pillow_open: bool) -> bool:
	if item == BATTERY:
		if state.battery_taken:
			return false
	elif item == CAN:
		if state.can_taken:
			return false
	elif item in state.found_papers:
		return false
	match hiding_place:
		"room": return true
		"pillow": return pillow_open
		_: return hiding_place == page

func _draw() -> void:
	if item == CAN:
		draw_texture_rect(WATERING_CAN, Rect2(Vector2.ZERO, size), false)
		return
	if item == BATTERY:
		var scale_factor := minf(size.x / CELL.get_width(), size.y / CELL.get_height())
		var extent := CELL.get_size() * scale_factor
		draw_texture_rect(CELL, Rect2((size - extent) / 2, extent), false)
		return
	if side_view:
		var width := minf(size.x, roundf(size.y / 5.0))
		draw_texture_rect(PAPER_SIDE, Rect2(roundf((size.x - width) / 2), 0, width, size.y), false)
		return
	# Keep the numbered face hidden until pickup.
	var rect := Rect2(Vector2.ZERO, size)
	var edge := maxf(2, roundf(size.x * .022))
	draw_rect(rect, Color("423942"))
	draw_rect(rect.grow(-edge), Color("fff9e8"))
	var fold := minf(size.x, size.y) * .2
	var corner := size - Vector2.ONE * edge
	draw_colored_polygon(PackedVector2Array([corner, corner - Vector2(fold, 0),
		corner - Vector2(0, fold)]), Color("c7bdaa"))
