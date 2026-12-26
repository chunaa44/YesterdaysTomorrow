extends Node

const Progress = preload("res://core/progress.gd")

# One voice per sound. The same cue may restart but never stacks with itself.
# Gain is relative to the trimmed clips, which already have matched levels.
const CUES := {
	&"pickup": [preload("res://assets/audio/sfx/pickup.wav"), -10.0],
	&"place": [preload("res://assets/audio/sfx/place.wav"), -10.0],
	&"drawer": [preload("res://assets/audio/sfx/drawer.wav"), -9.0],
	&"door": [preload("res://assets/audio/sfx/door.wav"), -6.0],
	&"click": [preload("res://assets/audio/sfx/click.wav"), -13.0],
	&"tick": [preload("res://assets/audio/sfx/tick.wav"), -10.0],
	&"power": [preload("res://assets/audio/sfx/power.wav"), -14.0],
	&"water": [preload("res://assets/audio/sfx/water.wav"), -8.0],
	&"grow": [preload("res://assets/audio/sfx/grow.wav"), -5.0],
	&"success": [preload("res://assets/audio/sfx/success.wav"), -9.0],
	&"error": [preload("res://assets/audio/sfx/error.wav"), -13.0],
}
var voices: Dictionary[StringName, AudioStreamPlayer] = {}
var last_played := {}
var pending := {}
var previous := {}

func _ready() -> void:
	for cue in CUES:
		var player := AudioStreamPlayer.new()
		player.name = cue
		player.stream = CUES[cue][0]
		player.volume_db = CUES[cue][1]
		add_child(player)
		voices[cue] = player

func reset() -> void:
	for player in voices.values():
		player.stop()
	for tween in pending.values():
		tween.kill()
	pending.clear()
	last_played.clear()
	previous.clear()

func play(cue: StringName, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	var gap := 220 if cue in [&"success", &"error"] else 55
	if now - int(last_played.get(cue, -1000)) < gap:
		return
	last_played[cue] = now
	var player := voices[cue]
	player.pitch_scale = pitch
	player.play()

func later(cue: StringName, seconds: float, pitch := 1.0) -> void:
	if pending.has(cue):
		pending[cue].kill()
	var tween := create_tween()
	pending[cue] = tween
	tween.tween_interval(seconds)
	tween.tween_callback(func():
		pending.erase(cue)
		play(cue, pitch))

func stop(cue: StringName) -> void:
	if pending.has(cue):
		pending[cue].kill()
		pending.erase(cue)
	voices[cue].stop()

# Count acquired items even after they leave the inventory. This handles
# clicks and drops identically, including pickups inside an inspection.
func _inventory(s: Progress, adult: bool) -> Vector2i:
	if adult:
		var taken := s.found_papers.size() + s.adult_scraps.count(1) + int(s.battery_taken) + int(s.can_taken)
		taken += int(s.adult_cross_taken) + int(s.adult_ring_taken) + int(s.adult_key)
		return Vector2i(taken, int(s.clock_powered) + int(s.adult_cross_set) + int(s.adult_ring_set))
	var taken := s.carried_books.size() + s.returned_books.size() + s.child_scraps.count(1)
	taken += int(s.seed_taken) + int(s.notes_taken) + int(s.cross_taken) + int(s.ring_taken) + int(s.key)
	taken += 2 - s.music_parts.count(0)
	var placed := s.returned_books.size() + s.music_parts.count(2) + int(s.seed_planted)
	return Vector2i(taken, placed + int(s.cross_set) + int(s.ring_set))

# This history stays local. Repeated patches and UI redraws are silent.
func sync(s: Progress, adult: bool, plant_visible: bool) -> void:
	var items := _inventory(s, adult)
	var growth := Vector2i(s.leaves, s.stems)
	var solved := [s.constellation_done, s.poster_done(), s.night, s.notes_correct(),
		s.drawer_open, s.computer, s.bloomed(), s.books_solved(), s.music, s.chest_open, s.box_open()]
	var before := previous
	previous = {
		"items": items, "growth": growth, "watering": s.watering, "solved": solved,
		"power": s.clock_powered, "music": s.music, "computer": s.computer,
		"door": s.adult_door_open if adult else s.child_door_open
	}
	if before.is_empty():
		return
	if items.x > before.items.x:
		play(&"pickup")
	if items.y > before.items.y:
		play(&"place")
	if adult and s.clock_powered and not before.power:
		later(&"power", 0.14, 0.84)
	if adult and s.watering != before.watering:
		if s.watering:
			# Start as the tilted can emits its first drops.
			later(&"water", 0.32)
		else:
			stop(&"water")
	if growth != before.growth and plant_visible:
		play(&"grow")
	if previous.door and not before.door:
		play(&"door")
	for i in solved.size():
		if solved[i] and not before.solved[i]:
			# Leave the last music note audible before the success cue.
			var delay := 0.46 if s.music and not before.music else 0.16
			if adult and s.computer and not before.computer:
				play(&"power", 0.84)
				delay = 0.25
			later(&"success", delay)
			break
