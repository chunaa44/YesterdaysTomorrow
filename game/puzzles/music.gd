extends Control

var presses: Dictionary = {}

func play_key(index: int) -> void:
	var key := get_node("Key%d" % index) as TextureButton
	if not key.visible:
		return
	if presses.has(index):
		presses[index].kill()
	key.get_node("Sound").play()
	key.position.y = 242
	var tween := create_tween()
	presses[index] = tween
	tween.tween_property(key, "position:y", 229.0, 0.16)
