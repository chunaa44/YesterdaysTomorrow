extends TextureButton

const Progress = preload("res://core/progress.gd")
# Stem centers measured in pot widths, heights relative to the tallest stem.
const STEM_X := [0.0, -0.31, 0.31, -0.155, 0.155, -0.445, 0.445]
const STEM_HEIGHT := [1.0, 0.34, 0.34, 0.68, 0.68, 0.2, 0.2]
@export var adult := false
@onready var leaves: Array[TextureRect] = [$LeafLeft, $LeafRight, $TopLeft, $TopRight]
@onready var stems: Array[TextureRect] = [$Stem]
var previous: Progress
var flower_visible := false
var counts := Vector2i(-1, -1)
var pouring := false
var pour_time := 0.0
var growth: Tween
var ring_fall: Tween
var landing: Vector2
var base: Vector2
var height: float
var width: float

static func seed_texture() -> Texture2D:
	var image := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	var shape := [
		"..#####..",
		".#hhhbb#.",
		"#hbbbbbb#",
		"#bbbaaaa#",
		".#aaaaa#.",
		"..#####..",
		"..sssss..",
	]
	var colors := {"#":"482334", "h":"ffe19a", "b":"efaa48", "a":"b9612c", "s":"69362966"}
	for origin in [Vector2i(6, 3), Vector2i(1, 11), Vector2i(12, 10)]:
		for y in shape.size():
			for x in shape[y].length():
				var pixel: String = shape[y][x]
				if pixel in colors:
					image.set_pixel(origin.x + x, origin.y + y, Color(colors[pixel]))
	return ImageTexture.create_from_image(image)

func _ready() -> void:
	set_process(false)
	width = $Pot.size.x
	base = Vector2(size.x * 0.5, $Pot.position.y + 2)
	height = base.y - $Stem.position.y
	for i in range(1, Progress.PLANT_LIMIT):
		var stem := $Stem.duplicate() as TextureRect
		add_child(stem)
		move_child(stem, 1)
		stems.append(stem)
	for i in range(leaves.size(), Progress.PLANT_LIMIT):
		var leaf := leaves[i % 2].duplicate() as TextureRect
		add_child(leaf)
		move_child(leaf, $Pot.get_index())
		leaves.append(leaf)
	$Pot.pivot_offset = $Pot.size * 0.5
	$Bloom.pivot_offset = Vector2($Bloom.size.x / 2, $Bloom.size.y - 3)
	if adult:
		landing = $FlowerRing.position
		$FlowerRing.pivot_offset = $FlowerRing.size / 2

func _has_point(point: Vector2) -> bool:
	# Leave the paper next to the pot accessible through the empty margin.
	return point.x >= $Pot.position.x and point.x < $Pot.position.x + $Pot.size.x and point.y >= 0 and point.y < size.y

func refresh(state: Progress) -> void:
	$Pot.self_modulate = Color("a6c9e6") if state.watered and not state.sprouted() else Color.WHITE
	if previous != state:
		previous = state
		counts = Vector2i(-1, -1)
		if ring_fall:
			ring_fall.kill()
		_set_pour(false)
	if pouring != state.watering:
		_set_pour(state.watering)
	var next := state.plant_display(adult)
	if counts != next or flower_visible != state.bloomed():
		flower_visible = state.bloomed()
		var animate := counts.x >= 0
		_grow(next, state.bloomed(), animate)
		counts = next
		if adult and state.bloomed() and not state.adult_ring_taken:
			_drop_ring(animate)
	if adult:
		$FlowerRing.visible = state.bloomed() and not state.adult_ring_taken

func _set_pour(enabled: bool) -> void:
	pouring = enabled
	pour_time = 0.0
	set_process(enabled)
	$Pot.rotation = 0.0
	if adult:
		$Can.visible = enabled
		$Can.rotation = 0.0
		$Drops.visible = enabled
		$Drops.emitting = false

func _process(delta: float) -> void:
	pour_time += delta
	if not adult:
		$Pot.rotation = 0.044 * sin(pour_time * 19.0) if pour_time < Progress.WATER_SECONDS else 0.0
		return
	# The emitter is at the lowered nozzle. Last drops land before the can disappears.
	var remaining := Progress.WATER_SECONDS - pour_time
	var tilt := smoothstep(0.0, 0.32, minf(pour_time, remaining))
	$Can.rotation = 1.10 * tilt
	$Drops.emitting = pour_time >= 0.32 and remaining > $Drops.lifetime

