extends Control
## «ليلة العاصفة» — electricity level 2.
## Ali himself walks, picks up the tools (drawn for this level, not downloaded)
## and does every job. Grandpa Hakim teaches through sepia memories.
## Character designs are the exact level-1 Grandpa and Ali sprites.

const BG := preload("res://assets/storm/bg_storm.jpg")
const ALI_FRAMES := preload("res://assets/sprites/kid_sprite_frames.tres")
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

const GROUND_Y := 505.0
const ALI_SPEED := 228.0

const WAVES := [
	{
		"title": "الموجة ١ — السلك المقطوع",
		"memory": "وأنا في سنّك يا علي، وقفت حافي في المية ومسكت السلك المقطوع بإيدي… لسه فاكر النطّة لحد النهارده!",
		"young": "shock",
		"ask": "امشِ بالأسهم أو A و D، وخد الأداة الصح بـ E، وروح صلّح السلك المقطوع عند العمود.",
		"station_x": 265.0,
		"station": "السلك المقطوع",
		"tools": [
			{"tool": "copper", "label": "سلك نحاس", "x": 470.0, "ok": false,
				"reply": "أوف! مسكته بإيدك والأرض مية… المية بتوصّل الكهربا لجسمك. افتكر نطّتي يا علي!"},
			{"tool": "boots", "label": "جزمة وقفاز مطاط", "x": 650.0, "ok": true,
				"reply": "أيوه كده! لبست المطاط وصلّحت بأمان. المطاط عازل بيحميك من التيار."},
			{"tool": "screwdriver", "label": "مفك بس", "x": 830.0, "ok": false,
				"reply": "المفك لوحده مش كفاية وانت واقف في المية يا علي… رجليك هي المشكلة."},
		],
	},
	{
		"title": "الموجة ٢ — الحمل الزيادة",
		"memory": "سليم فكّرني بنفسي… أنا ركّبت فيوز أقوى عشان النور ما يقطعش، فالبيت كله دخّن!",
		"young": "dizzy",
		"ask": "سليم وصّل كل حاجة على خط واحد والفيوز ضرب. خد الأداة الصح وروح للوحة الكهربا.",
		"station_x": 705.0,
		"station": "لوحة الكهربا",
		"tools": [
			{"tool": "fuse", "label": "فيوز أقوى", "x": 330.0, "ok": false,
				"reply": "لا! الفيوز بيحمي السلك. الأقوى يخلّي السلك يسخن ويدخّن زي ما حصل معايا."},
			{"tool": "screwdriver", "label": "شيل الفيوز", "x": 500.0, "ok": false,
				"reply": "من غير فيوز مفيش حماية خالص يا علي، دي أخطر!"},
			{"tool": "copper", "label": "سلك لخط تاني", "x": 920.0, "ok": true,
				"reply": "برافو! وزّعت الحمل على خطين، وكل خط شايل حمله والفيوز حارس مش عدو."},
		],
	},
	{
		"title": "الموجة ٣ — البوابة المغناطيسية",
		"memory": "أول مرة لفّيت سلك نحاس حوالين مسمار ووصّلته ببطارية، حسّيت إني ساحر… المسمار بقى مغناطيس!",
		"young": "boots",
		"ask": "البوابة الحديد مقفولة والمزلاج تقيل. خد الأداة الصح وروح للبوابة.",
		"station_x": 1120.0,
		"station": "البوابة الحديد",
		"tools": [
			{"tool": "gloves", "label": "ازقّ بإيدك", "x": 330.0, "ok": false,
				"reply": "المزلاج أتقل مننا كلنا يا علي… فكّر زي الساحر الصغير."},
			{"tool": "battery", "label": "بطارية بس", "x": 520.0, "ok": false,
				"reply": "البطارية لوحدها مش مغناطيس يا علي… ناقصها الملف."},
			{"tool": "coil", "label": "ملف نحاس وبطارية", "x": 720.0, "ok": true,
				"reply": "هي دي! وصّلت الملف وبقى مغناطيس… ازقّ البوابة والمؤشر في المنطقة الخضرا قبل ما البطارية تفضى!"},
		],
	},
]

