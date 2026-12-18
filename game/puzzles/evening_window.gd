extends Control
## The full moon is already painted into the upper right pane of the night sky.
const Progress = preload("res://core/progress.gd")
const DAY := preload("res://assets/child/study/day.png")
const SKY := preload("res://assets/child/study/night.png")
const FRAME := preload("res://assets/child/study/window.png")
const NEON := Color("#59ff6b")

var night := false:
	set(value):
		night = value
		queue_redraw()

static func symbol(view: Control, kind: int, at: Vector2, radius: float, ink: Color, width: float) -> void:
	match kind:
		Progress.Shape.MOON:
			view.draw_circle(at, radius, ink)
		Progress.Shape.CIRCLE:
			view.draw_arc(at, radius, 0, TAU, 48, ink, width, true)
		Progress.Shape.SQUARE:
			view.draw_rect(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), ink, false, width)
		Progress.Shape.TRIANGLE:
			var tip := at + Vector2(0, -radius)
			view.draw_polyline(PackedVector2Array([tip, at + Vector2(radius, radius * .83),
				at + Vector2(-radius, radius * .83), tip]), ink, width, true)

static func marks(view: Control, area: Rect2) -> void:
	for i in Progress.PANES.size():
		var kind: int = Progress.PANES[i]
		if kind == Progress.Shape.MOON:
			continue
		var center := area.position + area.size * Vector2(.25 if i % 2 == 0 else .75, .25 if i < 2 else .75)
		var unit := area.size.x / 285.0
		var radius := 17.0 * unit
		symbol(view, kind, center, radius, Color("#32ff641c"), 9 * unit)
		symbol(view, kind, center, radius, Color("#32ff6444"), 5 * unit)
		symbol(view, kind, center, radius, NEON, 2.5 * unit)

func _draw() -> void:
	var area := Rect2(76, 60, 570, 450)
	draw_texture_rect(SKY if night else DAY, area, false)
	if night:
		marks(self, area)
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)
