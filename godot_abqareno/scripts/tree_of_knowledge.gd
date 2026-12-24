class_name TreeOfKnowledge
extends Control

const LEVEL_ORDER: Array[String] = [
	"res://scenes/level_1.tscn",
	"res://scenes/level_2.tscn",
	"res://scenes/level_3.tscn",
	"res://scenes/level_4.tscn",
]

const PHYSICS_LEAVES := [
	{
		"scene": "res://scenes/level_1.tscn",
		"title": "وادي الروافع",
		"subtitle": "قانون الرافعة والعزم",
		"image": preload("res://assets/bg_meadow.jpg"),
		"norm_pos": Vector2(0.582, 0.586),
		"label_dy": 82,
	},
	{
		"scene": "res://scenes/level_2.tscn",
		"title": "ممرّ الغروب",
		"subtitle": "الطاقة والزخم",
		"image": preload("res://assets/bg_sunset.jpg"),
		"norm_pos": Vector2(0.657, 0.638),
		"label_dy": 132,
	},
	{
		"scene": "res://scenes/level_3.tscn",
		"title": "معبر الطاحونة",
		"subtitle": "قاعدة أرخميدس والطفو",
		"image": preload("res://assets/bg_river.jpg"),
		"norm_pos": Vector2(0.721, 0.651),
		"label_dy": 82,
	},
	{
		"scene": "res://scenes/level_4.tscn",
		"title": "ميزان الكسور",
		"subtitle": "فرع الرياضيات • التوازن",
		"image": preload("res://assets/bg_meadow.jpg"),
		"norm_pos": Vector2(0.265, 0.425),
		"label_dy": 82,
	},
	{
		"scene": "res://scenes/conductors_1.tscn",
		"title": "الطريق المقطوع",
		"subtitle": "الموصلات والعوازل ⚡",
		"image": preload("res://assets/conductors/bg_workshop.jpg"),
		"norm_pos": Vector2(0.759, 0.664),
		"label_dy": 132,
	},
]

const CHEM_ORDER: Array[String] = [
	"res://scenes/chem_1.tscn",
	"res://scenes/chem_2.tscn",
	"res://scenes/chem_3.tscn",
]

const CHEMISTRY_LEAVES := [
	{
		"scene": "res://scenes/chem_1.tscn",
		"title": "قبة البخار",
		"subtitle": "حالات المادة والتكثيف",
		"image": preload("res://assets/bg_meadow.jpg"),
		"norm_pos": Vector2(0.295, 0.664),
		"label_dy": 132,
	},
	{
		"scene": "res://scenes/chem_2.tscn",
		"title": "البيت المتعادل",
		"subtitle": "الأحماض والقواعد",
		"image": preload("res://assets/bg_sunset.jpg"),
		"norm_pos": Vector2(0.221, 0.642),
		"label_dy": 82,
	},
	{
		"scene": "res://scenes/chem_3.tscn",
		"title": "مصفاة النبع",
		"subtitle": "المخاليط والفصل",
		"image": preload("res://assets/bg_river.jpg"),
		"norm_pos": Vector2(0.171, 0.638),
		"label_dy": 132,
	},
]

const FUTURE_BRANCHES := [
	{
		"name": "الفلك",
		"icon": "✦",
		"norm_pos": Vector2(0.505, 0.16),
	},
]

const ALI_PORTRAIT := preload("res://assets/sprites/kid/idle_1.png")
const LANTERN_GOLD := preload("res://assets/tree/lantern_gold.png")
const LANTERN_TEAL := preload("res://assets/tree/lantern_teal.png")
const LANTERN_VIOLET := preload("res://assets/tree/lantern_violet.png")
const LANTERN_LOCKED := preload("res://assets/tree/lantern_locked.png")
const ALI_LOOKUP_FRAMES := [
	preload("res://assets/sprites/kid/lookup_1.png"),
	preload("res://assets/sprites/kid/lookup_2.png"),
	preload("res://assets/sprites/kid/lookup_3.png"),
	preload("res://assets/sprites/kid/lookup_4.png"),
]

@export var physics_branch_anchor: Vector2 = Vector2(0.50, 0.60)
@export var chemistry_branch_anchor: Vector2 = Vector2(0.375, 0.545)

