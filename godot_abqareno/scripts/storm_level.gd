extends Control
## «ليلة العاصفة» — electricity level 2.
## Three waves; Grandpa Hakim teaches through sepia memories of his youth.
## Character designs are the exact level-1 Grandpa and Ali sprites.

const BG := preload("res://assets/storm/bg_storm.jpg")
const ALI := preload("res://assets/sprites/kid/idle_1.png")
const GRANDPA := preload("res://assets/sprites/mentor/idle.png")
const GRANDPA_TALK := preload("res://assets/sprites/mentor/talk_open.png")
const SALIM_FRAMES := preload("res://assets/conductors/salim_frames.tres")
const YOUNG := {
	"worried": preload("res://assets/storm/young_worried.png"),
	"shock": preload("res://assets/storm/young_shock.png"),
	"dizzy": preload("res://assets/storm/young_dizzy.png"),
	"boots": preload("res://assets/storm/young_boots.png"),
}
const TOOLS := {
	"boots": preload("res://assets/storm/boots.png"),
	"gloves": preload("res://assets/storm/gloves.png"),
	"copper": preload("res://assets/storm/copper.png"),
	"fuse": preload("res://assets/storm/fuse.png"),
	"battery": preload("res://assets/storm/battery.png"),
	"coil": preload("res://assets/storm/coil.png"),
	"screwdriver": preload("res://assets/storm/screwdriver.png"),
	"lamp": preload("res://assets/storm/lamp.png"),
}

const WAVES := [
	{
		"title": "الموجة ١ — السلك المقطوع",
		"memory": "وأنا في سنّك يا علي، وقفت حافي في المية ومسكت السلك المقطوع بإيدي… لسه فاكر النطّة لحد النهارده!",
		"young": "shock",
		"ask": "السلك مقطوع والأرض كلها مية. علي يصلّحه إزاي بأمان؟",
		"choices": [
			{"text": "يمسكه بإيده على طول", "tool": "copper", "ok": false,
				"reply": "أوف! المية بتوصّل الكهربا لجسمك. افتكر نطّتي يا علي!"},
			{"text": "يلبس جزمة وقفاز مطاط الأول", "tool": "boots", "ok": true,
				"reply": "أيوه كده! المطاط عازل، بيحميك من التيار وانت بتصلّح."},
			{"text": "يقف على صندوق خشب مبلول", "tool": "screwdriver", "ok": false,
				"reply": "الخشب المبلول بيوصّل برضه يا علي… المية هي المشكلة."},
		],
	},
	{
		"title": "الموجة ٢ — الحمل الزيادة",
		"memory": "سليم فكّرني بنفسي… أنا ركّبت فيوز أقوى عشان النور ما يقطعش، فالبيت كله دخّن!",
		"young": "dizzy",
		"ask": "سليم وصّل السخان والمروحة واللمبات على خط واحد والفيوز ضرب. الحل؟",
		"choices": [
			{"text": "فيوز أقوى وخلاص", "tool": "fuse", "ok": false,
				"reply": "لا! الفيوز بيحمي السلك. الأقوى يخلّي السلك يسخن ويدخّن."},
			{"text": "نشيل الفيوز خالص", "tool": "screwdriver", "ok": false,
				"reply": "من غير فيوز مفيش حماية خالص يا علي، دي أخطر!"},
			{"text": "نوزّع الحمل على خطين", "tool": "lamp", "ok": true,
				"reply": "برافو! كل خط شايل حمله، والفيوز يفضل حارس مش عدو."},
		],
	},
	{
		"title": "الموجة ٣ — البوابة المغناطيسية",
		"memory": "أول مرة لفّيت سلك نحاس حوالين مسمار ووصّلته ببطارية، حسّيت إني ساحر… المسمار بقى مغناطيس!",
		"young": "boots",
		"ask": "البوابة الحديد مقفولة والمزلاج تقيل. نفتحها إزاي؟",
		"choices": [
			{"text": "نزقّها بإيدينا بكل قوتنا", "tool": "gloves", "ok": false,
				"reply": "المزلاج أتقل مننا كلنا يا علي… فكّر زي الساحر الصغير."},
			{"text": "ملف نحاس وبطارية يجذبوا المزلاج", "tool": "coil", "ok": true,
				"reply": "هي دي! الكهربا تعمل مغناطيس… بس وصّل وازقّ في الوقت الصح قبل ما البطارية تفضى!"},
			{"text": "نستنى لحد ما المطر يقف", "tool": "battery", "ok": false,
				"reply": "والبوابة تفضل مقفولة؟ عندنا بطارية وملف نحاس يا بطل."},
		],
	},
]

var _wave := 0
var _phase := "memory" # memory -> choice -> (timing) -> done
var _time := 0.0
var _flash := 0.0
var _next_flash := 4.0
var _lamps_on := 0
var _meter := 0.0
var _meter_dir := 1.0
var _busy := false