func _grow(next: Vector2i, bloom: bool, animate: bool) -> void:
	if growth:
		growth.kill()
	if animate:
		growth = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in stems.size():
		var stem := stems[i]
		if animate and i >= next.y and i < counts.y:
			growth.tween_property(stem, "scale:y", 0.0, 0.24).set_ease(Tween.EASE_IN)
			growth.tween_callback(stem.hide).set_delay(0.25)
			continue
		stem.visible = i < next.y
		if not stem.visible:
			continue
		stem.size = Vector2(width * (0.115 if next.y <= 3 else 0.084), height * STEM_HEIGHT[i])
		stem.pivot_offset = Vector2(stem.size.x * 0.5, stem.size.y)
		stem.position = base + Vector2(STEM_X[i] * width, 0) - stem.pivot_offset
		stem.scale = Vector2.ONE
		if animate and i >= counts.y:
			growth.tween_property(stem, "scale:y", 1.0, 0.22).from(0.0)
	for i in leaves.size():
		var leaf := leaves[i]
		# Reuse the same nodes so a new move can interrupt a fall safely.
		leaf.modulate.a = 1.0
		if animate and i >= next.x and i < counts.x:
			_fall(leaf, i)
			continue
		leaf.visible = i < next.x
		if not leaf.visible:
			continue
		var old_anchor := leaf.position + leaf.pivot_offset
		var old_rotation := leaf.rotation
		_place_leaf(leaf, i, next)
		leaf.scale = Vector2.ONE
		if not animate:
			continue
		if i >= counts.x:
			var delay := 0.06 * (i - counts.x) + (0.12 if next.y > counts.y else 0.0)
			leaf.scale = Vector2.ZERO
			growth.tween_property(leaf, "scale", Vector2.ONE, 0.28).set_delay(delay).set_trans(Tween.TRANS_BACK)
		else:
			growth.tween_property(leaf, "position", leaf.position, 0.23).from(old_anchor - leaf.pivot_offset)
			growth.tween_property(leaf, "rotation", leaf.rotation, 0.23).from(old_rotation)
	$Bloom.visible = bloom
	$Bloom.scale = Vector2.ONE
	if animate and bloom:
		$Bloom.scale = Vector2.ZERO
		growth.tween_property($Bloom, "scale", Vector2.ONE, 0.38).set_delay(0.24).set_trans(Tween.TRANS_BACK)

func _fall(leaf: TextureRect, i: int) -> void:
	var side := -1.0 if i % 2 == 0 else 1.0
	var duration := 0.42 + 0.04 * (i % 3)
	var drop := maxf(height * 0.24, base.y - leaf.position.y - leaf.size.y * 0.5)
	growth.tween_property(leaf, "position:x", leaf.position.x + side * width * 0.19, duration)
	growth.tween_property(leaf, "position:y", leaf.position.y + drop, duration).set_ease(Tween.EASE_IN)
	growth.tween_property(leaf, "rotation", leaf.rotation + side * 1.3, duration)
	growth.tween_property(leaf, "modulate:a", 0.0, 0.18).set_delay(duration - 0.18)
	growth.tween_callback(leaf.hide).set_delay(duration)

func _place_leaf(leaf: TextureRect, i: int, next: Vector2i) -> void:
	var left := i % 2 == 0
	var anchor := base
	leaf.rotation = 0
	if next.y == 0:
		# With no stems the leaves spread out directly from the soil.
		var spread := float(i) / (next.x - 1) * 2.0 - 1.0 if next.x > 1 else 0.0
		var angle := spread * 0.95
		leaf.size = Vector2(width * (0.21 if next.x > 5 else 0.27), height * 0.29)
		leaf.rotation = angle + (1 if left else -1) * atan2(leaf.size.x, leaf.size.y)
		anchor.x += spread * width * 0.39
		anchor.y -= 1
	elif i < 2 and next.y > i + 1:
		leaf.size = Vector2(width * 0.34, height * 0.29)
		anchor += Vector2(width * STEM_X[i + 1], -height * 0.29)
	else:
		var first := mini(next.y - 1, 2)
		var rows := maxi(next.x - first, 1)
		var gap := minf(0.15, 0.73 / rows)
		anchor.y -= height * (0.77 - (i - first) * gap)
		leaf.size = Vector2(width * (0.34 if rows <= 4 else 0.28), height * gap * 1.55)
	leaf.pivot_offset = Vector2(leaf.size.x if left else 0.0, leaf.size.y)
	leaf.position = anchor - leaf.pivot_offset

func _drop_ring(animate: bool) -> void:
	var token := $FlowerRing as TextureButton
	token.position = landing
	token.scale = Vector2.ONE
	token.disabled = false
	if not animate:
		return
	token.disabled = true
	token.position = $Bloom.position + ($Bloom.size - token.size) / 2
	token.scale = Vector2.ZERO
	ring_fall = create_tween()
	ring_fall.tween_interval(0.62)
	ring_fall.tween_property(token, "scale", Vector2.ONE, 0.19)
	ring_fall.tween_property(token, "position:x", landing.x, 0.64).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ring_fall.parallel().tween_property(token, "position:y", landing.y, 0.64).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ring_fall.tween_property(token, "position:y", landing.y - 6.0, 0.09)
	ring_fall.tween_property(token, "position:y", landing.y, 0.1)
	ring_fall.tween_callback(token.set_disabled.bind(false))
