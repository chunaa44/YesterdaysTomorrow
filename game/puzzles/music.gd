extends Control

const Progress = preload("res://core/progress.gd")
var playback: Tween
var player: Button
var opening: Tween
var solved := false
var presses: Dictionary = {}

func _ready() -> void:
	$Recording.pressed.connect(play_recording.bind($Recording))
	# Recesses stay empty even while the pointer crosses an uninstalled key.
	for i in 2:
		var recess := ColorRect.new()
		recess.position = Vector2(6 + i*275, 2)
		recess.size = Vector2(255, 120)
		recess.color = Color("211425")
		recess.mouse_filter = MOUSE_FILTER_IGNORE
		$Lid/Slots.add_child(recess)
	for i in range(Progress.MELODY.size()):
		var mark := ColorRect.new()
		mark.size = Vector2(18, 12)
		mark.position = Vector2(631 + (i - (Progress.MELODY.size()-1) / 2.0) * 36, 432)
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		$Beats.add_child(mark)

func _sound(index: int) -> void:
	get_node("Sound%d" % index).play()

func play_recording(control: Button) -> void:
	stop_audio()
	player = control
	playback = create_tween()
	for i in range(Progress.MELODY.size()):
		playback.tween_callback(_play_beat.bind(i))
		playback.tween_interval(0.54)
	playback.tween_callback(player.set.bind("beat", -1))

func _play_beat(i: int) -> void:
	player.beat = i
	$Sound0.stop()
	$Sound1.stop()
	if player.audible(i):
		_sound(Progress.MELODY[i])

func stop_audio() -> void:
	if playback:
		playback.kill()
	if player:
		player.beat = -1
	$Sound0.stop()
	$Sound1.stop()

func play_key(index: int) -> void:
	if solved or index not in range(2):
		return
	stop_audio()
	var key := $Lid.get_node("Key%d" % index) as TextureButton
	if presses.has(index):
		presses[index].kill()
	_sound(index)
	key.position.y = 85
	key.modulate = Color(1.45, 1.45, 1.45)
	var tween := create_tween().set_parallel()
	presses[index] = tween
	tween.tween_property(key, "position:y", 75.0, 0.16)
	tween.tween_property(key, "modulate", Color.WHITE, 0.24)

func refresh(state: Progress) -> void:
	for i in 2:
		var key := $Lid.get_node("Key%d" % i) as TextureButton
		# Keep a transparent drop target only for a key the player carries.
		key.visible = state.music_parts[i] > 0
		key.disabled = state.music or not key.visible or (state.music_parts[i] == 2 and not state.keys_ready())
		key.self_modulate = Color.WHITE if state.music_parts[i] == 2 else Color.TRANSPARENT
	$Cross.visible = state.music and not state.cross_taken
	$Recording.visible = state.keys_ready() and not state.music
	$Beats.visible = state.keys_ready() and not state.music
	for i in range($Beats.get_child_count()):
		$Beats.get_child(i).color = Color("#ffc64e") if i < state.notes else Color("#382433")
	if solved == state.music:
		return
	solved = state.music
	if opening:
		opening.kill()
	$Lid.scale.y = 1.0
	$Lid.visible = true
	if solved:
		opening = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		opening.tween_property($Lid, "scale:y", 0.02, 0.36)
		opening.tween_callback($Lid.hide)