var _ali: TextureRect
var _grandpa: TextureRect
var _salim: AnimatedSprite2D
var _young: TextureRect
var _memory_panel: PanelContainer
var _title: Label
var _dialogue_name: Label
var _dialogue_text: Label
var _choices: HBoxContainer
var _continue_btn: Button
var _meter_bar: ProgressBar
var _push_btn: Button
var _fx: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_scene()
	_start_wave(0)


func _process(delta: float) -> void:
	_time += delta
	_next_flash -= delta
	if _next_flash <= 0.0:
		_flash = 0.55
		_next_flash = randf_range(5.0, 9.0)
	_flash = maxf(0.0, _flash - delta * 1.8)
	if _ali:
		_ali.position.y = 302.0 + sin(_time * 2.2) * 3.0
	if _phase == "timing" and not _busy:
		_meter += _meter_dir * delta * 0.85
		if _meter > 1.0:
			_meter = 1.0
			_meter_dir = -1.0
		elif _meter < 0.0:
			_meter = 0.0
			_meter_dir = 1.0
		_meter_bar.value = _meter * 100.0
	_fx.queue_redraw()


func _build_scene() -> void:
	var bg := TextureRect.new()
	bg.texture = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)

	_ali = _sprite(ALI, Vector2(575, 302), Vector2(115, 195))
	_grandpa = _sprite(GRANDPA, Vector2(1075, 345), Vector2(185, 185))

	_salim = AnimatedSprite2D.new()
	_salim.sprite_frames = SALIM_FRAMES
	_salim.position = Vector2(430, 445)
	_salim.scale = Vector2(0.34, 0.34)
	add_child(_salim)
	_salim.play("watch")

	_title = Label.new()
	_title.position = Vector2(340, 14)
	_title.size = Vector2(600, 40)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color("#ffe9b0"))
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_title)

	var back := Button.new()
	back.text = "الشجرة"
	back.position = Vector2(16, 14)
	back.size = Vector2(110, 42)
	back.add_theme_font_size_override("font_size", 19)
	back.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/tree_of_knowledge.tscn"))
	add_child(back)

	# Sepia memory panel (young Grandpa), top-left.
	_memory_panel = PanelContainer.new()
	_memory_panel.position = Vector2(24, 70)
	_memory_panel.size = Vector2(265, 320)
	_memory_panel.add_theme_stylebox_override("panel",
		_style(Color(0.30, 0.20, 0.08, 0.82), Color("#e8b45a")))
	add_child(_memory_panel)
	_young = TextureRect.new()
	_young.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_young.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_young.modulate = Color(1.05, 0.88, 0.62)
	_memory_panel.add_child(_young)

	# Dialogue panel.
	var panel := PanelContainer.new()
	panel.position = Vector2(190, 588)
	panel.size = Vector2(900, 122)
	panel.add_theme_stylebox_override("panel",
		_style(Color(0.07, 0.11, 0.16, 0.93), Color("#fef08a")))
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)
	_dialogue_name = Label.new()
	_dialogue_name.add_theme_font_size_override("font_size", 18)
	_dialogue_name.add_theme_color_override("font_color", Color("#f4c24d"))
	vbox.add_child(_dialogue_name)
	_dialogue_text = Label.new()
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.add_theme_font_size_override("font_size", 22)
	_dialogue_text.add_theme_color_override("font_color", Color("#fff5dc"))
	vbox.add_child(_dialogue_text)

	_choices = HBoxContainer.new()
	_choices.position = Vector2(190, 498)
	_choices.size = Vector2(900, 84)
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation", 14)
	add_child(_choices)

	_continue_btn = Button.new()
	_continue_btn.text = "كمّل يا جدو"
	_continue_btn.position = Vector2(565, 505)
	_continue_btn.size = Vector2(170, 54)
	_continue_btn.add_theme_font_size_override("font_size", 21)
	_continue_btn.pressed.connect(_on_continue)
	add_child(_continue_btn)

	_meter_bar = ProgressBar.new()
	_meter_bar.position = Vector2(390, 408)
	_meter_bar.size = Vector2(500, 26)
	_meter_bar.max_value = 100.0
	_meter_bar.show_percentage = false
	_meter_bar.visible = false
	add_child(_meter_bar)

	_push_btn = Button.new()
	_push_btn.text = "ازقّ البوابة دلوقتي!"
	_push_btn.position = Vector2(530, 505)
	_push_btn.size = Vector2(240, 60)
	_push_btn.add_theme_font_size_override("font_size", 22)
	_push_btn.visible = false
	_push_btn.pressed.connect(_on_push_gate)
	add_child(_push_btn)


