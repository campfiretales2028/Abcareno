@tool
class_name FlashbackMentor
extends Node2D

signal flashback_started(law_title: String)
signal flashback_finished

enum State {
	HIDDEN,
	ENTERING,
	SPEAKING,
	HOLDING,
	EXITING,
}

@export_group("Opening Flashback")
@export var opening_law_title: String = ""
@export var opening_formula: String = ""
@export_multiline var opening_arabic_text: String = ""
@export var opening_voice: AudioStream = null
@export var opening_captions: PackedStringArray = PackedStringArray()
@export var opening_caption_times: PackedFloat32Array = PackedFloat32Array()
@export var auto_play_on_start: bool = false
@export var auto_play_delay: float = 0.65

@export_group("Visual & Timing")
@export var mentor_frames: SpriteFrames = preload("res://assets/sprites/mentor_sprite_frames.tres")
@export var head_offset: Vector2 = Vector2(0.0, -148.0)
@export var hold_after_voice_sec: float = 1.25
@export var muted_read_sec: float = 6.8

var sfx: Node = null
var target_player: Node2D = null

var _state: int = State.HIDDEN
var _state_time: float = 0.0
var _anim_time: float = 0.0
var _speak_elapsed: float = 0.0
var _muted_elapsed: float = 0.0
var _delay_timer: float = -1.0

var _current_title: String = ""
var _current_formula: String = ""
var _current_text: String = ""
var _current_voice: AudioStream = null
var _has_recording := false
var _current_captions: PackedStringArray = PackedStringArray()
var _current_caption_times: PackedFloat32Array = PackedFloat32Array()
var _active_caption_idx: int = -1
var _caption_fade_time: float = 1.0
var _current_anim: String = "idle"
var _mouth_env: float = 0.0

var _layer: CanvasLayer = null
var _root: Control = null
var _trail_ctrl: Control = null
var _cloud_panel: PanelContainer = null
var _step_label: Label = null
var _formula_pill: PanelContainer = null
var _formula_label: Label = null
var _title_label: Label = null
var _body_label: Label = null
var _portrait_wrap: PanelContainer = null
var _portrait_rect: TextureRect = null