var _wave := 0
var _phase := "memory" # memory -> play -> timing -> done
var _time := 0.0
var _flash := 0.0
var _next_flash := 4.0
var _lamps_on := 0
var _meter := 0.0
var _meter_dir := 1.0
var _busy := false
var _carrying: Dictionary = {}
var _tool_nodes: Array = []
var _touch_dir := 0.0

var _ali: AnimatedSprite2D
var _carry_icon: TextureRect
var _grandpa: TextureRect
var _salim: AnimatedSprite2D
var _young: TextureRect
var _memory_panel: PanelContainer
var _title: Label
var _hint: Label
var _dialogue_name: Label
var _dialogue_text: Label
var _continue_btn: Button
var _meter_bar: ProgressBar
var _push_btn: Button
var _fx: Control
var _dialogue_panel: PanelContainer
var _mentor: FlashbackMentor
var _after_mentor: Callable


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_scene()
	var rain := AudioStreamPlayer.new()
	var stream := preload("res://assets/storm/rain_ambience.wav").duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	rain.stream = stream
	rain.volume_db = -24.0
	add_child(rain)
	rain.play()
	_start_wave(0)


func _process(delta: float) -> void:
	_time += delta
	_next_flash -= delta
	if _next_flash <= 0.0:
		_flash = 0.55
		_next_flash = randf_range(5.0, 9.0)
	_flash = maxf(0.0, _flash - delta * 1.8)
	if _phase == "play" and not _busy:
		var dir := _touch_dir
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir += 1.0
		dir = clampf(dir, -1.0, 1.0)
		if dir != 0.0:
			_ali.position.x = clampf(_ali.position.x + dir * ALI_SPEED * delta, 90.0, 1190.0)
			_ali.flip_h = dir < 0.0
			if _ali.animation != "walk":
				_ali.play("walk")
		elif _ali.animation != "idle":
			_ali.play("idle")
		_update_hint()
	if _salim and _ali:
		_salim.flip_h = _ali.position.x < _salim.position.x
	if _carry_icon.visible:
		var facing := -1.0 if _ali.flip_h else 1.0
		var bob := sin(_time * 10.0) * 2.0 if _ali.animation == "walk" else 0.0
		_carry_icon.position = _ali.position + Vector2(facing * 34.0 - 23.0, -92.0 + bob)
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
			if _phase == "memory":
				_on_continue()
			elif _phase == "play":
				interact()
			elif _phase == "timing":
				_on_push_gate()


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

	_salim = AnimatedSprite2D.new()
	_salim.sprite_frames = SALIM_FRAMES
	_salim.position = Vector2(150, 470)
	_salim.scale = Vector2(0.34, 0.34)
	add_child(_salim)
	_salim.play("watch")

	_ali = AnimatedSprite2D.new()
	_ali.sprite_frames = ALI_FRAMES
	_ali.position = Vector2(560, GROUND_Y)
	_ali.scale = Vector2(1.02, 1.02)
	_ali.offset = Vector2(0, -95)
	add_child(_ali)
	_ali.play("idle")

	_carry_icon = TextureRect.new()
	_carry_icon.size = Vector2(46, 46)
	_carry_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_carry_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_carry_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carry_icon.visible = false
	add_child(_carry_icon)

	_grandpa = _sprite(GRANDPA, Vector2(1095, 330), Vector2(165, 165))
	_grandpa.visible = false
	_mentor = preload("res://scenes/flashback_mentor.tscn").instantiate()
	_mentor.muted_read_sec = 6.4
	_mentor.hold_after_voice_sec = 0.7
	add_child(_mentor)
	_mentor.target_player = _ali
	_mentor.flashback_finished.connect(_on_mentor_finished)

	_title = Label.new()
	_title.position = Vector2(340, 12)
	_title.size = Vector2(600, 40)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 29)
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

	_memory_panel = PanelContainer.new()
	_memory_panel.position = Vector2(24, 66)
	_memory_panel.size = Vector2(250, 305)
	_memory_panel.add_theme_stylebox_override("panel",
		_style(Color(0.30, 0.20, 0.08, 0.82), Color("#e8b45a")))
	add_child(_memory_panel)
	_young = TextureRect.new()
	_young.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_young.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_young.modulate = Color(1.05, 0.88, 0.62)
	_memory_panel.add_child(_young)

	var panel := PanelContainer.new()
	_dialogue_panel = panel
	panel.position = Vector2(290, 600)
	panel.size = Vector2(700, 104)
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
	_dialogue_text.add_theme_font_size_override("font_size", 21)
	_dialogue_text.add_theme_color_override("font_color", Color("#fff5dc"))
	vbox.add_child(_dialogue_text)

	_hint = Label.new()
	_hint.position = Vector2(340, 540)
	_hint.size = Vector2(600, 34)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_color", Color("#a7f3d0"))
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_hint.add_theme_constant_override("shadow_offset_x", 2)
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_hint)

	_continue_btn = Button.new()
	_continue_btn.text = "كمّل يا جدو"
	_continue_btn.position = Vector2(565, 500)
	_continue_btn.size = Vector2(170, 54)
	_continue_btn.add_theme_font_size_override("font_size", 21)
	_continue_btn.pressed.connect(_on_continue)
	add_child(_continue_btn)

	# Touch controls: hold to walk, tap to interact.
	_touch_button("◀", Vector2(24, 500), -1.0)
	_touch_button("▶", Vector2(118, 500), 1.0)
	var act := Button.new()
	act.text = "E"
	act.position = Vector2(1170, 500)
	act.size = Vector2(76, 64)
	act.add_theme_font_size_override("font_size", 26)
	act.modulate.a = 0.55
	act.pressed.connect(func() -> void:
		if _phase == "play":
			interact()
		elif _phase == "timing":
			_on_push_gate())
	add_child(act)

	_meter_bar = ProgressBar.new()
	_meter_bar.position = Vector2(390, 452)
	_meter_bar.size = Vector2(500, 26)
	_meter_bar.max_value = 100.0
	_meter_bar.show_percentage = false
	_meter_bar.visible = false
	add_child(_meter_bar)

	_push_btn = Button.new()
	_push_btn.text = "ازقّ البوابة دلوقتي!"
	_push_btn.position = Vector2(530, 492)
	_push_btn.size = Vector2(240, 56)
	_push_btn.add_theme_font_size_override("font_size", 22)
	_push_btn.visible = false
	_push_btn.pressed.connect(_on_push_gate)
	add_child(_push_btn)