func _sprite(tex: Texture2D, pos: Vector2, size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.position = pos
	tr.size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	return tr


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(14)
	s.set_content_margin_all(12)
	return s


func _say(who: String, text: String) -> void:
	_dialogue_name.text = who
	_dialogue_text.text = text
	_grandpa.texture = GRANDPA_TALK if who == "الجد حكيم" else GRANDPA


func _start_wave(i: int) -> void:
	_wave = i
	_phase = "memory"
	_busy = false
	var w: Dictionary = WAVES[i]
	_title.text = "ليلة العاصفة — " + String(w.title)
	_young.texture = YOUNG[String(w.young)]
	_memory_panel.visible = true
	_memory_panel.modulate.a = 0.0
	create_tween().tween_property(_memory_panel, "modulate:a", 1.0, 0.8)
	_choices.visible = false
	_meter_bar.visible = false
	_push_btn.visible = false
	_continue_btn.visible = true
	_salim.play("watch")
	_say("الجد حكيم", String(w.memory))


func _on_continue() -> void:
	if _busy:
		return
	if _phase == "memory":
		_phase = "choice"
		_continue_btn.visible = false
		_say("علي", String(WAVES[_wave].ask))
		_show_choices()
	elif _phase == "done":
		get_tree().change_scene_to_file("res://scenes/tree_of_knowledge.tscn")


func _show_choices() -> void:
	for c in _choices.get_children():
		c.queue_free()
	_choices.visible = true
	for choice in WAVES[_wave].choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 84)
		btn.text = String(choice.text)
		btn.icon = TOOLS[String(choice.tool)]
		btn.expand_icon = true
		btn.add_theme_font_size_override("font_size", 19)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(_on_choice.bind(choice))
		_choices.add_child(btn)


func _on_choice(choice: Dictionary) -> void:
	if _busy or _phase != "choice":
		return
	_say("الجد حكيم", String(choice.reply))
	if not bool(choice.ok):
		_busy = true
		_choices.visible = false
		_salim.play("surprise")
		_flash = 0.8
		var tw := create_tween()
		tw.tween_property(_ali, "position:x", _ali.position.x + 14.0, 0.06)
		tw.tween_property(_ali, "position:x", _ali.position.x - 14.0, 0.06)
		tw.tween_property(_ali, "position:x", _ali.position.x, 0.06)
		await get_tree().create_timer(2.2).timeout
		_busy = false
		_salim.play("watch")
		_say("علي", String(WAVES[_wave].ask))
		_show_choices()
		return
	_choices.visible = false
	_lamps_on = _wave + 1
	_salim.play("cheer")
	if _wave == 2:
		_phase = "timing"
		_meter = 0.0
		_meter_dir = 1.0
		_meter_bar.visible = true
		_push_btn.visible = true
		return
	_busy = true
	await get_tree().create_timer(2.4).timeout
	_busy = false
	_start_wave(_wave + 1)


func _on_push_gate() -> void:
	if _busy or _phase != "timing":
		return
	# Green zone is the middle of the meter.
	if _meter >= 0.38 and _meter <= 0.72:
		_phase = "done"
		_meter_bar.visible = false
		_push_btn.visible = false
		_lamps_on = 3
		_salim.play("cheer")
		SaveGame.mark_level_completed("res://scenes/storm_1.tscn")
		_say("سليم", "البوابة فتحت! والشارع كله نوّر… يا سلام عليك يا عبقري!")
		_continue_btn.text = "ارجع للشجرة"
		_continue_btn.visible = true
	else:
		_busy = true
		_flash = 0.7
		_salim.play("surprise")
		_say("الجد حكيم", "بدري أو متأخر يا علي… المغناطيس أقوى ما يكون في النص. جرّب تاني!")
		await get_tree().create_timer(1.8).timeout
		_busy = false
		_salim.play("watch")


func _draw_fx() -> void:
	var size := _fx.size
	if size.x <= 0.0:
		size = Vector2(1280, 720)
	# Rain.
	var rain := Color(0.75, 0.85, 1.0, 0.35)
	for i in 90:
		var x := fmod(float(i * 173) + _time * 260.0, size.x + 40.0) - 20.0
		var y := fmod(float(i * 97) + _time * 620.0, size.y)
		_fx.draw_line(Vector2(x, y), Vector2(x - 5.0, y + 16.0), rain, 1.4)
	# Lightning flash.
	if _flash > 0.0:
		_fx.draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, _flash * 0.35))
	# Lamp glows earned per wave.
	var lamp_pos := [Vector2(335, 205), Vector2(575, 250), Vector2(815, 215)]
	for i in _lamps_on:
		var p: Vector2 = lamp_pos[i]
		for r in [64.0, 42.0, 24.0]:
			_fx.draw_circle(p, r, Color(1.0, 0.78, 0.35, 0.10))
	# Timing green zone marker.
	if _phase == "timing":
		var x0 := 390.0 + 500.0 * 0.38
		var x1 := 390.0 + 500.0 * 0.72
		_fx.draw_rect(Rect2(x0, 404, x1 - x0, 6), Color(0.35, 0.95, 0.45, 0.9))
