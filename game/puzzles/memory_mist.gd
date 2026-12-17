extends TextureRect

const FOG := preload("res://assets/child/memory_cloud.png")
const SOFT_EDGE := preload("res://puzzles/memory_mist.gdshader")
var object: Control
var fade: Tween
var cleared := false

func cover(target: Control, extent: Vector2) -> void:
	object = target
	name = target.name + "Mist"
	texture = FOG
	texture_filter = TEXTURE_FILTER_LINEAR
	expand_mode = EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	var soft := ShaderMaterial.new()
	soft.shader = SOFT_EDGE
	material = soft
	size = extent
	position = (target.position + (target.size - extent) / 2).round()
	target.get_parent().add_child(self)
	target.hide()

func restore(solved: bool) -> void:
	if cleared == solved:
		return
	cleared = solved
	if fade:
		fade.kill()
	object.visible = solved
	if not solved:
		modulate.a = 1
		scale = Vector2.ONE
		show()
		return
	pivot_offset = size / 2
	fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	fade.tween_property(self, "modulate:a", 0.0, .85)
	fade.tween_property(self, "scale", Vector2(1.15, 1.09), .85)
	fade.chain().tween_callback(hide)