func _touch_button(text: String, pos: Vector2, dir: float) -> void:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = Vector2(76, 64)
	btn.add_theme_font_size_override("font_size", 28)
	btn.modulate.a = 0.55
	btn.button_down.connect(func() -> void: _touch_dir = dir)
	btn.button_up.connect(func() -> void:
		if _touch_dir == dir:
			_touch_dir = 0.0)
	add_child(btn)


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
	_dialogue_panel.visible = true
	_dialogue_name.text = who
	_dialogue_text.text = text
	_grandpa.texture = GRANDPA_TALK if who == "الجد حكيم" else GRANDPA


func _start_wave(i: int) -> void:
	_wave = i
	_phase = "memory"
	_busy = false
	_carrying = {}
	_carry_icon.visible = false
	var w: Dictionary = WAVES[i]
	_title.text = "ليلة العاصفة — " + String(w.title)
	_young.texture = YOUNG[String(w.young)]
	_memory_panel.visible = false
	_meter_bar.visible = false
	_push_btn.visible = false
	_continue_btn.visible = false
	_hint.text = ""
	_salim.play("watch")
	_ali.play("idle")
	_spawn_tools()
	_grandpa_say("ذكرى الجد حكيم • " + String(w.title), String(w.memory), _begin_play)


func _spawn_tools() -> void:
	for n in _tool_nodes:
		n.queue_free()
	_tool_nodes.clear()
	for t in WAVES[_wave].tools:
		var holder := Control.new()
		holder.position = Vector2(float(t.x) - 60.0, GROUND_Y - 104.0)
		holder.size = Vector2(120, 104)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture = TOOLS[String(t.tool)]
		icon.position = Vector2(18, 24)
		icon.size = Vector2(84, 80)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = String(t.label)
		label.position = Vector2(0, 0)
		label.size = Vector2(120, 24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color("#fff5dc"))
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		add_child(holder)
		holder.add_child(label)
		holder.add_child(icon)
		icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
		icon.position = Vector2(18, 24)
		icon.size = Vector2(84, 80)
		label.position = Vector2(0, 0)
		label.size = Vector2(120, 24)
		_tool_nodes.append(holder)


