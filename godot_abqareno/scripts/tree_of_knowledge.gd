class_name TreeOfKnowledge
extends Control

const ELECTRIC := "res://scenes/conductors_1.tscn"
const SERIES := "res://scenes/series_switches.tscn"
const MAGNET := "res://scenes/electromagnet.tscn"
const ELECTRIC_SCENES: Array[String] = [ELECTRIC, SERIES, MAGNET]
const LEVEL_ORDER: Array[String] = [
	"res://scenes/level_1.tscn",
	"res://scenes/level_2.tscn",
	"res://scenes/level_3.tscn",
	ELECTRIC, SERIES, MAGNET,
]
const GOLD := Color("#ffda83")
const TEAL := Color("#86f9da")
const INK := Color("#102833")
# Coordinates of the painted lanterns in the original 2048 × 1152 illustration.
const LEVELS := [
	{"scene": LEVEL_ORDER[0], "title": "وادي الروافع", "subtitle": "ارفع الحجر بعصاية!", "point": Vector2(1187, 674)},
	{"scene": LEVEL_ORDER[1], "title": "ممرّ الغروب", "subtitle": "الكورة التقيلة بتكسب", "point": Vector2(1345, 742)},
	{"scene": LEVEL_ORDER[2], "title": "معبر الطاحونة", "subtitle": "إيه اللي بيطفو وإيه بيغرق؟", "point": Vector2(1552, 777)},
	{"scene": ELECTRIC, "title": "الطريق المقطوع", "subtitle": "الموصلات والعوازل", "point": Vector2(350, 740)},
	{"scene": SERIES, "title": "إيد واحدة متسقفش", "subtitle": "مفتاحان على التوالي", "point": Vector2(478, 746)},
	{"scene": MAGNET, "title": "قوة المغناطيس", "subtitle": "المغناطيس الكهربائي", "point": Vector2(606, 766)},
]

const ALI_PORTRAIT := preload("res://assets/sprites/kid/idle_1.png")
const READER := preload("res://scripts/tree_reader.gd")
const BIRDS := [
	preload("res://assets/sfx/bird_chirp_1.wav"),
	preload("res://assets/sfx/bird_chirp_2.wav"),
]

var _overlay: Control
var _leaf_nodes: Array[Dictionary] = []
var _map_rect: Rect2
var _selection := -1
var _details: PanelContainer
var _title: Label
var _description: Label
var _play: Button
var _physics_label: Label
var _electric_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _confirm_panel: PanelContainer
var _toast_timer: float = 0.0
var _time: float = 0.0
var _loading: bool = false
var _motes: Array[Dictionary] = []
var _falling_leaves: Array[Dictionary] = []
var _ali_rect: TextureRect

var _completed_count: int = 0
var _current_scene: String = ""
var _has_resume: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_state()
	_init_motes()
	_init_falling_leaves()
	_build_overlay()
	_build_ali()
	var soon := Label.new()
	soon.text = LocaleManager.tr_pair("فرع جديد قريبًا", "New branch coming soon")
	soon.position = Vector2(215, 205)
	soon.size = Vector2(280, 44)
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	soon.text_direction = LocaleManager.text_dir()
	soon.add_theme_font_size_override("font_size", 26)
	soon.add_theme_color_override("font_color", Color("#e9d5ff"))
	soon.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.16, 0.9))
	soon.add_theme_constant_override("outline_size", 8)
	soon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(soon)
	_build_top_bar()
	_build_lanterns()
	_build_details()
	_build_toast()
	_build_confirm_dialog()
	_layout_elements()
	resized.connect(_layout_elements)
	var breeze: AudioStreamPlayer = $Breeze
	var wind := breeze.stream.duplicate() as AudioStreamWAV
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = roundi(wind.get_length() * wind.mix_rate)
	breeze.stream = wind
	breeze.play()
	create_tween().tween_property(breeze, "volume_db", -15.0, 1.2)

func _play_bird() -> void:
	var birds: AudioStreamPlayer = $Birds
	birds.stream = BIRDS.pick_random()
	birds.pitch_scale = randf_range(0.92, 1.06)
	birds.play()
	$BirdTimer.start(randf_range(7.0, 15.0))