var _head_screen: Vector2 = Vector2(240.0, 320.0)
var _cloud_center: Vector2 = Vector2(260.0, 180.0)
var _has_positioned: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		queue_redraw()
		return

	_build_ui()
	_set_hidden_immediate()

	if auto_play_on_start and (opening_arabic_text != "" or opening_voice != null):
		_delay_timer = maxf(0.0, auto_play_delay)
		set_process(true)
	else:
		set_process(false)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	# Subtle editor-only marker so designers can locate and select FlashbackMentor easily
	draw_circle(Vector2.ZERO, 16.0, Color(0.98, 0.85, 0.38, 0.30))
	draw_circle(Vector2.ZERO, 9.0, Color(1.0, 0.94, 0.68, 0.85))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(0.82, 0.56, 0.14, 0.9), 2.0, true)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FlashbackCanvas"
	_layer.layer = 4
	add_child(_layer)

	_root = Control.new()
	_root.name = "FlashbackRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	_layer.add_child(_root)

	_trail_ctrl = Control.new()
	_trail_ctrl.name = "ThoughtTrail"
	_trail_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trail_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trail_ctrl.draw.connect(_on_trail_draw)
	_root.add_child(_trail_ctrl)

	_cloud_panel = PanelContainer.new()
	_cloud_panel.name = "ThoughtCloud"
	_cloud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_panel.custom_minimum_size = Vector2(430.0, 128.0)
	_cloud_panel.size = Vector2(442.0, 134.0)

	var cloud_sb := StyleBoxFlat.new()
	cloud_sb.bg_color = Color(1.0, 0.973, 0.902, 0.96)
	cloud_sb.corner_radius_top_left = 26
	cloud_sb.corner_radius_top_right = 26
	cloud_sb.corner_radius_bottom_left = 26
	cloud_sb.corner_radius_bottom_right = 26
	cloud_sb.border_width_left = 3
	cloud_sb.border_width_right = 3
	cloud_sb.border_width_top = 3
	cloud_sb.border_width_bottom = 3
	cloud_sb.border_color = Color("#e3a842")
	cloud_sb.shadow_color = Color(0.18, 0.11, 0.03, 0.30)
	cloud_sb.shadow_size = 12
	cloud_sb.shadow_offset = Vector2(0.0, 5.0)
	cloud_sb.content_margin_left = 15
	cloud_sb.content_margin_right = 14
	cloud_sb.content_margin_top = 12
	cloud_sb.content_margin_bottom = 12
	_cloud_panel.add_theme_stylebox_override("panel", cloud_sb)
	_root.add_child(_cloud_panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	_cloud_panel.add_child(hbox)

	# Left text column (RTL Arabic advice + Arabic physics formula pill)
	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", 5)
	hbox.add_child(text_col)

	var header_row := HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.alignment = BoxContainer.ALIGNMENT_BEGIN if LocaleManager.is_en() else BoxContainer.ALIGNMENT_END
	header_row.add_theme_constant_override("separation", 8)
	text_col.add_child(header_row)

	_step_label = Label.new()
	_step_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_label.text_direction = Control.TEXT_DIRECTION_LTR
	_step_label.add_theme_font_size_override("font_size", 12)
	_step_label.add_theme_color_override("font_color", Color("#9a6a24"))
	_step_label.visible = false
	header_row.add_child(_step_label)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.text_direction = LocaleManager.text_dir()
	_title_label.horizontal_alignment = LocaleManager.text_align_natural()
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.add_theme_color_override("font_color", Color("#8a4b08"))
	header_row.add_child(_title_label)

	_formula_pill = PanelContainer.new()
	_formula_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_formula_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if LocaleManager.is_en() else Control.SIZE_SHRINK_END
	var f_sb := StyleBoxFlat.new()
	f_sb.bg_color = Color("#1f303a")
	f_sb.corner_radius_top_left = 9
	f_sb.corner_radius_top_right = 9
	f_sb.corner_radius_bottom_left = 9
	f_sb.corner_radius_bottom_right = 9
	f_sb.border_width_left = 1
	f_sb.border_width_right = 1
	f_sb.border_width_top = 1
	f_sb.border_width_bottom = 1
	f_sb.border_color = Color("#d89b38")
	f_sb.content_margin_left = 10
	f_sb.content_margin_right = 10
	f_sb.content_margin_top = 2
	f_sb.content_margin_bottom = 2
	_formula_pill.add_theme_stylebox_override("panel", f_sb)
	text_col.add_child(_formula_pill)

	_formula_label = Label.new()
	_formula_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_formula_label.text_direction = LocaleManager.text_dir()
	_formula_label.horizontal_alignment = LocaleManager.text_align_natural()
	_formula_label.add_theme_font_size_override("font_size", 13)
	_formula_label.add_theme_color_override("font_color", Color("#fef08a"))
	_formula_pill.add_child(_formula_label)

	_body_label = Label.new()
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.custom_minimum_size = Vector2(304.0, 0.0)
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.text_direction = LocaleManager.text_dir()
	_body_label.horizontal_alignment = LocaleManager.text_align_natural()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 14)
	_body_label.add_theme_color_override("font_color", Color("#2a1d10"))
	text_col.add_child(_body_label)

	# Right golden cameo portrait medallion (Grandpa Hakim)
	_portrait_wrap = PanelContainer.new()
	_portrait_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_wrap.custom_minimum_size = Vector2(94.0, 94.0)
	_portrait_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var med_sb := StyleBoxFlat.new()
	med_sb.bg_color = Color("#f3dfb4")
	med_sb.corner_radius_top_left = 47
	med_sb.corner_radius_top_right = 47
	med_sb.corner_radius_bottom_left = 47
	med_sb.corner_radius_bottom_right = 47
	med_sb.border_width_left = 3
	med_sb.border_width_right = 3
	med_sb.border_width_top = 3
	med_sb.border_width_bottom = 3
	med_sb.border_color = Color("#d89b38")
	_portrait_wrap.add_theme_stylebox_override("panel", med_sb)
	hbox.add_child(_portrait_wrap)

	_portrait_rect = TextureRect.new()
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_rect.custom_minimum_size = Vector2(88.0, 88.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.pivot_offset = Vector2(44.0, 44.0)
	_portrait_wrap.add_child(_portrait_rect)

	_apply_portrait_anim("idle")


func _apply_portrait_anim(anim_name: String) -> void:
	_current_anim = anim_name
	if _portrait_rect == null or mentor_frames == null:
		return
	var target_anim := anim_name
	if not mentor_frames.has_animation(target_anim) or mentor_frames.get_frame_count(target_anim) <= 0:
		target_anim = "idle"
	if mentor_frames.has_animation(target_anim) and mentor_frames.get_frame_count(target_anim) > 0:
		_portrait_rect.texture = mentor_frames.get_frame_texture(target_anim, 0)


func show_flashback(law_title: String, formula: String, arabic_text: String, voice_stream: AudioStream, captions: PackedStringArray = PackedStringArray(), caption_times: PackedFloat32Array = PackedFloat32Array()) -> void:
	if Engine.is_editor_hint() or _cloud_panel == null:
		return

	_delay_timer = -1.0
	_current_title = law_title
	_current_formula = formula
	_current_text = arabic_text
	_current_voice = voice_stream
	_current_captions = captions
	_current_caption_times = caption_times

	# Swap voice, captions, title, and formula to English when LocaleManager is set to "en"
	var display_title := LocaleManager.tr_text(law_title) if law_title != "" else LocaleManager.tr_pair("ذكرى الجد حكيم", "Grandpa Hakim's Memory")
	var display_formula := LocaleManager.tr_text(formula)
	var display_text := LocaleManager.tr_text(arabic_text)
	var play_voice := voice_stream
	var use_captions := captions
	var use_times := caption_times
	if LocaleManager.is_en():
		var vkey := LocaleManager.get_voice_key(voice_stream)
		if vkey != "":
			play_voice = LocaleManager.get_voice_stream(voice_stream, vkey)
			var en_caps := LocaleManager.get_en_captions(vkey)
			if en_caps.size() > 0:
				use_captions = en_caps
				use_times = LocaleManager.get_en_caption_times(vkey)
				display_text = " ".join(en_caps)

	_has_recording = play_voice != null
	_current_captions = use_captions
	_current_caption_times = use_times
	_active_caption_idx = 0 if use_captions.size() > 0 else -1
	_caption_fade_time = 1.0

	_title_label.text = display_title
	_title_label.text_direction = LocaleManager.text_dir()
	_title_label.horizontal_alignment = LocaleManager.text_align_natural()
	_formula_label.text_direction = LocaleManager.text_dir()
	_formula_label.horizontal_alignment = LocaleManager.text_align_natural()
	_body_label.text_direction = LocaleManager.text_dir()
	_body_label.horizontal_alignment = LocaleManager.text_align_natural()

	if use_captions.size() > 0:
		_body_label.text = use_captions[0]
		if use_captions.size() > 1:
			_step_label.text = "1 / " + str(use_captions.size())
			_step_label.visible = true
		else:
			_step_label.visible = false
	else:
		_body_label.text = display_text
		_step_label.visible = false
	_body_label.modulate = Color.WHITE
	_formula_label.text = display_formula
	_formula_pill.visible = display_formula != ""
	_cloud_panel.reset_size()

	_state = State.ENTERING
	_state_time = 0.0
	_anim_time = 0.0
	_speak_elapsed = 0.0
	_muted_elapsed = 0.0
	_mouth_env = 0.0
	_has_positioned = false
	_update_screen_positions(0.0, true)

	_root.visible = true
	_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_cloud_panel.scale = Vector2(0.25, 0.25)
	_apply_portrait_anim("idle")

	if sfx != null:
		if sfx.has_method("play"):
			sfx.play("flashback_in", -10.5, 1.0)
		if sfx.has_method("play_voice"):
			sfx.play_voice(play_voice, 0.0)

	set_process(true)
	flashback_started.emit(law_title)


func replay_current() -> void:
	if _current_text == "" and _current_captions.is_empty() and _current_voice == null:
		show_flashback(opening_law_title, opening_formula, opening_arabic_text, opening_voice, opening_captions, opening_caption_times)
	else:
		show_flashback(_current_title, _current_formula, _current_text, _current_voice, _current_captions, _current_caption_times)


func toggle_or_replay() -> void:
	if is_showing():
		dismiss()
	else:
		replay_current()


func dismiss() -> void:
	if _state == State.HIDDEN or _state == State.EXITING:
		return
	if sfx != null:
		if sfx.has_method("stop_voice"):
			sfx.stop_voice()
		if sfx.has_method("play"):
			sfx.play("flashback_out", -11.5, 1.0)
	_state = State.EXITING
	_state_time = 0.0


func is_showing() -> bool:
	return _state != State.HIDDEN


func get_current_anim() -> String:
	return _current_anim


func get_active_caption_index() -> int:
	return _active_caption_idx


func get_cloud_screen_rect() -> Rect2:
	if _cloud_panel == null:
		return Rect2()
	return Rect2(_cloud_panel.position, _cloud_panel.size)


func _set_hidden_immediate() -> void:
	_state = State.HIDDEN
	_state_time = 0.0
	if _root != null:
		_root.visible = false


func _compute_target_cloud_center(vp_size: Vector2) -> Vector2:
	var half_w := maxf(220.0, _cloud_panel.size.x * 0.5)
	var half_h := maxf(68.0, _cloud_panel.size.y * 0.5)
	var desired := _head_screen + head_offset
	var min_x := half_w + 18.0
	var max_x := maxf(min_x, vp_size.x - half_w - 18.0)
	# Clear top HUD bar (y <= 88) and bottom touch controls (y >= vp.y - 120)
	var min_y := half_h + 94.0
	var max_y := maxf(min_y, vp_size.y - half_h - 128.0)
	var clamped := Vector2(clampf(desired.x, min_x, max_x), clampf(desired.y, min_y, max_y))

	# If top-clamped right on top of player's head, nudge horizontally beside the head
	if absf(clamped.y - _head_screen.y) < half_h + 26.0:
		var side_dir := 1.0 if _head_screen.x < vp_size.x * 0.52 else -1.0
		clamped.x = clampf(_head_screen.x + side_dir * (half_w + 46.0), min_x, max_x)
	return clamped


func _update_screen_positions(delta: float, snap: bool) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if target_player != null and is_instance_valid(target_player):
		var head_world := target_player.global_position + Vector2(0.0, -48.0)
		_head_screen = vp.get_canvas_transform() * head_world
	else:
		_head_screen = Vector2(vp_size.x * 0.35, vp_size.y * 0.55)

	var target_center := _compute_target_cloud_center(vp_size)
	if snap or not _has_positioned:
		_cloud_center = target_center
		_has_positioned = true
	else:
		var follow_alpha := 1.0 - exp(-11.0 * delta)
		_cloud_center = _cloud_center.lerp(target_center, follow_alpha)

	var panel_size := Vector2(maxf(430.0, _cloud_panel.size.x), maxf(128.0, _cloud_panel.size.y))
	_cloud_panel.pivot_offset = panel_size * 0.5
	var bob_y := sin(_anim_time * 2.4) * 3.5
	var exit_lift := -clampf(_state_time / 0.42, 0.0, 1.0) * 18.0 if _state == State.EXITING else 0.0
	_cloud_panel.position = _cloud_center - panel_size * 0.5 + Vector2(0.0, bob_y + exit_lift)
	if _trail_ctrl != null:
		_trail_ctrl.queue_redraw()


func _on_trail_draw() -> void:
	if _trail_ctrl == null or _cloud_panel == null or _state == State.HIDDEN:
		return

	var enter_t := 1.0
	if _state == State.ENTERING:
		enter_t = clampf(_state_time / 0.38, 0.0, 1.0)

	var cloud_center := _cloud_panel.position + _cloud_panel.size * 0.5
	var p_start := _head_screen + Vector2(6.0, -8.0)
	var p_end := Vector2(
		clampf(_head_screen.x * 0.35 + cloud_center.x * 0.65, _cloud_panel.position.x + 64.0, _cloud_panel.position.x + _cloud_panel.size.x - 64.0),
		_cloud_panel.position.y + _cloud_panel.size.y - 4.0
	)
	var p_mid := (p_start + p_end) * 0.5 + Vector2(-12.0, 6.0)

	# 3 staggered rising thought bubbles linking boy's head to the flashback cloud
	var fracs := [0.22, 0.52, 0.80]
	var radii := [6.5, 10.5, 15.0]
	for i in 3:
		var delay_t := clampf((enter_t - float(i) * 0.14) / 0.55, 0.0, 1.0)
		if delay_t <= 0.01:
			continue
		var u := float(fracs[i])
		var pos := p_start.lerp(p_mid, u).lerp(p_mid.lerp(p_end, u), u)
		pos.y += sin(_anim_time * 2.8 + float(i) * 1.1) * 2.2
		var r := float(radii[i]) * (0.4 + 0.6 * delay_t)
		_trail_ctrl.draw_circle(pos + Vector2(0.0, 2.5), r + 1.5, Color(0.18, 0.11, 0.03, 0.18))
		_trail_ctrl.draw_circle(pos, r, Color(1.0, 0.973, 0.902, 0.94))
		_trail_ctrl.draw_arc(pos, r, 0.0, TAU, 20, Color("#e3a842"), 2.2, true)

	# Subtle warm golden aura + orbiting memory dust motes around the cloud
	var halo_center := cloud_center
	_trail_ctrl.draw_circle(halo_center, 92.0, Color(1.0, 0.86, 0.42, 0.07))
	for m in 4:
		var ang := _anim_time * 0.85 + float(m) * (TAU * 0.25)
		var mp := Vector2(
			cloud_center.x + cos(ang) * (_cloud_panel.size.x * 0.52),
			cloud_center.y + sin(ang * 1.3) * (_cloud_panel.size.y * 0.56)
		)
		var mote_a := 0.40 + 0.30 * sin(_anim_time * 3.1 + float(m))
		_trail_ctrl.draw_circle(mp, 2.8, Color(1.0, 0.92, 0.58, mote_a))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _delay_timer >= 0.0:
		_delay_timer -= delta
		if _delay_timer <= 0.0:
			_delay_timer = -1.0
			show_flashback(opening_law_title, opening_formula, opening_arabic_text, opening_voice, opening_captions, opening_caption_times)
		return

	if _state == State.HIDDEN:
		set_process(false)
		return

	_anim_time += delta
	_state_time += delta
	_update_screen_positions(delta, false)

	match _state:
		State.ENTERING:
			var t := clampf(_state_time / 0.38, 0.0, 1.0)
			# Soft back-ease overshoot (1.04 peak)
			var c1 := 1.70158
			var s := 1.0 + (c1 + 1.0) * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)
			var sc := lerpf(0.25, 1.0, clampf(s, 0.0, 1.06))
			_cloud_panel.scale = Vector2(sc, sc)
			_root.modulate = Color(1.0, 1.0, 1.0, clampf(t * 1.4, 0.0, 1.0))
			if t >= 1.0:
				_cloud_panel.scale = Vector2.ONE
				_root.modulate = Color.WHITE
				_state = State.SPEAKING
				_state_time = 0.0

		State.SPEAKING:
			_speak_elapsed += delta
			var voice_active := sfx != null and sfx.has_method("is_voice_playing") and bool(sfx.is_voice_playing())
			var peak := 0.0
			if voice_active and sfx.has_method("get_voice_peak_linear"):
				peak = float(sfx.get_voice_peak_linear())

			var speech_drive := peak
			# Fallback syllable cadence when audio output peak reads zero (e.g. muted or Dummy driver)
			if speech_drive <= 0.002 and (voice_active or sfx == null or bool(sfx.get("muted")) or _current_voice == null):
				speech_drive = maxf(0.0, 0.14 + 0.16 * sin(_anim_time * 13.5) * cos(_anim_time * 4.3))

			var env_rate := 24.0 if speech_drive > _mouth_env else 13.0
			_mouth_env = lerpf(_mouth_env, speech_drive, minf(1.0, delta * env_rate))

			var target_anim := "idle"
			if _mouth_env >= 0.12:
				target_anim = "talk_open"
			elif _mouth_env >= 0.032:
				target_anim = "talk_mid"
			if target_anim != _current_anim:
				_apply_portrait_anim(target_anim)

			# Subtle breathing & emphasis head tilt inside medallion
			if _portrait_rect != null:
				var breath := 1.0 + sin(_anim_time * 3.0) * 0.015
				_portrait_rect.scale = Vector2(breath, breath)
				var tilt := 0.035 * sin(_anim_time * 6.5) if target_anim == "talk_open" else 0.012 * sin(_anim_time * 2.2)
				_portrait_rect.rotation = tilt

			var is_muted_or_no_stream := not _has_recording or (sfx != null and bool(sfx.get("muted")))
			var effective_muted_sec := muted_read_sec
			if _current_caption_times.size() > 0:
				effective_muted_sec = maxf(muted_read_sec, float(_current_caption_times[_current_caption_times.size() - 1]) + 4.5)
			elif _current_captions.size() > 1:
				effective_muted_sec = maxf(muted_read_sec, float(_current_captions.size()) * 4.2)

			if _current_captions.size() > 1:
				var t_pos := _muted_elapsed
				if not is_muted_or_no_stream and voice_active:
					var play_pos := -1.0
					if sfx != null and sfx.has_method("get_voice_playback_position"):
						play_pos = float(sfx.get_voice_playback_position())
					t_pos = play_pos if play_pos >= 0.0 else _speak_elapsed

				var target_idx := 0
				if _current_caption_times.size() > 0:
					var lim := mini(_current_captions.size(), _current_caption_times.size())
					for i in lim:
						if t_pos >= float(_current_caption_times[i]):
							target_idx = i
				else:
					var seg := effective_muted_sec / float(_current_captions.size())
					target_idx = clampi(int(floor(t_pos / maxf(0.5, seg))), 0, _current_captions.size() - 1)

				if target_idx != _active_caption_idx:
					_active_caption_idx = target_idx
					_body_label.text = _current_captions[target_idx]
					_step_label.text = str(target_idx + 1) + " / " + str(_current_captions.size())
					_cloud_panel.reset_size()
					_caption_fade_time = 0.0

			if _caption_fade_time < 0.22:
				_caption_fade_time += delta
				_body_label.modulate.a = clampf(_caption_fade_time / 0.22, 0.25, 1.0)
			else:
				_body_label.modulate.a = 1.0

			if is_muted_or_no_stream:
				_muted_elapsed += delta
				if _muted_elapsed >= effective_muted_sec:
					_state = State.HOLDING
					_state_time = 0.0
					_apply_portrait_anim("smile_nod")
			elif _speak_elapsed > 0.35 and not voice_active:
				_state = State.HOLDING
				_state_time = 0.0
				_apply_portrait_anim("smile_nod")

		State.HOLDING:
			if _portrait_rect != null:
				var breath_h := 1.0 + sin(_anim_time * 2.6) * 0.012
				_portrait_rect.scale = Vector2(breath_h, breath_h)
				_portrait_rect.rotation = lerpf(_portrait_rect.rotation, 0.0, minf(1.0, delta * 8.0))
			if _state_time >= hold_after_voice_sec:
				if sfx != null and sfx.has_method("play"):
					sfx.play("flashback_out", -12.0, 1.0)
				_state = State.EXITING
				_state_time = 0.0

		State.EXITING:
			var et := clampf(_state_time / 0.42, 0.0, 1.0)
			_root.modulate = Color(1.0, 1.0, 1.0, 1.0 - et)
			_cloud_panel.scale = Vector2.ONE * lerpf(1.0, 0.90, et)
			if et >= 1.0:
				_set_hidden_immediate()
				flashback_finished.emit()
				set_process(false)