var _overlay: Control
var _leaf_nodes: Array[Dictionary] = []
var _chem_leaf_nodes: Array[Dictionary] = []
var _branch_pills: Array[Dictionary] = []
var _physics_label: PanelContainer
var _chem_label: PanelContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _confirm_panel: PanelContainer
var _toast_timer: float = 0.0
var _time: float = 0.0
var _loading: bool = false
var _motes: Array[Dictionary] = []
var _falling_leaves: Array[Dictionary] = []
var _ali_rect: TextureRect
var _ali_frame_timer: float = 0.0
var _ali_frame_idx: int = 0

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
	_build_top_bar()
	_build_physics_branch()
	_build_chemistry_branch()
	_build_future_branches()
	_build_toast()
	_build_confirm_dialog()
	_layout_elements()
	resized.connect(_layout_elements)


func _load_state() -> void:
	_completed_count = 0
	for leaf in PHYSICS_LEAVES:
		if SaveGame.is_level_completed(leaf["scene"]):
			_completed_count += 1
	for path in CHEM_ORDER:
		if SaveGame.is_level_completed(path):
			_completed_count += 1
	_has_resume = SaveGame.has_resumable_save()
	var data := SaveGame.load_progress()
	_current_scene = String(data.get("scene_path", LEVEL_ORDER[0])) if not data.is_empty() else LEVEL_ORDER[0]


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
	# Ali stands under the tree looking up at the glowing fruits, scarf in the breeze.
	_ali_rect = TextureRect.new()
	_ali_rect.name = "AliLookingUp"
	_ali_rect.texture = ALI_LOOKUP_FRAMES[0]
	_ali_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ali_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ali_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ali_rect.visible = false  # Ali is painted into the background picture
	add_child(_ali_rect)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "PollenAndStems"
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

	# Subtle golden branch stems connecting the Physics trunk anchor across the 3 leaves
	var prev_pt := physics_branch_anchor * vp
	for entry in _leaf_nodes:
		var np: Vector2 = entry["norm_pos"]
		var pt := np * vp
		_overlay.draw_line(prev_pt, pt, Color(0.24, 0.16, 0.08, 0.18), 3.0, true)
		_overlay.draw_line(prev_pt, pt, Color(0.98, 0.84, 0.42, 0.28), 1.5, true)
		prev_pt = pt

	# Subtle teal/copper branch stems connecting the Chemistry trunk anchor across its 3 leaves
	var prev_chem := chemistry_branch_anchor * vp
	for entry in _chem_leaf_nodes:
		var cnp: Vector2 = entry["norm_pos"]
		var cpt := cnp * vp
		_overlay.draw_line(prev_chem, cpt, Color(0.16, 0.22, 0.22, 0.18), 3.0, true)
		_overlay.draw_line(prev_chem, cpt, Color(0.47, 0.88, 0.74, 0.30), 1.5, true)
		prev_chem = cpt

	# Soft pulsing golden halo behind the active/current leaf
	for entry in _leaf_nodes:
		if String(entry["status"]) == "current":
			var pt := (entry["norm_pos"] as Vector2) * vp
			var pulse := 1.0 + sin(_time * 2.8) * 0.08
			_overlay.draw_circle(pt, 30.0 * pulse, Color(1.0, 0.86, 0.38, 0.18))
			_overlay.draw_circle(pt, 23.0 * pulse, Color(1.0, 0.90, 0.50, 0.24))
	for entry in _chem_leaf_nodes:
		if String(entry["status"]) == "current":
			var pt := (entry["norm_pos"] as Vector2) * vp
			var pulse := 1.0 + sin(_time * 2.8) * 0.08
			_overlay.draw_circle(pt, 30.0 * pulse, Color(0.47, 0.88, 0.74, 0.20))
			_overlay.draw_circle(pt, 23.0 * pulse, Color(0.62, 0.95, 0.84, 0.26))

	# Warm fruit glow behind every level medallion, coloured by branch
	for entry in _leaf_nodes:
		var gpt := (entry["norm_pos"] as Vector2) * vp
		var gcol := Color(1.0, 0.78, 0.30, 0.20) if String(entry["status"]) != "locked" else Color(0.55, 0.60, 0.55, 0.10)
		_overlay.draw_circle(gpt, 26.0, gcol)
		_overlay.draw_circle(gpt, 19.0, Color(gcol, gcol.a + 0.10))
	for entry in _chem_leaf_nodes:
		var cpt2 := (entry["norm_pos"] as Vector2) * vp
		var ccol := Color(0.30, 0.90, 0.75, 0.18) if String(entry["status"]) != "locked" else Color(0.55, 0.60, 0.55, 0.10)
		_overlay.draw_circle(cpt2, 26.0, ccol)
		_overlay.draw_circle(cpt2, 19.0, Color(ccol, ccol.a + 0.10))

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
	count_lbl.text = "%d / %d مكتمل" % [_completed_count, PHYSICS_LEAVES.size() + CHEM_ORDER.size()]
	count_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	count_lbl.add_theme_font_size_override("font_size", 16)
	count_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	top_txt.add_child(count_lbl)

	var title_lbl := Label.new()
	title_lbl.text = "شجرة المعرفة • تقدّم علي"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color("#fff5dc"))
	top_txt.add_child(title_lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = float(PHYSICS_LEAVES.size() + CHEM_ORDER.size())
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


func _build_physics_branch() -> void:
	# Active Physics branch badge
	_physics_label = PanelContainer.new()
	_physics_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_physics_label.add_theme_stylebox_override("panel", _make_pill_style(Color(0.08, 0.24, 0.20, 0.92), Color("#f4c24d"), 16, 2))
	var p_lbl := Label.new()
	p_lbl.text = "⚡ الفيزياء"
	p_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	p_lbl.add_theme_font_size_override("font_size", 20)
	p_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	_physics_label.add_child(p_lbl)
	add_child(_physics_label)

	var first_incomplete := ""
	for path in LEVEL_ORDER:
		if not SaveGame.is_level_completed(path):
			first_incomplete = path
			break

	for leaf in PHYSICS_LEAVES:
		var scene_path: String = String(leaf["scene"])
		var completed := SaveGame.is_level_completed(scene_path)
		# «الطريق المقطوع» is a standalone new level; keep it open to try.
		var unlocked := SaveGame.is_level_unlocked(scene_path, LEVEL_ORDER)
		var status := "locked"
		if completed:
			status = "completed"
		elif unlocked and (scene_path == _current_scene or scene_path == first_incomplete):
			status = "current"
		elif unlocked:
			status = "unlocked"

		var holder := Control.new()
		holder.name = "Leaf_" + scene_path.get_file().get_basename()
		holder.size = Vector2(148, 178)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)

		# Circular medallion holding level preview image
		var border_col := Color("#64748b")
		if status == "completed":
			border_col = Color("#4ade80")
		elif status == "current":
			border_col = Color("#fef08a")
		elif status == "unlocked":
			border_col = Color("#f4c24d")

		# Glowing lantern = the level node (gold physics, violet maths, grey when locked)
		var lantern := TextureRect.new()
		lantern.texture = LANTERN_LOCKED if status == "locked" else (LANTERN_VIOLET if scene_path.ends_with("level_4.tscn") else LANTERN_GOLD)
		lantern.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lantern.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lantern.position = Vector2(14, -34)
		lantern.size = Vector2(120, 148)
		lantern.visible = false  # the picture's own lanterns are the level nodes
		holder.add_child(lantern)

		# Level preview image inside the lantern glass, semi-transparent, lantern-sized
		var preview_clip := PanelContainer.new()
		preview_clip.position = Vector2(50, 28)
		preview_clip.size = Vector2(48, 48)
		preview_clip.custom_minimum_size = Vector2(48, 48)
		preview_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		preview_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pc_sb := StyleBoxFlat.new()
		pc_sb.bg_color = Color(0, 0, 0, 0)
		pc_sb.set_corner_radius_all(24)
		preview_clip.add_theme_stylebox_override("panel", pc_sb)
		preview_clip.visible = false  # picture lanterns stay clean, no preview overlay
		holder.add_child(preview_clip)
		holder.move_child(preview_clip, 0)
		lantern.modulate = Color(1, 1, 1, 0.82)
		var preview := TextureRect.new()
		preview.texture = leaf["image"]
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.custom_minimum_size = Vector2(48, 48)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.modulate = Color(1, 1, 1, 0.95) if status != "locked" else Color(0.7, 0.72, 0.75, 0.5)
		preview_clip.add_child(preview)

		# Status corner badge
		var badge_txt := ""
		var badge_col := Color("#f4c24d")
		if status == "completed":
			badge_txt = "✓"
			badge_col = Color("#16a34a")
		elif status == "locked":
			badge_txt = "🔒"
			badge_col = Color("#334155")
		elif status == "current":
			badge_txt = "ابدأ" if not (_has_resume and scene_path == _current_scene) else "متابعة"
			badge_col = Color("#d97706")

		if badge_txt != "":
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var b_sb := StyleBoxFlat.new()
			b_sb.bg_color = badge_col
			b_sb.border_color = Color("#fff5dc")
			b_sb.set_border_width_all(2)
			b_sb.set_corner_radius_all(12)
			b_sb.content_margin_left = 8
			b_sb.content_margin_right = 8
			b_sb.content_margin_top = 1
			b_sb.content_margin_bottom = 1
			badge.add_theme_stylebox_override("panel", b_sb)
			var bl := Label.new()
			bl.text = badge_txt
			bl.add_theme_font_size_override("font_size", 13)
			bl.add_theme_color_override("font_color", Color.WHITE)
			badge.add_child(bl)
			badge.position = Vector2(50, 58) if badge_txt.length() > 2 else Vector2(88, 18)
			holder.add_child(badge)

		# Transparent clickable hit-button covering the circle
		var hit_btn := Button.new()
		hit_btn.position = Vector2(18, 0)
		hit_btn.size = Vector2(112, 112)
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit_btn.pressed.connect(_on_leaf_pressed.bind(scene_path, status, String(leaf["title"])))
		holder.add_child(hit_btn)

		# Name + subtitle pill under circle
		var name_pill := PanelContainer.new()
		name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_pill.position = Vector2(-6, float(leaf.get("label_dy", 82)))
		name_pill.custom_minimum_size = Vector2(160, 0)
		var n_sb := _make_pill_style(
			Color(0.08, 0.16, 0.20, 0.88),
			Color("#f4c24d") if status != "locked" else Color(0.45, 0.52, 0.58, 0.65),
			14,
			2
		)
		n_sb.content_margin_left = 8
		n_sb.content_margin_right = 8
		n_sb.content_margin_top = 5
		n_sb.content_margin_bottom = 5
		name_pill.add_theme_stylebox_override("panel", n_sb)
		holder.add_child(name_pill)

		var n_box := VBoxContainer.new()
		n_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n_box.add_theme_constant_override("separation", 1)
		name_pill.add_child(n_box)

		var name_lbl := Label.new()
		name_lbl.text = String(leaf["title"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color("#fef08a") if status != "locked" else Color("#cbd5e1"))
		n_box.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = String(leaf["subtitle"])
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		n_box.add_child(sub_lbl)

		_leaf_nodes.append({
			"node": holder,
			"norm_pos": leaf["norm_pos"],
			"status": status,
			"scene": scene_path,
		})


func _build_chemistry_branch() -> void:
	_chem_label = PanelContainer.new()
	_chem_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chem_label.add_theme_stylebox_override("panel", _make_pill_style(Color(0.08, 0.24, 0.22, 0.92), Color("#78e2bd"), 16, 2))
	var c_lbl := Label.new()
	c_lbl.text = "🧪 الكيمياء"
	c_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	c_lbl.add_theme_font_size_override("font_size", 20)
	c_lbl.add_theme_color_override("font_color", Color("#b8f5e0"))
	_chem_label.add_child(c_lbl)
	add_child(_chem_label)

	var first_incomplete := ""
	for path in CHEM_ORDER:
		if not SaveGame.is_level_completed(path):
			first_incomplete = path
			break

	for leaf in CHEMISTRY_LEAVES:
		var scene_path: String = String(leaf["scene"])
		var completed := SaveGame.is_level_completed(scene_path)
		var unlocked := SaveGame.is_level_unlocked(scene_path, CHEM_ORDER)
		var status := "locked"
		if completed:
			status = "completed"
		elif unlocked and (scene_path == _current_scene or scene_path == first_incomplete):
			status = "current"
		elif unlocked:
			status = "unlocked"

		var holder := Control.new()
		holder.name = "Leaf_" + scene_path.get_file().get_basename()
		holder.size = Vector2(148, 178)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)

		var border_col := Color("#64748b")
		if status == "completed":
			border_col = Color("#4ade80")
		elif status == "current":
			border_col = Color("#78e2bd")
		elif status == "unlocked":
			border_col = Color("#e8a848")

		# Glowing teal lantern = the chemistry level node (grey when locked)
		var lantern := TextureRect.new()
		lantern.texture = LANTERN_LOCKED if status == "locked" else LANTERN_TEAL
		lantern.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lantern.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lantern.position = Vector2(14, -34)
		lantern.size = Vector2(120, 148)
		lantern.visible = false  # the picture's own lanterns are the level nodes
		holder.add_child(lantern)

		# Level preview image inside the lantern glass, semi-transparent, lantern-sized
		var preview_clip := PanelContainer.new()
		preview_clip.position = Vector2(50, 28)
		preview_clip.size = Vector2(48, 48)
		preview_clip.custom_minimum_size = Vector2(48, 48)
		preview_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		preview_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pc_sb := StyleBoxFlat.new()
		pc_sb.bg_color = Color(0, 0, 0, 0)
		pc_sb.set_corner_radius_all(24)
		preview_clip.add_theme_stylebox_override("panel", pc_sb)
		preview_clip.visible = false  # picture lanterns stay clean, no preview overlay
		holder.add_child(preview_clip)
		holder.move_child(preview_clip, 0)
		lantern.modulate = Color(1, 1, 1, 0.82)
		var preview := TextureRect.new()
		preview.texture = leaf["image"]
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.custom_minimum_size = Vector2(48, 48)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.modulate = Color(1, 1, 1, 0.95) if status != "locked" else Color(0.7, 0.72, 0.75, 0.5)
		preview_clip.add_child(preview)

		var badge_txt := ""
		var badge_col := Color("#3ca59d")
		if status == "completed":
			badge_txt = "✓"
			badge_col = Color("#16a34a")
		elif status == "locked":
			badge_txt = "🔒"
			badge_col = Color("#334155")
		elif status == "current":
			badge_txt = "ابدأ" if not (_has_resume and scene_path == _current_scene) else "متابعة"
			badge_col = Color("#0f766e")

		if badge_txt != "":
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var b_sb := StyleBoxFlat.new()
			b_sb.bg_color = badge_col
			b_sb.border_color = Color("#fff5dc")
			b_sb.set_border_width_all(2)
			b_sb.set_corner_radius_all(12)
			b_sb.content_margin_left = 8
			b_sb.content_margin_right = 8
			b_sb.content_margin_top = 1
			b_sb.content_margin_bottom = 1
			badge.add_theme_stylebox_override("panel", b_sb)
			var bl := Label.new()
			bl.text = badge_txt
			bl.add_theme_font_size_override("font_size", 13)
			bl.add_theme_color_override("font_color", Color.WHITE)
			badge.add_child(bl)
			badge.position = Vector2(50, 58) if badge_txt.length() > 2 else Vector2(88, 18)
			holder.add_child(badge)

		var hit_btn := Button.new()
		hit_btn.position = Vector2(18, 0)
		hit_btn.size = Vector2(112, 112)
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit_btn.pressed.connect(_on_leaf_pressed.bind(scene_path, status, String(leaf["title"])))
		holder.add_child(hit_btn)

		var name_pill := PanelContainer.new()
		name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_pill.position = Vector2(-6, float(leaf.get("label_dy", 82)))
		name_pill.custom_minimum_size = Vector2(160, 0)
		var n_sb := _make_pill_style(
			Color(0.08, 0.18, 0.20, 0.88),
			Color("#78e2bd") if status != "locked" else Color(0.45, 0.52, 0.58, 0.65),
			14,
			2
		)
		n_sb.content_margin_left = 8
		n_sb.content_margin_right = 8
		n_sb.content_margin_top = 5
		n_sb.content_margin_bottom = 5
		name_pill.add_theme_stylebox_override("panel", n_sb)
		holder.add_child(name_pill)

		var n_box := VBoxContainer.new()
		n_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n_box.add_theme_constant_override("separation", 1)
		name_pill.add_child(n_box)

		var name_lbl := Label.new()
		name_lbl.text = String(leaf["title"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color("#b8f5e0") if status != "locked" else Color("#cbd5e1"))
		n_box.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = String(leaf["subtitle"])
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		n_box.add_child(sub_lbl)

		_chem_leaf_nodes.append({
			"node": holder,
			"norm_pos": leaf["norm_pos"],
			"status": status,
			"scene": scene_path,
		})


func _build_future_branches() -> void:
	for b in FUTURE_BRANCHES:
		var b_name: String = String(b["name"])
		var btn := Button.new()
		btn.name = "Branch_" + b_name
		btn.text = "%s %s\nقريبًا" % [String(b["icon"]), b_name]
		btn.custom_minimum_size = Vector2(148, 66)
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 16)
		var sb := _make_pill_style(Color(0.11, 0.20, 0.24, 0.78), Color(0.72, 0.80, 0.82, 0.55), 22, 2)
		btn.add_theme_stylebox_override("normal", sb)
		var sb_hi := sb.duplicate()
		sb_hi.bg_color = Color(0.16, 0.28, 0.33, 0.88)
		btn.add_theme_stylebox_override("hover", sb_hi)
		btn.add_theme_stylebox_override("pressed", sb_hi)
		btn.add_theme_color_override("font_color", Color("#dbe7ea"))
		btn.pressed.connect(func():
			_show_toast("فرع %s قريبًا! أكمل مغامرات الفيزياء أولًا." % b_name)
		)
		add_child(btn)
		_branch_pills.append({"node": btn, "norm_pos": b["norm_pos"]})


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
	_toast_label.text_direction = Control.TEXT_DIRECTION_RTL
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
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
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


