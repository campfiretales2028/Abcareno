extends CanvasLayer

signal finished
const CASES = preload("res://scripts/story_cases.gd").CHAPTERS
const GOLD := Color("#ffda82")
const MINT := Color("#92e7c4")
const PAPER := Color("#fff5df")
const UNITS := ["N·m", "kg·m/s", "N"]
const TITLES := ["Lever Valley", "Sunset Pass", "Mill Crossing"]
var chapter: int
var beat: int
var puzzle: Dictionary
var value: int
var page: int
var panel: Control
var body: Label
var reading: Label
var feedback: Label
var action: Button
var experiment: Control
var diagram: Control
var minus: Button
var plus: Button
var panorama: Control
const LANDSCAPES := [
	preload("res://assets/bg_meadow.jpg"),
	preload("res://assets/bg_sunset.jpg"),
	preload("res://assets/bg_river.jpg")
]

func _label(parent: Control, rect: Rect2, size: int, color: Color) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_direction = Control.TEXT_DIRECTION_LTR
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(parent: Control, rect: Rect2, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.text = caption
	button.add_theme_font_size_override("font_size", 23)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#256259")
	style.set_corner_radius_all(16)
	button.add_theme_stylebox_override("normal", style)
	button.pressed.connect(callback)
	return button

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _exit_tree() -> void:
	if visible:
		get_tree().paused = false

func _picture(parent: Control, texture: Texture2D, rect: Rect2) -> void:
	var picture := TextureRect.new()
	parent.add_child(picture)
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.position = rect.position
	picture.size = rect.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE

func open(index: int, moment: int) -> void:
	chapter = index
	beat = moment
	page = 0
	puzzle = CASES[index][moment]
	value = puzzle.start
	get_tree().paused = true
	visible = true
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.08, 0.10, 0.58)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = Panel.new()
	shade.add_child(panel)
	panel.size = Vector2(1000, 626)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#122e34")
	paper.border_color = Color("#ab9460")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(28)
	panel.add_theme_stylebox_override("panel", paper)
	_label(panel, Rect2(50, 15, 900, 44), 21, MINT).text = "%s   •   Scene %d of 3" % [TITLES[index], moment + 1]
	_label(panel, Rect2(50, 54, 900, 60), 37, GOLD).text = puzzle.title
	panorama = Control.new()
	panel.add_child(panorama)
	panorama.position = Vector2(40, 121)
	panorama.size = Vector2(920, 144)
	panorama.clip_contents = true
	_picture(panorama, LANDSCAPES[index], Rect2(0, 0, 920, 144))
	_picture(panorama, preload("res://assets/sprites/kid/idle_1.png"), Rect2(24, -42, 205, 205))
	_picture(panorama, preload("res://assets/sprites/mentor/idle.png"), Rect2(712, 0, 174, 174))
	body = _label(panel, Rect2(52, 272, 896, 236), 24, PAPER)
	body.text = puzzle.story
	experiment = Control.new()
	panel.add_child(experiment)
	experiment.visible = false
	diagram = Control.new()
	experiment.add_child(diagram)
	diagram.position = Vector2(200, 214)
	diagram.size = Vector2(600, 118)
	diagram.draw.connect(_draw_model)
	minus = _button(experiment, Rect2(104, 343, 76, 60), "−", _change.bind(-1))
	plus = _button(experiment, Rect2(820, 343, 76, 60), "+", _change.bind(1))
	reading = _label(experiment, Rect2(186, 332, 628, 87), 22, MINT)
	feedback = _label(experiment, Rect2(48, 418, 904, 94), 21, GOLD)
	action = _button(panel, Rect2(320, 526, 360, 70), "Try with Ali", _advance)
	action.grab_focus()

func _change(step: int) -> void:
	value = clampi(value + step, 1, 8)
	minus.disabled = value == 1
	plus.disabled = value == 8
	feedback.text = ""
	var quantity := ["Torque", "Momentum", "Buoyancy"][chapter] as String
	if puzzle.mode == "sink":
		quantity = "Weight"
	elif puzzle.mode == "float":
		quantity = "Max Buoyancy"
	reading.text = "%s  ·  %d\n%s  ·  %d %s" % [puzzle.factor, value, quantity, value * puzzle.fixed, UNITS[chapter]]
	diagram.queue_redraw()

func solved() -> bool:
	var result: int = value * puzzle.fixed
	if puzzle.mode in ["lift", "sink", "float"]:
		return result > puzzle.goal and result - puzzle.fixed <= puzzle.goal
	return result == puzzle.goal

func _advance() -> void:
	if page == 0:
		page = 1
		panorama.hide()
		body.position.y = 116
		body.text = ""
		body.add_theme_font_size_override("font_size", 22)
		body.text = puzzle.task
		body.size.y = 90
		experiment.visible = true
		action.text = "Test Solution"
		_change(0)
	elif page == 1:
		if not solved():
			var result: int = value * puzzle.fixed
			feedback.text = ("Try a smaller value. " if result > puzzle.goal else "Try a larger value. ") + puzzle.hint
			return
		page = 2
		experiment.visible = false
		panorama.show()
		body.position.y = 272
		body.size.y = 236
		body.add_theme_font_size_override("font_size", 24)
		body.text = puzzle.end
		action.text = "Continue Journey" if beat < 2 else "Finish Chapter"
	else:
		hide()
		panel.get_parent().queue_free()
		get_tree().paused = false
		finished.emit()

func _draw_model() -> void:
	var ratio: float = float(value * puzzle.fixed) / puzzle.goal
	var center := Vector2(300, 62)
	if chapter == 0:
		var arm := Vector2.RIGHT.rotated(clampf((1.0 - ratio) * 0.31, -0.32, 0.32))
		diagram.draw_colored_polygon(PackedVector2Array([center, center + Vector2(-30, 50), center + Vector2(30, 50)]), GOLD)
		diagram.draw_line(center - arm * 248, center + arm * 248, PAPER, 8, true)
		var distance := 120 if puzzle.mode == "balance" else value * 30
		diagram.draw_circle(center - arm * distance, 8 + (value if puzzle.mode == "balance" else 3), MINT)
		diagram.draw_circle(center + arm * 125, 14, GOLD)
	elif chapter == 1:
		var mass: int = value if puzzle.mode == "mass" else puzzle.fixed
		var speed: int = value if puzzle.mode == "speed" else puzzle.fixed
		diagram.draw_line(Vector2(24, 94), Vector2(576, 94), PAPER, 3)
		diagram.draw_circle(Vector2(76, 94 - 10 - mass * 3), 10 + mass * 3, GOLD)
		var tip := Vector2(130 + speed * 51, 61)
		diagram.draw_line(Vector2(130, 61), tip, MINT, 5)
		for side in [-1, 1]:
			diagram.draw_line(tip, tip + Vector2(-16, side * 11), MINT, 5)
	else:
		diagram.draw_rect(Rect2(60, 45, 480, 70), Color("#24667b"))
		var depth := ratio if puzzle.mode == "sink" else 1.0 / ratio
		var width := 40 + value * 18 if puzzle.mode == "float" else 112
		diagram.draw_rect(Rect2(300 - width * 0.5, clampf(1 + 44 * depth, 3, 70), width, 44), GOLD)
		diagram.draw_line(Vector2(60, 45), Vector2(540, 45), MINT, 3)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT, KEY_MINUS:
			if page == 1: _change(-1)
		KEY_RIGHT, KEY_EQUAL, KEY_PLUS:
			if page == 1: _change(1)
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			_advance()
		_:
			return
	get_viewport().set_input_as_handled()