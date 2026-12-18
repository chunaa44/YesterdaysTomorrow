extends TextureButton

const Progress = preload("res://core/progress.gd")
@export var adult := false
@onready var leaves := [$LeafLeft, $LeafRight, $TopLeft, $TopRight]
var previous: Progress
var stage := -1
var pouring := false
var pour_time := 0.0
var growth: Tween
var ring_fall: Tween
var landing: Vector2

func _ready() -> void:
	set_process(false)
	$Stem.pivot_offset = Vector2($Stem.size.x / 2, $Stem.size.y)
	$Pot.pivot_offset = Vector2($Pot.size.x / 2, $Pot.size.y)
	$Bloom.pivot_offset = $Bloom.size / 2
	for i in leaves.size():
		var leaf: TextureRect = leaves[i]
		leaf.pivot_offset = Vector2(leaf.size.x if i % 2 == 0 else 0.0, leaf.size.y)
	if adult:
		landing = $FlowerRing.position
		$FlowerRing.pivot_offset = $FlowerRing.size / 2

func _has_point(point: Vector2) -> bool:
	# Leave the paper next to the pot accessible through the empty margin.
	return point.x >= $Pot.position.x and point.x < $Pot.position.x + $Pot.size.x and point.y >= 0 and point.y < size.y

func refresh(state: Progress) -> void:
	if previous != state:
		previous = state
		stage = -1
		if ring_fall:
			ring_fall.kill()
		_set_pour(false)
	if pouring != state.watering:
		_set_pour(state.watering)
	if stage != state.plant_stage:
		var animate := stage >= 0
		stage = state.plant_stage
		_grow(animate)
		if adult and stage == Progress.BLOOM and not state.adult_ring_taken:
			_drop_ring(animate)
	if adult:
		$FlowerRing.visible = stage == Progress.BLOOM and not state.adult_ring_taken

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

func _grow(animate: bool) -> void:
	if growth:
		growth.kill()
	growth = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	$Stem.visible = stage > 0
	var length := 1.0 if stage >= 4 else (0.59 if stage >= 2 else 0.39)
	if stage <= 1:
		$Stem.scale.y = 0.0
	growth.tween_property($Stem, "scale:y", length, 0.24 if animate else 0.0)
	for i in leaves.size():
		var leaf: TextureRect = leaves[i]
		leaf.visible = stage >= i + 2
		leaf.scale = Vector2.ONE
		if animate and stage == i + 2:
			growth.tween_property(leaf, "scale", Vector2.ONE, 0.25).from(Vector2.ZERO).set_delay(0.12)
	$Bloom.visible = stage == Progress.BLOOM
	$Bloom.scale = Vector2.ONE
	if animate and $Bloom.visible:
		growth.tween_property($Bloom, "scale", Vector2.ONE, 0.42).from(Vector2.ZERO).set_trans(Tween.TRANS_BACK)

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
	ring_fall.tween_interval(0.38)
	ring_fall.tween_property(token, "scale", Vector2.ONE, 0.19)
	ring_fall.tween_property(token, "position:x", landing.x, 0.64).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ring_fall.parallel().tween_property(token, "position:y", landing.y, 0.64).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ring_fall.tween_property(token, "position:y", landing.y - 6.0, 0.09)
	ring_fall.tween_property(token, "position:y", landing.y, 0.1)
	ring_fall.tween_callback(token.set_disabled.bind(false))