func _layout_elements() -> void:
	var vp := size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	if _physics_label != null:
		var anchor := physics_branch_anchor * vp
		_physics_label.position = anchor - Vector2(72, 22)
	if _chem_label != null:
		var canchor := chemistry_branch_anchor * vp
		_chem_label.position = canchor - Vector2(72, 22)
	for entry in _leaf_nodes:
		var node: Control = entry["node"]
		var pt := (entry["norm_pos"] as Vector2) * vp
		node.position = pt - Vector2(74, 52)
	for entry in _chem_leaf_nodes:
		var node: Control = entry["node"]
		var pt := (entry["norm_pos"] as Vector2) * vp
		node.position = pt - Vector2(74, 52)
	for b in _branch_pills:
		var btn: Control = b["node"]
		var pt := (b["norm_pos"] as Vector2) * vp
		btn.position = pt - btn.size * 0.5
	if _ali_rect != null:
		var ali_h := vp.y * 0.27
		var ali_w := ali_h * 0.58
		_ali_rect.size = Vector2(ali_w, ali_h)
		_ali_rect.position = Vector2(vp.x * 0.335 - ali_w * 0.5, vp.y * 0.985 - ali_h)
	if _overlay != null:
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
	# Level fruits sway gently like pendulums on their branches
	var sway_idx := 0
	for entry in _leaf_nodes + _chem_leaf_nodes:
		var node: Control = entry["node"]
		node.pivot_offset = Vector2(74, -30)
		node.rotation = sin(_time * 1.3 + float(sway_idx) * 1.7) * 0.022
		sway_idx += 1
	# Ali breeze loop (scarf frames)
	if _ali_rect != null:
		_ali_frame_timer += delta
		if _ali_frame_timer >= 0.42:
			_ali_frame_timer = 0.0
			_ali_frame_idx = (_ali_frame_idx + 1) % ALI_LOOKUP_FRAMES.size()
			_ali_rect.texture = ALI_LOOKUP_FRAMES[_ali_frame_idx]
	if _overlay != null:
		_overlay.queue_redraw()


func _show_toast(msg: String) -> void:
	if _toast_label == null or _toast_panel == null:
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 2.6


func _on_leaf_pressed(scene_path: String, status: String, title: String) -> void:
	if status == "locked":
		_show_toast("أكمل المرحلة السابقة لفتح «%s»." % title)
		return
	var resume := _has_resume and scene_path == _current_scene
	_launch_level(scene_path, resume)


func _on_continue_pressed() -> void:
	var data := SaveGame.load_progress()
	var target := String(data.get("scene_path", LEVEL_ORDER[0])) if not data.is_empty() else LEVEL_ORDER[0]
	_launch_level(target, true)


func _on_new_game_pressed() -> void:
	if _has_resume and _confirm_panel != null:
		_confirm_panel.visible = true
		return
	SaveGame.clear_save()
	_launch_level(LEVEL_ORDER[0], false)


func _launch_level(scene_path: String, resume: bool) -> void:
	if _loading:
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
	for entry in _chem_leaf_nodes:
		out[String(entry["scene"])] = String(entry["status"])
	return out
