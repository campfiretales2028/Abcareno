extends PanelContainer

var instruction := Label.new()
var demo := Control.new()
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.UP, Vector2i(1, -1), Vector2i(-1, -1)]
const LESSONS := [
	"جرّب المشي الآن\nاسحب يمينًا وثبّت إصبعك لتواصل المشي.\nاسحب يسارًا للرجوع، وارفع إصبعك لتتوقف.",
	"أحسنت! جرّب القفز الآن\nاسحب لأعلى وثبّت إصبعك لتقفز عاليًا.\nأفلت مبكرًا لقفزة قصيرة، واسحب لأسفل لتنحني.",
	"اقفز إلى اليمين\nاسحب لأعلى نحو اليمين بشكل مائل.\nثبّت إصبعك لتقفز لمسافة أطول.",
	"اقفز إلى اليسار\nاسحب لأعلى نحو اليسار بشكل مائل.\nثبّت إصبعك لتقفز أبعد، وأفلت مبكرًا لتقفز أقرب.",
]
var step := 0
var held_time := 0.0
var waiting_for_landing := false
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -344
	offset_right = 344
	offset_top = 150
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#102e35f5")
	panel.border_color = Color("#ffcf74")
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(22)
	panel.set_content_margin_all(14)
	add_theme_stylebox_override("panel", panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	demo.custom_minimum_size = Vector2(112, 104)
	demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo.draw.connect(_draw_drag)
	row.add_child(demo)
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", 26)
	instruction.text_direction = LocaleManager.text_dir()
	instruction.text = LocaleManager.tr_text(LESSONS[step])
	row.add_child(instruction)

func practice(player: AbqarenoPlayer, delta: float) -> void:
	if Input.is_action_pressed("move_right"):
		hide()
		return
	if waiting_for_landing:
		waiting_for_landing = not player.is_on_floor()
		return
	var direction: Vector2i = DIRECTIONS[step]
	var matching := player.swipe == direction and not player.is_dead
	if direction.y < 0:
		matching = matching and player.velocity.y < 0 and not player.is_on_floor()
	if direction.x != 0:
		matching = matching and player.velocity.x * direction.x > 0
	held_time = held_time + delta if matching else 0.0
	if held_time < 0.18:
		return
	held_time = 0.0
	step += 1
	if step == LESSONS.size():
		set_process(false)
		hide()
		return
	waiting_for_landing = direction.y < 0
	elapsed = 0.0
	instruction.text = LocaleManager.tr_text(LESSONS[step])

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, 2.0)
	demo.queue_redraw()

func _draw_drag() -> void:
	if not visible:
		return
	var axis := Vector2(DIRECTIONS[step]).normalized()
	var start := demo.size * 0.5 - axis * 32
	var end := start + axis * 64
	var finger := start.lerp(end, smoothstep(0.25, 1.0, elapsed))
	var gold := Color("#ffcf74")
	demo.draw_line(start, end, Color("#53747a"), 6, true)
	demo.draw_circle(end, 13, gold, false, 2, true)
	demo.draw_line(start, finger, gold, 5, true)
	demo.draw_circle(finger, 19, Color("#ffcf7440"), true, -1, true)
	demo.draw_circle(finger, 10, Color.WHITE, true, -1, true)
