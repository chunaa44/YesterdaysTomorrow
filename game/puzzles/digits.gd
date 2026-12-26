extends RefCounted

# Monocraft digits occupy the left 5 x 7 pixels of a 6-pixel advance
# on a 9-pixel em. Center the ink, excluding the trailing blank column.
static func draw(view: Control, center: Vector2, value: String, scale_px: int, color: Color) -> void:
	var baseline := (center + Vector2(-2.5, 3.5) * scale_px).round()
	view.draw_string(view.get_theme_default_font(), baseline, value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9 * scale_px, color)