func _load_state() -> void:
	var completed := SaveGame.get_completed_levels()
	_completed_count = 0
	for path in LEVEL_ORDER:
		if path not in completed:
			break
		_completed_count += 1
	_current_scene = LEVEL_ORDER[_completed_count % LEVEL_ORDER.size()]
	var data := SaveGame.load_progress()
	_has_resume = _completed_count > 0 or (data.get("scene_path") == _current_scene and data.get("has_checkpoint", false))


func _init_motes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	for i in 22:
		_motes.append({
			"nx": rng.randf_range(0.08, 0.94),
			"ny": rng.randf_range(0.14, 0.88),
			"r": rng.randf_range(1.8, 3.8),
			"phase": rng.randf_range(0.0, TAU),
			"spd": rng.randf_range(0.5, 1.3),
		})


func _init_falling_leaves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for i in 42:
		_falling_leaves.append({
			"x": rng.randf_range(0.05, 0.98),
			"y": rng.randf_range(-0.1, 1.0),
			"fall": rng.randf_range(0.018, 0.045),
			"drift": rng.randf_range(0.010, 0.035),
			"phase": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(0.8, 2.4),
			"size": rng.randf_range(5.0, 11.0),
			"gold": rng.randf() < 0.35,
		})


func _build_ali() -> void:
	_ali_rect = READER.new()
	_ali_rect.name = "AliReading"
	add_child(_ali_rect)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "PollenAndLight"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_on_overlay_draw)
	add_child(_overlay)


func _on_overlay_draw() -> void:
	if _overlay == null:
		return
	var vp := size
	if vp.x < 10.0 or vp.y < 10.0:
		return

	# Soft contact shadow grounding Ali on the grass (sun from the right)
	var ali_base := _ali_rect.position + _ali_rect.size * Vector2(0.5, 1.01)
	var sh_w := _ali_rect.size.x * 0.57
	for i in 5:
		var t := float(i) / 5.0
		_overlay.draw_set_transform(ali_base + Vector2(-sh_w * 0.12, 0), 0, Vector2(1, 0.22))
		_overlay.draw_circle(Vector2.ZERO, sh_w * (1.0 - t * 0.55), Color(0.05, 0.10, 0.04, 0.10))
	_overlay.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Falling leaves drifting on the breeze
	for lf in _falling_leaves:
		var sway := sin(_time * 1.6 + float(lf["phase"])) * 26.0
		var lpt := Vector2(float(lf["x"]) * vp.x + sway, float(lf["y"]) * vp.y)
		var lsize := float(lf["size"])
		var lcol := Color(0.85, 0.66, 0.22, 0.85) if bool(lf["gold"]) else Color(0.32, 0.58, 0.24, 0.85)
		var ang := _time * float(lf["spin"]) + float(lf["phase"])
		var pts := PackedVector2Array()
		for k in 8:
			var t := float(k) / 8.0 * TAU
			var local := Vector2(cos(t) * lsize, sin(t) * lsize * 0.45)
			pts.append(lpt + local.rotated(ang))
		_overlay.draw_colored_polygon(pts, lcol)

	# Gentle drifting sunlit pollen motes
	for m in _motes:
		var x := float(m["nx"]) * vp.x + sin(_time * float(m["spd"]) + float(m["phase"])) * 16.0
		var y := float(m["ny"]) * vp.y + cos(_time * float(m["spd"]) * 0.8 + float(m["phase"])) * 10.0
		var alpha := 0.28 + 0.24 * sin(_time * 1.9 + float(m["phase"]))
		_overlay.draw_circle(Vector2(x, y), float(m["r"]), Color(1.0, 0.94, 0.62, alpha))


