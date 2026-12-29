extends Node2D

@export var level_title: String = "الفيزياء • وادي الروافع"
@export var level_hint: String = "زُق الصندوق على طرف الجذع عشان الطرف التاني يرفعك."
@export var next_level_scene: String = ""
@export var standalone_practice := false
@export var world_height: float = 780.0
# Indoor levels (the workshop) turn the foreground grass silhouettes off.
@export var foreground_grass := true

const ForegroundScript = preload("res://scripts/foreground_fx.gd")

@onready var sfx: Node = $SfxManager
@onready var camera: Camera2D = $Camera2D
@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var portal: Area2D = $ExitPortal
@onready var mentor: Node = get_node_or_null("FlashbackMentor")

@export var auto_explain_law := true
var _lesson_x: float
var _lesson_pending := false
var _mute_btn: Button
var _hint_label: Label
@export var teach_gestures := false
var _move_tip: PanelContainer
var _win_panel: PanelContainer
var _retry_panel: PanelContainer
var _next_button: Button
var _loading := false
var _level_won: bool = false
var _has_checkpoint: bool = false
var _checkpoint_pos: Vector2 = Vector2.ZERO
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0
var _progress_bar: ProgressBar
var _start_x: float = 0.0
var _guide_arrow: Control
var _guide_time: float = 0.0


func _report_play(stage: String) -> void:
	if OS.has_feature("studio") and OS.has_feature("web"):
		var event := {"level": scene_file_path.get_file().get_basename(), "stage": stage}
		JavaScriptBridge.eval("window.studioSave?.report?.(" + JSON.stringify(event) + ")", true)


func _ready() -> void:
	_report_play("entered")
	_wire_scene_nodes(self)
	player.died.connect(_on_player_died)
	portal.player_reached.connect(_on_level_complete)
	if mentor != null:
		if "target_player" in mentor:
			mentor.target_player = player
		if "sfx" in mentor:
			mentor.sfx = sfx
	_build_foreground_layer()
	hud.layer = 5
	_build_hud()
	_apply_or_record_save()
	if auto_explain_law and mentor != null and not _has_checkpoint:
		_lesson_x = player.global_position.x + 64.0
		_lesson_pending = true
		mentor.flashback_started.connect(_on_lesson_started, CONNECT_ONE_SHOT)


func _apply_or_record_save() -> void:
	var resuming := SaveGame.pending_continue
	SaveGame.pending_continue = false
	if standalone_practice:
		return
	if resuming:
		var data := SaveGame.load_progress()
		if not data.is_empty() and String(data.get("scene_path", "")) == scene_file_path and bool(data.get("has_checkpoint", false)):
			var cp_pos: Vector2 = data["checkpoint_pos"]
			_has_checkpoint = true
			_checkpoint_pos = cp_pos
			if player != null and is_instance_valid(player):
				player.global_position = cp_pos
				player.velocity = Vector2.ZERO
			if camera != null and camera.has_method("snap_to_target"):
				camera.call("snap_to_target")
			if auto_explain_law:
				_lesson_pending = false
			return
	if scene_file_path != "":
		var cur_save := SaveGame.load_progress()
		var keep_cp: bool = (not cur_save.is_empty()) and String(cur_save.get("scene_path", "")) == scene_file_path and bool(cur_save.get("has_checkpoint", false))
		if keep_cp:
			return
		SaveGame.save_progress(scene_file_path, Vector2.ZERO, false, level_title)


func _on_lesson_started(_title: String) -> void:
	# Asking Grandpa early also counts as hearing the lesson.
	_lesson_pending = false


func _build_foreground_layer() -> void:
	var fg_layer := CanvasLayer.new()
	fg_layer.layer = 1
	add_child(fg_layer)
	var fg_node = ForegroundScript.new()
	fg_node.grass_enabled = foreground_grass
	fg_layer.add_child(fg_node)


func _wire_scene_nodes(node: Node) -> void:
	if node != self and "sfx" in node:
		node.sfx = sfx
	if node.has_signal("shattered"):
		node.shattered.connect(_on_barricade_shattered)
	if node.has_signal("activated"):
		node.activated.connect(_on_checkpoint_activated)
	if node.has_signal("flashback_triggered"):
		node.flashback_triggered.connect(_on_checkpoint_flashback)
	for child in node.get_children():
		_wire_scene_nodes(child)