func _grandpa_say(title: String, text: String, after: Callable) -> void:
	_after_mentor = after
	_mentor.show_flashback(title, "", text, null)


func _on_mentor_finished() -> void:
	if _after_mentor.is_valid():
		var cb := _after_mentor
		_after_mentor = Callable()
		cb.call()


func _begin_play() -> void:
	if _phase == "memory":
		_phase = "play"
		_say("علي", String(WAVES[_wave].ask))


func _on_continue() -> void:
	if _busy:
		return
	if _phase == "memory":
		_phase = "play"
		_continue_btn.visible = false
		_say("علي", String(WAVES[_wave].ask))
		get_tree().create_timer(4.5).timeout.connect(func() -> void:
			if _phase == "play" and not _busy:
				_dialogue_panel.visible = false)
	elif _phase == "done":
		get_tree().change_scene_to_file("res://scenes/tree_of_knowledge.tscn")


func _near_tool() -> Dictionary:
	for t in WAVES[_wave].tools:
		if absf(_ali.position.x - float(t.x)) < 70.0:
			return t
	return {}


func _near_station() -> bool:
	return absf(_ali.position.x - float(WAVES[_wave].station_x)) < 85.0


func _update_hint() -> void:
	for i in _tool_nodes.size():
		var t: Dictionary = WAVES[_wave].tools[i]
		var lbl: Label = _tool_nodes[i].get_child(0)
		lbl.visible = absf(_ali.position.x - float(t.x)) < 130.0
	if _carrying.is_empty():
		var t := _near_tool()
		_hint.text = ("اضغط E عشان تاخد: " + String(t.label)) if not t.is_empty() else ""
	else:
		_hint.text = ("اضغط E عشان تشتغل عند " + String(WAVES[_wave].station)) if _near_station() else ("شايل: " + String(_carrying.label) + " — روح عند " + String(WAVES[_wave].station))


## Ali picks up a tool, or uses the carried tool at the station.
func interact() -> void:
	if _busy or _phase != "play":
		return
	if _carrying.is_empty():
		var t := _near_tool()
		if t.is_empty():
			return
		_carrying = t
		_carry_icon.texture = TOOLS[String(t.tool)]
		_carry_icon.visible = true
		var hop := create_tween()
		hop.tween_property(_salim, "position:y", _salim.position.y - 26.0, 0.16)
		hop.tween_property(_salim, "position:y", _salim.position.y, 0.2)
		_say("علي", "خدت " + String(t.label) + "… يلا على " + String(WAVES[_wave].station) + "!")
		return
	if not _near_station():
		return
	_use_tool(_carrying)