func _make_pill_style(bg: Color, border: Color, radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_button(text: String, min_sz: Vector2, bg: Color, border: Color = Color(1, 1, 1, 0.28)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 18)
	var sb := _make_pill_style(bg, border, 14, 2)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_hi := sb.duplicate()
	sb_hi.bg_color = bg.lightened(0.16)
	btn.add_theme_stylebox_override("hover", sb_hi)
	btn.add_theme_stylebox_override("pressed", sb_hi)
	return btn


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "AliProgressBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 20
	bar.offset_top = 14
	bar.offset_right = -20
	bar.offset_bottom = 88
	var sb := _make_pill_style(Color(0.06, 0.14, 0.18, 0.84), Color(0.95, 0.78, 0.36, 0.85), 20, 2)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 10
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(hbox)

	# Action buttons on the left (RTL visual end)
	var btn_new := _make_button("ابدأ من البداية", Vector2(148, 46), Color(0.15, 0.22, 0.29, 0.92))
	btn_new.pressed.connect(_on_new_game_pressed)
	hbox.add_child(btn_new)

	if _has_resume:
		var btn_cont := _make_button("متابعة اللعب", Vector2(148, 46), Color("#e69342"), Color("#fef08a"))
		btn_cont.pressed.connect(_on_continue_pressed)
		hbox.add_child(btn_cont)

	# Progress meter in the middle
	var prog_col := VBoxContainer.new()
	prog_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog_col.add_theme_constant_override("separation", 4)
	hbox.add_child(prog_col)

	var top_txt := HBoxContainer.new()
	top_txt.alignment = BoxContainer.ALIGNMENT_END
	top_txt.add_theme_constant_override("separation", 12)
	prog_col.add_child(top_txt)

	var count_lbl := Label.new()
	count_lbl.text = tr("اكتملت %d من %d") % [_completed_count, LEVELS.size()]
	count_lbl.text_direction = LocaleManager.text_dir()
	count_lbl.add_theme_font_size_override("font_size", 16)
	count_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	top_txt.add_child(count_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "شجرة المعرفة • تقدّم علي"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_direction = LocaleManager.text_dir()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color("#fff5dc"))
	top_txt.add_child(title_lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = float(LEVELS.size())
	pb.value = float(_completed_count)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(180, 12)
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.14, 0.24, 0.28, 0.90)
	pb_bg.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", pb_bg)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color("#f4c24d")
	pb_fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("fill", pb_fill)
	prog_col.add_child(pb)

	# Circular portrait of Ali on the right
	var avatar_wrap := PanelContainer.new()
	avatar_wrap.custom_minimum_size = Vector2(56, 56)
	avatar_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var av_sb := StyleBoxFlat.new()
	av_sb.bg_color = Color("#f4e2b8")
	av_sb.set_corner_radius_all(28)
	av_sb.set_border_width_all(3)
	av_sb.border_color = Color("#f4c24d")
	avatar_wrap.add_theme_stylebox_override("panel", av_sb)
	hbox.add_child(avatar_wrap)

	var avatar := TextureRect.new()
	avatar.texture = ALI_PORTRAIT
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size = Vector2(52, 52)
	avatar_wrap.add_child(avatar)


func _branch_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_stylebox_override("normal", _make_pill_style(Color("#102833ee"), color, 19))
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 19)
	add_child(label)
	label.reset_size()
	return label


func _build_lanterns() -> void:
	_physics_label = _branch_label("الفيزياء", GOLD)
	_electric_label = _branch_label("الكهرباء", TEAL)
	for i in LEVELS.size():
		var level: Dictionary = LEVELS[i]
		var path: String = level.scene
		var status := "unlocked"
		if i < _completed_count:
			status = "completed"
		elif i > _completed_count:
			status = "locked"
		elif path == _current_scene:
			status = "current"
		var button := Button.new()
		button.name = "Leaf_" + path.get_file().get_basename()
		button.flat = true
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.accessibility_name = level.title
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_child(button)
		_leaf_nodes.append({"node":button, "scene":path, "status":status})
		button.draw.connect(_draw_lantern.bind(i))
		button.pressed.connect(_select.bind(i))