func _make_touch_button(text: String, min_size: Vector2, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 18
	sb.corner_radius_bottom_right = 18
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.30)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_pressed := sb.duplicate()
	sb_pressed.bg_color = bg_color.lightened(0.2)
	btn.add_theme_stylebox_override("pressed", sb_pressed)
	btn.add_theme_stylebox_override("hover", sb_pressed)
	return btn


func _build_hud() -> void:
	_start_x = player.global_position.x
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = 100
	_progress_bar.value = 0
	_progress_bar.custom_minimum_size = Vector2(360,14)
	_progress_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_progress_bar.position = Vector2(-180,-34)
	_progress_bar.show_percentage = false
	hud.add_child(_progress_bar)
	var root := preload("res://scripts/mobile_hud.gd").new()
	root.name = "MobileHUD"
	root.player = player
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	# Top-left title & hint inside a readable nature-friendly pill
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(18, 12)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.08, 0.14, 0.20, 0.72)
	top_sb.corner_radius_top_left = 14
	top_sb.corner_radius_top_right = 14
	top_sb.corner_radius_bottom_left = 14
	top_sb.corner_radius_bottom_right = 14
	top_sb.content_margin_left = 14
	top_sb.content_margin_right = 14
	top_sb.content_margin_top = 8
	top_sb.content_margin_bottom = 8
	top_panel.add_theme_stylebox_override("panel", top_sb)
	root.add_child(top_panel)

	var top_box := VBoxContainer.new()
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_child(top_box)

	var title_lbl := Label.new()
	title_lbl.text = LocaleManager.tr_text(level_title)
	title_lbl.text_direction = LocaleManager.text_dir()
	title_lbl.horizontal_alignment = LocaleManager.text_align_natural()
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	top_box.add_child(title_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = LocaleManager.tr_text(level_hint)
	hint_lbl.text_direction = LocaleManager.text_dir()
	hint_lbl.horizontal_alignment = LocaleManager.text_align_natural()
	hint_lbl.add_theme_font_size_override("font_size", 15)
	hint_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	top_box.add_child(hint_lbl)
	_hint_label = hint_lbl
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_panel.anchor_right = 1.0
	top_panel.offset_right = -474
	title_lbl.add_theme_font_size_override("font_size",24)
	hint_lbl.add_theme_font_size_override("font_size",19)

	# Top-right utility buttons (Tree Hub, Mentor Hint, Restart & Mute)
	var util_box := HBoxContainer.new()
	util_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	util_box.offset_left = -456
	util_box.offset_top = 14
	util_box.offset_right = -18
	util_box.offset_bottom = 80
	util_box.alignment = BoxContainer.ALIGNMENT_END
	util_box.add_theme_constant_override("separation", 10)
	root.add_child(util_box)

	var btn_tree := _make_touch_button(LocaleManager.tr_pair("الشجرة", "Tree"), Vector2(106, 46), Color(0.14, 0.36, 0.28, 0.86))
	btn_tree.pressed.connect(func(): _load_level("res://scenes/tree_of_knowledge.tscn"))
	util_box.add_child(btn_tree)

	if mentor != null:
		var btn_mentor := _make_touch_button(LocaleManager.tr_pair("الجد", "Hint"), Vector2(96, 46), Color(0.55, 0.36, 0.10, 0.86))
		btn_mentor.pressed.connect(func():
			if mentor != null and mentor.has_method("toggle_or_replay"):
				_report_play("hint")
				mentor.toggle_or_replay()
		)
		util_box.add_child(btn_mentor)

	var btn_restart := _make_touch_button(LocaleManager.tr_pair("إعادة", "Retry"), Vector2(104, 46), Color(0.12, 0.16, 0.24, 0.78))
	btn_restart.pressed.connect(_restart_scene)
	util_box.add_child(btn_restart)

	_mute_btn = _make_touch_button(LocaleManager.tr_pair("صوت", "SFX"), Vector2(72, 46), Color(0.12, 0.16, 0.24, 0.78))
	_mute_btn.pressed.connect(func():
		sfx.set_muted(not sfx.muted)
		_mute_btn.text = LocaleManager.tr_pair("صامت", "MUTE") if sfx.muted else LocaleManager.tr_pair("صوت", "SFX")
	)
	util_box.add_child(_mute_btn)

	root.button_zones.append(util_box)
	# Touch-gesture tutorial popup removed (mobile now uses on-screen D-pad & Jump buttons).
	_guide_arrow = Control.new()
	_guide_arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guide_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_arrow.draw.connect(_draw_guide_arrow)
	root.add_child(_guide_arrow)
	# Win Overlay
	_win_panel = PanelContainer.new()
	_win_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_win_panel.offset_left = -215
	_win_panel.offset_top = 24
	_win_panel.offset_right = 215
	_win_panel.offset_bottom = 224
	_win_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_win_panel.visible = false
	var win_sb := StyleBoxFlat.new()
	win_sb.bg_color = Color(0.10, 0.14, 0.22, 0.95)
	win_sb.corner_radius_top_left = 20
	win_sb.corner_radius_top_right = 20
	win_sb.corner_radius_bottom_left = 20
	win_sb.corner_radius_bottom_right = 20
	win_sb.border_color = Color("#fef08a")
	win_sb.border_width_left = 2
	win_sb.border_width_right = 2
	win_sb.border_width_top = 2
	win_sb.border_width_bottom = 2
	_win_panel.add_theme_stylebox_override("panel", win_sb)
	root.add_child(_win_panel)

	var win_vbox := VBoxContainer.new()
	win_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	win_vbox.add_theme_constant_override("separation", 14)
	_win_panel.add_child(win_vbox)

	var has_next := next_level_scene != ""
	var win_lbl := Label.new()
	win_lbl.text = LocaleManager.tr_pair("أحسنت يا علي! أكملت المرحلة!", "Well done, Ali! Level Complete!") if (has_next or standalone_practice) else LocaleManager.tr_pair("مبروك يا علي! أنهيت جميع المراحل!", "Congrats, Ali! All Levels Complete!")
	win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_lbl.add_theme_font_size_override("font_size", 24)
	win_vbox.add_child(win_lbl)

	var next_text := LocaleManager.tr_pair("المرحلة التالية", "Next Level") if has_next else LocaleManager.tr_pair("العب من البداية", "Play Again")
	if standalone_practice:
		next_text = LocaleManager.tr_pair("أعد التجربة", "Replay")
	var next_btn := _make_touch_button(next_text, Vector2(220, 52), Color("#f4a261"))
	next_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_next_button = next_btn
	next_btn.pressed.connect(_continue_level)
	win_vbox.add_child(next_btn)

	var tree_win_btn := _make_touch_button(LocaleManager.tr_pair("شجرة المعرفة", "Tree of Knowledge"), Vector2(220, 44), Color(0.14, 0.36, 0.28, 0.90))
	tree_win_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tree_win_btn.pressed.connect(func():
		get_tree().paused = false
		_load_level("res://scenes/tree_of_knowledge.tscn")
	)
	win_vbox.add_child(tree_win_btn)

	# Manual Retry Overlay (shown instead of auto-restarting on failure/death)
	_retry_panel = PanelContainer.new()
	_retry_panel.set_anchors_preset(Control.PRESET_CENTER)
	_retry_panel.offset_left = -190
	_retry_panel.offset_top = -62
	_retry_panel.offset_right = 190
	_retry_panel.offset_bottom = 62
	_retry_panel.visible = false
	_retry_panel.add_theme_stylebox_override("panel", win_sb.duplicate())
	root.add_child(_retry_panel)

	var retry_vbox := VBoxContainer.new()
	retry_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	retry_vbox.add_theme_constant_override("separation", 10)
	_retry_panel.add_child(retry_vbox)

	var retry_lbl := Label.new()
	retry_lbl.text = LocaleManager.tr_pair("لم تنجح المحاولة • أعد من جديد", "Attempt failed • Try again")
	retry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	retry_lbl.add_theme_font_size_override("font_size", 20)
	retry_vbox.add_child(retry_lbl)

	var retry_btn := _make_touch_button(LocaleManager.tr_pair("إعادة", "Retry"), Vector2(160, 48), Color("#f4a261"))
	retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry_btn.pressed.connect(_restart_scene)
	retry_vbox.add_child(retry_btn)


func _restart_scene() -> void:
	if _level_won or _loading:
		return
	_report_play("retry")
	if _retry_panel != null:
		_retry_panel.visible = false
	for child in get_children():
		if child.has_method("retry_river") and child.retry_river():
			return
		if child.has_method("retry_quarry") and child.retry_quarry():
			return
	_load_level(scene_file_path)


func _continue_level() -> void:
	if _level_won and not _loading and _win_panel.visible:
		if standalone_practice:
			_load_level(scene_file_path)
		elif next_level_scene != "":
			if next_level_scene in TreeOfKnowledge.LEVEL_ORDER:
				SaveGame.save_progress(next_level_scene, Vector2.ZERO, false, "")
			_load_level(next_level_scene)
		else:
			_load_level(TreeOfKnowledge.LEVEL_ORDER[0])


func _load_level(path: String) -> void:
	_loading = true
	_next_button.disabled = true
	var overlay := preload("res://scripts/level_loader.gd").new()
	get_tree().root.add_child(overlay)
	overlay.failed.connect(_load_failed)
	overlay.start(path)


func _load_failed() -> void:
	_loading = false
	_next_button.disabled = false
	get_tree().paused = _level_won


func _exit_tree() -> void:
	if _level_won and not _loading:
		get_tree().paused = false


func _on_barricade_shattered(_pos: Vector2) -> void:
	if camera != null and camera.has_method("add_shake"):
		camera.call("add_shake", 9.0, 0.24)
	else:
		_shake_timer = 0.22
		_shake_strength = 9.0


func _on_checkpoint_activated(spawn_pos: Vector2, hint_text: String) -> void:
	_has_checkpoint = true
	_checkpoint_pos = spawn_pos
	if scene_file_path != "":
		SaveGame.save_progress(scene_file_path, spawn_pos, true, level_title)
	if hint_text != "" and _hint_label != null:
		_hint_label.text = LocaleManager.tr_text(hint_text)


func _on_checkpoint_flashback(law_title: String, formula: String, arabic_text: String, voice_stream: AudioStream, captions: PackedStringArray = PackedStringArray(), caption_times: PackedFloat32Array = PackedFloat32Array()) -> void:
	if mentor != null and mentor.has_method("show_flashback"):
		mentor.show_flashback(law_title, formula, arabic_text, voice_stream, captions, caption_times)


func _show_retry_prompt() -> void:
	if _retry_panel == null or not _retry_panel.visible:
		_report_play("failed")
	if _hint_label != null:
		_hint_label.text = LocaleManager.tr_pair("اضغط «إعادة» للمحاولة من جديد", "Press \"Retry\" to try again")
	if _retry_panel != null:
		_retry_panel.visible = true


func _on_player_died() -> void:
	await get_tree().create_timer(0.55).timeout
	if _level_won or _loading or not player.is_dead:
		return
	if player.drowned:
		_show_retry_prompt()
	elif _has_checkpoint and player != null and is_instance_valid(player):
		player.is_dead = false
		player.in_water = false
		player.global_position = _checkpoint_pos
		player.velocity = Vector2.ZERO
		if "climb_state" in player:
			player.climb_state = player.ClimbState.NONE
		if camera != null and camera.has_method("snap_to_target"):
			camera.call("snap_to_target")
	else:
		_show_retry_prompt()


func _on_level_complete() -> void:
	if _level_won or _loading or player.is_dead:
		return
	if scene_file_path != "":
		SaveGame.mark_level_completed(scene_file_path)
	if mentor != null:
		mentor.dismiss()
		mentor._set_hidden_immediate()
	_level_won = true
	_lesson_pending = false
	for control in _win_panel.get_parent().get_children():
		if control != _win_panel:
			control.hide()
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	player.velocity = Vector2.ZERO
	for action in ["left","right","up","down","crouch","jump_held"]:
		player.set("touch_" + action, false)
	get_tree().paused = true
	var celebration := preload("res://scripts/victory.gd").new()
	player.add_child(celebration)
	await celebration.play(player.prepare_victory_sprite())
	_win_panel.modulate.a = 0.0
	_win_panel.visible = true
	_win_panel.create_tween().tween_property(_win_panel,"modulate:a",1.0,0.22)
	_next_button.focus_mode = Control.FOCUS_ALL
	_next_button.grab_focus()


func _process(delta: float) -> void:
	_guide_time += delta
	if _guide_arrow != null and is_instance_valid(_guide_arrow):
		_guide_arrow.queue_redraw()


func _draw_guide_arrow() -> void:
	if _guide_arrow == null or _level_won or _loading or portal == null or player == null:
		return
	if not is_instance_valid(portal) or not is_instance_valid(player):
		return
	var dist_world := player.global_position.distance_to(portal.global_position)
	if dist_world < 110.0:
		return
	var alpha := clampf((dist_world - 110.0) / 140.0, 0.0, 1.0)
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var target_screen := get_viewport().get_canvas_transform() * portal.global_position
	var bob := sin(_guide_time * 4.5) * 6.0
	var gold := Color(1.0, 0.85, 0.42, alpha)
	var ink := Color(0.05, 0.13, 0.19, 0.84 * alpha)
	var glow := Color(1.0, 0.82, 0.35, 0.24 * alpha)

	var on_screen := target_screen.x >= 64.0 and target_screen.x <= vp.x - 64.0 and target_screen.y >= 110.0 and target_screen.y <= vp.y - 120.0
	var pos: Vector2
	var dir: Vector2
	if on_screen:
		dir = Vector2.DOWN
		pos = target_screen + Vector2(0.0, -78.0 + bob)
	else:
		var center := vp * 0.5
		var vec := target_screen - center
		if vec.length_squared() < 1.0:
			vec = Vector2.RIGHT
		dir = vec.normalized()
		var min_x := 56.0
		var max_x := vp.x - 56.0
		var min_y := 108.0
		var max_y := vp.y - 135.0
		var tx := INF
		var ty := INF
		if absf(dir.x) > 0.001:
			tx = ((max_x if dir.x > 0.0 else min_x) - center.x) / dir.x
		if absf(dir.y) > 0.001:
			ty = ((max_y if dir.y > 0.0 else min_y) - center.y) / dir.y
		var edge_dist := minf(tx, ty)
		pos = center + dir * maxf(0.0, edge_dist) + dir * (bob * 0.6)

	var side := dir.orthogonal()
	_guide_arrow.draw_circle(pos, 26.0, glow)
	_guide_arrow.draw_circle(pos, 21.0, ink)
	_guide_arrow.draw_arc(pos, 21.0, 0.0, TAU, 32, gold, 2.5, true)
	var tip := pos + dir * 12.0
	var tail := pos - dir * 8.0
	_guide_arrow.draw_colored_polygon(PackedVector2Array([tip, tail + side * 11.0, tail - side * 11.0]), gold)


func _physics_process(delta: float) -> void:
	if _progress_bar and portal and player:
		var span := maxf(portal.global_position.x - _start_x, 1.0)
		_progress_bar.value = clampf((player.global_position.x - _start_x) / span * 100.0, 0.0, 100.0)
	if _level_won or _loading:
		return
	if _move_tip != null and _move_tip.visible:
		_move_tip.practice(player, delta)
	if Input.is_action_just_pressed("restart"):
		_restart_scene()
	if Input.is_action_just_pressed("flashback_hint") and mentor != null and mentor.has_method("toggle_or_replay"):
		mentor.toggle_or_replay()
	elif _lesson_pending and (_move_tip == null or (not _move_tip.visible and player.is_on_floor())) and not _level_won and not player.is_dead and player.global_position.x >= _lesson_x:
		mentor.replay_current()

	if player != null and is_instance_valid(player):
		if camera != null and not camera.has_method("snap_to_target"):
			var cam_target := player.global_position
			if _shake_timer > 0.0:
				_shake_timer = maxf(0.0, _shake_timer - delta)
				cam_target += Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
			camera.position = cam_target

		if player.global_position.y > world_height + 120.0:
			player.kill()
