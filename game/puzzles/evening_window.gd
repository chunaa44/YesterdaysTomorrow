extends Control
## The full moon is already painted into the upper right pane of the night sky.
const Progress = preload("res://core/progress.gd")
const DAY := preload("res://assets/child/study/day.png")
const SKY := preload("res://assets/child/study/night.png")
const FRAME := preload("res://assets/child/study/window.png")
const NEON := Color("#59ff6b")

const INK := Color("39324c")
const PAPER := Color("fff0ca")
const PAGE := Rect2(740, 62, 332, 448)
signal notes_changed
var state: Progress
var night := false
var controls: Array[Button] = []

func _ready() -> void:
	for i in Progress.PANES.size():
		for step in [-1, 1]:
			var button := Button.new()
			button.size = Vector2(56, 56)
			button.position = Vector2(860 if step < 0 else 995, 158 + i * 84)
			button.flat = true
			button.focus_mode = FOCUS_NONE
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			button.pressed.connect(_adjust.bind(Progress.PANES[i], step))
			button.draw.connect(_draw_step.bind(button, step))
			button.mouse_entered.connect(button.queue_redraw)
			button.mouse_exited.connect(button.queue_redraw)
			add_child(button)
			controls.append(button)
			button.hide()

func refresh(progress: Progress) -> void:
	state = progress
	night = state.night
	position.x = 96 if night else 280
	for button in controls:
		button.visible = night
	queue_redraw()

func _adjust(kind: int, step: int) -> void:
	if not night or not is_visible_in_tree():
		return
	state.symbol_notes[kind] = wrapi(state.symbol_notes[kind] + step, -1, 10)
	queue_redraw()
	notes_changed.emit()

func _draw_step(button: Button, step: int) -> void:
	var center := button.size * 0.5
	button.draw_circle(center, 21, Color("ad5044") if button.is_hovered() else INK)
	button.draw_rect(Rect2(18, 26, 20, 4), PAPER)
	if step > 0:
		button.draw_rect(Rect2(26, 18, 4, 20), PAPER)

func _notebook() -> void:
	draw_rect(PAGE.grow(7), INK)
	draw_rect(PAGE, PAPER)
	draw_line(Vector2(775,62), Vector2(775,510), Color("d89880"), 2)
	for i in 11:
		draw_rect(Rect2(734, 83 + 39*i, 26, 8), INK)
	draw_string(get_theme_default_font(), Vector2(780, 119), "Тэмдэглэл", HORIZONTAL_ALIGNMENT_CENTER, 288, 29, INK)
	for i in Progress.PANES.size():
		var y := 186.0 + 84*i
		draw_line(Vector2(775,y-42), Vector2(1072,y-42), Color("b7b8b0"), 2)
		var kind: int = Progress.PANES[i]
		symbol(self, kind, Vector2(820,y), 18, INK, 4)
		var value := state.symbol_notes[kind]
		if value >= 0:
			draw_string(get_theme_default_font(), Vector2(916,y+13), str(value), HORIZONTAL_ALIGNMENT_CENTER, 79, 38, INK)
		else:
			draw_line(Vector2(940,y+16), Vector2(971,y+16), INK, 3)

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
		_notebook()
		# Annotate the panes with the player's guesses, including incorrect ones.
		for i in Progress.PANES.size():
			var value := state.symbol_notes[Progress.PANES[i]]
			if value >= 0:
				var at := area.position + Vector2(142.5 + 285*(i%2), 176 if i < 2 else 401)
				draw_circle(at, 22, INK)
				draw_string(get_theme_default_font(), at - Vector2(22,-10), str(value), HORIZONTAL_ALIGNMENT_CENTER, 44, 29, PAPER)
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)