func _draw_lantern(i: int) -> void:
	var entry := _leaf_nodes[i]
	var button: Button = entry.node
	var center := button.size * 0.5
	var selected := _selection == i or button.has_focus() or button.is_hovered()
	var color := TEAL if entry.scene in ELECTRIC_SCENES else GOLD
	if entry.status == "locked":
		color = Color("#d5dfea")
	elif entry.status == "completed":
		color = Color("#91f4a9")
	var radius := 24.0 + (2.0 * sin(_time * 3.0) if selected else 0.0)
	if selected or entry.status == "current":
		for width in [15, 9, 5]:
			button.draw_arc(center, radius, 0, TAU, 48, Color(color, 0.14), width, true)
	button.draw_arc(center, radius, 0, TAU, 48, INK, 5, true)
	button.draw_arc(center, radius, 0, TAU, 48, color, 3 if selected else 2, true)
	var badge := center + Vector2(0, -34)
	button.draw_circle(badge, 15, INK, true, -1, true)
	button.draw_arc(badge, 15, 0, TAU, 36, color, 1.5, true)
	if entry.status == "locked":
		button.draw_arc(badge + Vector2.UP, 4, PI, TAU, 12, color, 2, true)
		button.draw_rect(Rect2(badge - Vector2(6, 1), Vector2(12, 8)), color)
	elif entry.status == "completed":
		button.draw_polyline(PackedVector2Array([badge+Vector2(-7,0), badge+Vector2(-2,5), badge+Vector2(7,-5)]), color, 3, true)
	else:
		var number := i + 1
		button.draw_string(ThemeDB.fallback_font, badge + Vector2(-14, 6), str(number), HORIZONTAL_ALIGNMENT_CENTER, 28, 17, color)


func _build_details() -> void:
	_details = PanelContainer.new()
	_details.name = "LevelDetails"
	_details.hide()
	add_child(_details)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_details.add_child(row)
	_play = _make_button("ابدأ", Vector2(138, 54), Color("#24795f"))
	_play.pressed.connect(_play_selected)
	row.add_child(_play)
	var text := VBoxContainer.new()
	text.custom_minimum_size.x = 230
	row.add_child(text)
	_title = Label.new()
	_description = Label.new()
	for label in [_title, _description]:
		label.text_direction = LocaleManager.text_dir()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		text.add_child(label)
	_title.add_theme_font_size_override("font_size", 22)
	_description.add_theme_font_size_override("font_size", 17)
	_description.add_theme_color_override("font_color", Color("#e5eef4"))


func _select(i: int) -> void:
	if _loading or _confirm_panel.visible:
		return
	_selection = i
	var entry := _leaf_nodes[i]
	var color := TEAL if entry.scene in ELECTRIC_SCENES else GOLD
	_details.add_theme_stylebox_override("panel", _make_pill_style(Color("#102833f5"), color, 20))
	_title.add_theme_color_override("font_color", color)
	_title.text = "%d • %s" % [i + 1, LocaleManager.tr_text(LEVELS[i].title)]
	_description.text = LocaleManager.tr_text(LEVELS[i].subtitle)
	_play.disabled = entry.status == "locked"
	if _play.disabled:
		_play.text = LocaleManager.tr_text("مغلقة")
		_description.text = LocaleManager.tr_pair("أكمل المرحلة %d أولًا", "Finish Level %d first") % (_completed_count + 1)
	elif entry.status == "completed":
		_play.text = LocaleManager.tr_text("العب مجددًا")
	else:
		_play.text = LocaleManager.tr_text("متابعة") if _has_resume and entry.scene == _current_scene else LocaleManager.tr_text("ابدأ")
	_details.show()
	_details.reset_size()
	_position_details()


func _play_selected() -> void:
	if _selection < 0 or _confirm_panel.visible or _play.disabled:
		return
	var entry := _leaf_nodes[_selection]
	_launch_level(entry.scene, _has_resume and entry.scene == _current_scene)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "Toast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -240
	_toast_panel.offset_top = -84
	_toast_panel.offset_right = 240
	_toast_panel.offset_bottom = -30
	_toast_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.06, 0.14, 0.18, 0.94), Color("#f4c24d"), 16, 2))
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.text_direction = LocaleManager.text_dir()
	_toast_label.add_theme_font_size_override("font_size", 17)
	_toast_label.add_theme_color_override("font_color", Color("#fef08a"))
	_toast_panel.add_child(_toast_label)


