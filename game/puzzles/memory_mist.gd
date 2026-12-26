extends TextureRect

signal attempted

const BLUR := preload("res://puzzles/memory_mist.gdshader")
const PADDING := 22
var object: Control
var fade: Tween
var cleared := false

func cover(target: Control) -> void:
	object = target
	name = target.name + "Blur"
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	position = target.position - Vector2.ONE * PADDING
	size = target.size + Vector2.ONE * PADDING * 2
	# Capture the object and its parts once, without sampling the wall behind it.
	var capture := SubViewport.new()
	capture.size = Vector2i(size)
	capture.transparent_bg = true
	capture.disable_3d = true
	capture.gui_disable_input = true
	capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(capture)
	var copy := target.duplicate(0) as Control
	copy.position = Vector2.ONE * PADDING
	copy.show()
	capture.add_child(copy)
	texture = capture.get_texture()
	var blur := ShaderMaterial.new()
	blur.shader = BLUR
	blur.set_shader_parameter("strength", 1.0)
	material = blur
	target.get_parent().add_child(self)
	target.get_parent().move_child(self, target.get_index() + 1)
	target.hide()
	visibility_changed.connect(_try_reveal)

func _has_point(point: Vector2) -> bool:
	return not cleared and Rect2(Vector2.ONE * PADDING, object.size).has_point(point)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		attempted.emit()
		accept_event()

func restore(solved: bool) -> void:
	if cleared == solved:
		return
	cleared = solved
	if fade:
		fade.kill()
		fade = null
	object.visible = solved
	if not solved:
		object.modulate.a = 1.0
		object.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
		material.set_shader_parameter("strength", 1.0)
		modulate.a = 1.0
		show()
		return
	object.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	object.modulate.a = 0
	_try_reveal()

func _try_reveal() -> void:
	if not cleared or fade or not is_visible_in_tree():
		return
	fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(material, "shader_parameter/strength", 0.0, 1.2)
	fade.tween_property(object, "modulate:a", 1.0, 0.45).set_delay(0.75)
	fade.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.75)
	fade.chain().tween_callback(_finish)

func _finish() -> void:
	hide()
	object.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