func _use_tool(t: Dictionary) -> void:
	_busy = true
	_hint.text = ""
	_ali.play("push")
	if not bool(t.ok):
		_flash = 0.85
		_salim.play("surprise")
		var tw := create_tween()
		tw.tween_property(_ali, "position:x", _ali.position.x + 16.0, 0.07)
		tw.tween_property(_ali, "position:x", _ali.position.x - 16.0, 0.07)
		tw.tween_property(_ali, "position:x", _ali.position.x, 0.07)
		_grandpa_say("ذكرى الجد حكيم", String(t.reply), func() -> void:
			_carrying = {}
			_carry_icon.visible = false
			_busy = false
			_salim.play("watch")
			_ali.play("idle")
			_say("علي", String(WAVES[_wave].ask)))
		return
	_carrying = {}
	_carry_icon.visible = false
	_lamps_on = _wave + 1
	_salim.play("cheer")
	_grandpa_say("ذكرى الجد حكيم", String(t.reply), func() -> void:
		_busy = false
		_ali.play("idle")
		if _wave == 2:
			_phase = "timing"
			_meter = 0.0
			_meter_dir = 1.0
			_meter_bar.visible = true
			_push_btn.visible = true
			_ali.play("push")
		else:
			_start_wave.call_deferred(_wave + 1))


func _on_push_gate() -> void:
	if _busy or _phase != "timing":
		return
	if _meter >= 0.38 and _meter <= 0.72:
		_phase = "done"
		_meter_bar.visible = false
		_push_btn.visible = false
		_lamps_on = 3
		_salim.play("cheer")
		_ali.play("idle")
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
		_ali.play("push")


func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	_fx.draw_colored_polygon(pts, color)


func _draw_fx() -> void:
	var size := _fx.size
	if size.x <= 0.0:
		size = Vector2(1280, 720)
	var rain := Color(0.75, 0.85, 1.0, 0.35)
	for i in 90:
		var x := fmod(float(i * 173) + _time * 260.0, size.x + 40.0) - 20.0
		var y := fmod(float(i * 97) + _time * 620.0, size.y)
		_fx.draw_line(Vector2(x, y), Vector2(x - 5.0, y + 16.0), rain, 1.4)
	if _flash > 0.0:
		_fx.draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, _flash * 0.35))
	var lamp_pos := [Vector2(335, 205), Vector2(575, 250), Vector2(815, 215)]
	for i in _lamps_on:
		var p: Vector2 = lamp_pos[i]
		for r in [64.0, 42.0, 24.0]:
			_fx.draw_circle(p, r, Color(1.0, 0.78, 0.35, 0.10))
	# Contact shadows anchored under characters and tools.
	if _ali:
		_ellipse(Vector2(_ali.position.x, GROUND_Y + 4.0), Vector2(46, 10), Color(0, 0, 0, 0.38))
	if _salim:
		_ellipse(Vector2(_salim.position.x, 512.0), Vector2(40, 9), Color(0, 0, 0, 0.35))
	for t in WAVES[_wave].tools:
		_ellipse(Vector2(float(t.x), GROUND_Y + 2.0), Vector2(34, 8), Color(0, 0, 0, 0.32))
	# Station marker while playing: small ring + badge, no clutter.
	if _phase == "play":
		var sx := float(WAVES[_wave].station_x)
		var pulse := 0.5 + 0.3 * sin(_time * 3.0)
		_fx.draw_arc(Vector2(sx, GROUND_Y - 30.0), 30.0, 0, TAU, 36,
			Color(0.45, 0.95, 0.75, pulse), 2.5, true)
		_fx.draw_circle(Vector2(sx, GROUND_Y - 72.0), 9.0, Color(0.06, 0.14, 0.16, 0.9))
		_fx.draw_arc(Vector2(sx, GROUND_Y - 72.0), 9.0, 0, TAU, 24,
			Color(0.45, 0.95, 0.75, pulse), 1.5, true)
	if _phase == "timing":
		var x0 := 390.0 + 500.0 * 0.38
		var x1 := 390.0 + 500.0 * 0.72
		_fx.draw_rect(Rect2(x0, 448, x1 - x0, 6), Color(0.35, 0.95, 0.45, 0.9))