func _build_confirm_dialog() -> void:
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "ConfirmReset"
	_confirm_panel.visible = false
	_confirm_panel.set_anchors_preset(Control.PRESET_CENTER)
	_confirm_panel.offset_left = -210
	_confirm_panel.offset_top = -88
	_confirm_panel.offset_right = 210
	_confirm_panel.offset_bottom = 88
	_confirm_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.08, 0.14, 0.20, 0.96), Color("#fef08a"), 22, 2))
	add_child(_confirm_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_confirm_panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "هل تريد مسح التقدّم والبدء من جديد؟"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text_direction = LocaleManager.text_dir()
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", Color("#fff5dc"))
	vbox.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)

	var yes_btn := _make_button("نعم، ابدأ", Vector2(130, 44), Color("#c2410c"), Color("#fed7aa"))
	yes_btn.pressed.connect(func():
		_confirm_panel.visible = false
		SaveGame.clear_save()
		_launch_level(LEVEL_ORDER[0], false)
	)
	row.add_child(yes_btn)

	var no_btn := _make_button("إلغاء", Vector2(120, 44), Color(0.16, 0.24, 0.30, 0.94))
	no_btn.pressed.connect(func(): _confirm_panel.visible = false)
	row.add_child(no_btn)


func _map_point(point: Vector2) -> Vector2:
	return _map_rect.position + point * _map_rect.size / Vector2(2048, 1152)


func _position_details() -> void:
	_details.position = Vector2((size.x - _details.size.x) * 0.5, 108)


func _layout_elements() -> void:
	if size.x < 10 or size.y < 10:
		return
	# A bottom-aligned cover keeps Ali's boots visible even on ultrawide phones.
	var extent := Vector2(2048, 1152) * maxf(size.x / 2048.0, size.y / 1152.0)
	_map_rect = Rect2(Vector2((size.x - extent.x) * 0.5, size.y - extent.y), extent)
	$Background.position = _map_rect.position
	$Background.size = extent
	for i in _leaf_nodes.size():
		var button: Button = _leaf_nodes[i].node
		button.size = Vector2(74, 92)
		button.position = _map_point(LEVELS[i].point) - button.size * 0.5
	_physics_label.position = _map_point(Vector2(1360, 564)) - _physics_label.size * 0.5
	_electric_label.position = _map_point(Vector2(478, 608)) - _electric_label.size * 0.5
	_ali_rect.size = Vector2.ONE * extent.y * (212.0 / 1152.0)
	_ali_rect.position = _map_point(Vector2(638, 1062)) - _ali_rect.size * Vector2(0.5, 1.0)
	_position_details()
	_overlay.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	# Breeze: falling leaves drift down-left and recycle to the canopy
	for lf in _falling_leaves:
		lf["y"] = float(lf["y"]) + float(lf["fall"]) * delta
		lf["x"] = float(lf["x"]) - float(lf["drift"]) * delta
		if float(lf["y"]) > 1.05 or float(lf["x"]) < -0.05:
			lf["y"] = randf_range(-0.08, 0.25)
			lf["x"] = randf_range(0.25, 1.0)
	if int(floor(_time * 30.0)) != int(floor((_time - delta) * 30.0)):
		for entry in _leaf_nodes:
			entry.node.queue_redraw()
		if _overlay != null:
			_overlay.queue_redraw()


func _show_toast(msg: String) -> void:
	if _toast_label == null or _toast_panel == null:
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 2.6


func _on_continue_pressed() -> void:
	if not _confirm_panel.visible:
		_launch_level(_current_scene, true)


func _on_new_game_pressed() -> void:
	if _has_resume and _confirm_panel != null:
		_confirm_panel.visible = true
		return
	SaveGame.clear_save()
	_launch_level(LEVEL_ORDER[0], false)


func _launch_level(scene_path: String, resume: bool) -> void:
	if _loading or not SaveGame.is_level_unlocked(scene_path, LEVEL_ORDER):
		return
	_loading = true
	SaveGame.pending_continue = resume
	var overlay := preload("res://scripts/level_loader.gd").new()
	get_tree().root.add_child(overlay)
	overlay.failed.connect(func():
		_loading = false
		_show_toast("تعذّر تحميل المرحلة، حاول مرة أخرى.")
	)
	overlay.start(scene_path)


func get_leaf_statuses() -> Dictionary:
	var out := {}
	for entry in _leaf_nodes:
		out[String(entry["scene"])] = String(entry["status"])
	return out
