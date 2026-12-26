extends Node2D

## Standalone cinematic Arabic "Coming Soon" promotional teaser for Abqareno.
## Render with Godot Movie Maker:
##   Godot_v4.8-stable_win64.exe --path godot_abqareno --write-movie promo.avi --fixed-fps 30 res://scenes/promo_teaser.tscn

const DURATION := 22.0
const VIEW_W := 1280.0
const VIEW_H := 720.0

var _elapsed := 0.0
var _fired_cues: Dictionary = {}

var _root_ctrl: Control
var _shots: Array[Control] = []
var _fade_rect: ColorRect
var _motes: Array[Dictionary] = []
var _mote_layer: Node2D

var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

# References for animated elements
var _shot1_bg: TextureRect
var _shot1_kid: TextureRect
var _shot2_bg: TextureRect
var _shot2_kid: TextureRect
var _shot2_props: Node2D
var _shot3_bg: TextureRect
var _shot3_kid: TextureRect
var _shot4_bg: TextureRect
var _shot4_portal: TextureRect
var _shot5_portal: TextureRect
var _shot5_title_box: Control
var _shot5_badge: PanelContainer
var _shot5_glow: ColorRect

var _sfx_bird: AudioStream = preload("res://assets/sfx/bird_chirp_1.wav")
var _sfx_ignite: AudioStream = preload("res://assets/sfx/checkpoint_ignite.wav")
var _sfx_shatter: AudioStream = preload("res://assets/sfx/shatter.wav")
var _sfx_splash: AudioStream = preload("res://assets/sfx/splash_1.wav")
var _sfx_win: AudioStream = preload("res://assets/sfx/win_chime.wav")
var _sfx_flash: AudioStream = preload("res://assets/sfx/flashback_in.wav")


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.03, 0.04, 0.06, 1.0))

	_root_ctrl = Control.new()
	_root_ctrl.size = Vector2(VIEW_W, VIEW_H)
	add_child(_root_ctrl)

	_build_shot_1()
	_build_shot_2()
	_build_shot_3()
	_build_shot_4()
	_build_shot_5()

	_build_motes()
	_build_letterbox_and_fade()
	_setup_audio()
	_update_visuals(0.0)


func _make_bg(tex_path: String, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(tex_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.size = Vector2(VIEW_W, VIEW_H)
	tr.pivot_offset = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	tr.modulate = tint
	return tr


func _make_scrim(alpha_bottom: float = 0.65, alpha_top: float = 0.35) -> ColorRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(0.02, 0.03, 0.05, alpha_top),
		Color(0.02, 0.03, 0.05, 0.08),
		Color(0.02, 0.03, 0.05, alpha_bottom),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(VIEW_W, VIEW_H)
	var wrapper := ColorRect.new()
	wrapper.color = Color(0, 0, 0, 0)
	wrapper.size = Vector2(VIEW_W, VIEW_H)
	wrapper.add_child(tr)
	return wrapper


func _make_arabic_label(
	txt: String,
	font_size: int,
	color: Color,
	pos_y: float,
	outline_size: int = 8,
	outline_color: Color = Color(0.02, 0.03, 0.05, 0.85)
) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.position = Vector2(80.0, pos_y)
	lbl.size = Vector2(VIEW_W - 160.0, 120.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text_direction = Control.TEXT_DIRECTION_LTR
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", outline_color)
	lbl.add_theme_constant_override("outline_size", outline_size)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	lbl.add_theme_constant_override("shadow_offset_y", 5)
	return lbl


func _make_sprite(tex_path: String, target_size: Vector2, pos: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(tex_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = target_size
	tr.position = pos
	tr.pivot_offset = target_size * 0.5
	return tr


func _new_shot() -> Control:
	var c := Control.new()
	c.size = Vector2(VIEW_W, VIEW_H)
	c.modulate.a = 0.0
	_root_ctrl.add_child(c)
	_shots.append(c)
	return c


func _build_shot_1() -> void:
	var s := _new_shot()
	_shot1_bg = _make_bg("res://assets/bg_meadow.jpg", Color(1.02, 0.98, 0.9))
	s.add_child(_shot1_bg)
	s.add_child(_make_scrim(0.72, 0.3))

	_shot1_kid = _make_sprite("res://assets/kid_idle.png", Vector2(220, 260), Vector2(530, 315))
	s.add_child(_shot1_kid)

	var line := _make_arabic_label(
		"In a world ruled by the laws of physics...",
		50,
		Color(1.0, 0.95, 0.84),
		515.0,
		9
	)
	s.add_child(line)


func _build_shot_2() -> void:
	var s := _new_shot()
	_shot2_bg = _make_bg("res://assets/bg_meadow.jpg", Color(0.95, 1.0, 0.96))
	s.add_child(_shot2_bg)
	s.add_child(_make_scrim(0.75, 0.25))

	_shot2_props = Node2D.new()
	s.add_child(_shot2_props)

	var crate := _make_sprite("res://assets/crate_wood.png", Vector2(140, 140), Vector2(360, 360))
	var boulder := _make_sprite("res://assets/boulder.png", Vector2(150, 150), Vector2(780, 355))
	var weight := _make_sprite("res://assets/weight_iron.png", Vector2(115, 115), Vector2(600, 385))
	_shot2_props.add_child(crate)
	_shot2_props.add_child(boulder)
	_shot2_props.add_child(weight)

	_shot2_kid = _make_sprite("res://assets/kid_run.png", Vector2(200, 230), Vector2(220, 300))
	s.add_child(_shot2_kid)

	s.add_child(_make_arabic_label("Levers  •  Balance  •  Torque", 54, Color(1.0, 0.88, 0.56), 115.0, 10))
	s.add_child(_make_arabic_label("Think, experiment, and discover the solution", 34, Color(0.95, 0.96, 0.98), 535.0, 7))


func _build_shot_3() -> void:
	var s := _new_shot()
	_shot3_bg = _make_bg("res://assets/bg_sunset.jpg", Color(1.08, 0.94, 0.86))
	s.add_child(_shot3_bg)
	s.add_child(_make_scrim(0.74, 0.28))

	_shot3_kid = _make_sprite("res://assets/kid_jump.png", Vector2(240, 260), Vector2(520, 230))
	s.add_child(_shot3_kid)

	s.add_child(_make_arabic_label("Momentum  •  Motion  •  Impact", 54, Color(1.0, 0.82, 0.48), 115.0, 10))
	s.add_child(_make_arabic_label("Every step makes a difference", 34, Color(1.0, 0.95, 0.88), 535.0, 7))


func _build_shot_4() -> void:
	var s := _new_shot()
	_shot4_bg = _make_bg("res://assets/bg_river.jpg", Color(0.86, 0.98, 1.05))
	s.add_child(_shot4_bg)
	s.add_child(_make_scrim(0.74, 0.28))

	_shot4_portal = _make_sprite("res://assets/portal_arch.png", Vector2(290, 320), Vector2(495, 220))
	_shot4_portal.modulate = Color(1.0, 0.95, 0.82, 0.92)
	s.add_child(_shot4_portal)

	s.add_child(_make_arabic_label("Buoyancy  •  Puzzles  •  Adventure", 54, Color(0.72, 0.95, 1.0), 115.0, 10))
	s.add_child(_make_arabic_label("An exciting journey awaits", 34, Color(0.92, 0.97, 1.0), 535.0, 7))


func _build_shot_5() -> void:
	var s := _new_shot()
	var bg := _make_bg("res://assets/bg_river.jpg", Color(0.26, 0.34, 0.46))
	s.add_child(bg)

	_shot5_glow = ColorRect.new()
	_shot5_glow.color = Color(1.0, 0.72, 0.26, 0.16)
	_shot5_glow.size = Vector2(VIEW_W, VIEW_H)
	s.add_child(_shot5_glow)
	s.add_child(_make_scrim(0.82, 0.55))

	_shot5_portal = _make_sprite("res://assets/portal_arch.png", Vector2(440, 480), Vector2(420, 120))
	_shot5_portal.modulate = Color(1.0, 0.88, 0.62, 0.26)
	s.add_child(_shot5_portal)

	_shot5_title_box = Control.new()
	_shot5_title_box.size = Vector2(VIEW_W, VIEW_H)
	_shot5_title_box.pivot_offset = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	s.add_child(_shot5_title_box)

	var title := _make_arabic_label(
		"Abqareno",
		122,
		Color(1.0, 0.91, 0.60),
		160.0,
		14,
		Color(0.14, 0.08, 0.02, 0.95)
	)
	_shot5_title_box.add_child(title)

	var subtitle := _make_arabic_label(
		"A Physics Puzzle Adventure",
		36,
		Color(0.95, 0.96, 0.99),
		318.0,
		7
	)
	_shot5_title_box.add_child(subtitle)

	# Glowing "Coming Soon" badge
	_shot5_badge = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.88, 0.56, 0.14, 0.96)
	sb.border_color = Color(1.0, 0.92, 0.66, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(34)
	sb.shadow_color = Color(1.0, 0.68, 0.18, 0.55)
	sb.shadow_size = 24
	sb.content_margin_left = 54
	sb.content_margin_right = 54
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_shot5_badge.add_theme_stylebox_override("panel", sb)

	var badge_lbl := Label.new()
	badge_lbl.text = "Coming Soon"
	badge_lbl.text_direction = Control.TEXT_DIRECTION_LTR
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 48)
	badge_lbl.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02))
	_shot5_badge.add_child(badge_lbl)

	_shot5_badge.size = Vector2(280, 92)
	_shot5_badge.position = Vector2((VIEW_W - 280.0) * 0.5, 455.0)
	_shot5_badge.pivot_offset = Vector2(140.0, 46.0)
	_shot5_title_box.add_child(_shot5_badge)

	var en_lbl := Label.new()
	en_lbl.text = "ABQARENO  •  COMING SOON"
	en_lbl.position = Vector2(80.0, 578.0)
	en_lbl.size = Vector2(VIEW_W - 160.0, 50.0)
	en_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_lbl.add_theme_font_size_override("font_size", 22)
	en_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72, 0.82))
	_shot5_title_box.add_child(en_lbl)


func _build_motes() -> void:
	_mote_layer = Node2D.new()
	add_child(_mote_layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(42):
		var c := ColorRect.new()
		var r := rng.randf_range(3.0, 7.5)
		c.size = Vector2(r, r)
		c.color = Color(1.0, rng.randf_range(0.82, 0.96), rng.randf_range(0.45, 0.72), rng.randf_range(0.18, 0.55))
		_mote_layer.add_child(c)
		_motes.append({
			"node": c,
			"x": rng.randf_range(0.0, VIEW_W),
			"y": rng.randf_range(0.0, VIEW_H),
			"vx": rng.randf_range(-12.0, 18.0),
			"vy": rng.randf_range(-28.0, -10.0),
			"phase": rng.randf_range(0.0, TAU),
			"base_a": c.color.a,
		})


func _build_letterbox_and_fade() -> void:
	var bar_h := 42.0
	var top := ColorRect.new()
	top.color = Color(0.02, 0.02, 0.03, 1.0)
	top.position = Vector2(0, 0)
	top.size = Vector2(VIEW_W, bar_h)
	add_child(top)

	var bot := ColorRect.new()
	bot.color = Color(0.02, 0.02, 0.03, 1.0)
	bot.position = Vector2(0, VIEW_H - bar_h)
	bot.size = Vector2(VIEW_W, bar_h)
	add_child(bot)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.01, 0.01, 0.02, 1.0)
	_fade_rect.size = Vector2(VIEW_W, VIEW_H)
	add_child(_fade_rect)


func _setup_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = load("res://assets/sfx/ambient_music.wav")
	_music_player.volume_db = -18.0
	add_child(_music_player)
	_music_player.play()

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.stream = load("res://assets/sfx/ambient_meadow.wav")
	_ambience_player.volume_db = -22.0
	add_child(_ambience_player)
	_ambience_player.play()

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)


func _fire_cue(key: String, stream: AudioStream, vol_db: float = -7.0) -> void:
	if _fired_cues.has(key):
		return
	_fired_cues[key] = true
	_sfx_player.stream = stream
	_sfx_player.volume_db = vol_db
	_sfx_player.play()


func _shot_weight(t: float, start_t: float, end_t: float, fade_in: float = 0.65, fade_out: float = 0.65) -> float:
	if t < start_t or t > end_t:
		return 0.0
	var a := 1.0
	if t < start_t + fade_in:
		a = (t - start_t) / fade_in
	elif t > end_t - fade_out:
		a = (end_t - t) / fade_out
	return clampf(a, 0.0, 1.0)


func _process(delta: float) -> void:
	_elapsed += delta
	_update_visuals(_elapsed)
	_update_motes(delta, _elapsed)

	# Keep ambient music smooth and fade out nicely at the end
	if _elapsed < 1.2:
		_music_player.volume_db = lerpf(-26.0, -5.0, _elapsed / 1.2)
	elif _elapsed > DURATION - 2.0:
		_music_player.volume_db = lerpf(-5.0, -40.0, (_elapsed - (DURATION - 2.0)) / 2.0)
	else:
		_music_player.volume_db = -5.0

	if _elapsed >= 0.6:
		_fire_cue("bird", _sfx_bird, -10.0)
	if _elapsed >= 4.2:
		_fire_cue("ignite", _sfx_ignite, -8.0)
	if _elapsed >= 8.7:
		_fire_cue("shatter", _sfx_shatter, -11.0)
	if _elapsed >= 13.1:
		_fire_cue("splash", _sfx_splash, -10.0)
	if _elapsed >= 17.2:
		_fire_cue("flash", _sfx_flash, -8.0)
	if _elapsed >= 17.6:
		_fire_cue("win", _sfx_win, -4.0)

	if _elapsed >= DURATION:
		get_tree().quit()


func _update_visuals(t: float) -> void:
	# Cross-fading shots
	_shots[0].modulate.a = _shot_weight(t, 0.0, 4.7, 0.8, 0.7)
	_shots[1].modulate.a = _shot_weight(t, 3.9, 9.1, 0.7, 0.7)
	_shots[2].modulate.a = _shot_weight(t, 8.3, 13.5, 0.7, 0.7)
	_shots[3].modulate.a = _shot_weight(t, 12.7, 17.6, 0.7, 0.7)
	_shots[4].modulate.a = _shot_weight(t, 16.9, DURATION, 0.7, 0.01)

	# Shot 1 Ken Burns
	var p1 := clampf(t / 4.7, 0.0, 1.0)
	_shot1_bg.scale = Vector2.ONE * lerpf(1.03, 1.12, p1)
	_shot1_kid.position.y = 315.0 + sin(t * 2.2) * 4.0

	# Shot 2 pan & bounce
	var p2 := clampf((t - 3.9) / 5.2, 0.0, 1.0)
	_shot2_bg.scale = Vector2.ONE * lerpf(1.08, 1.14, p2)
	_shot2_bg.position.x = lerpf(25.0, -35.0, p2)
	_shot2_kid.position.x = lerpf(140.0, 340.0, p2)
	_shot2_kid.position.y = 300.0 - absf(sin(t * 7.5)) * 12.0
	_shot2_props.position.y = sin(t * 1.8) * 3.0

	# Shot 3 sunset jump arc
	var p3 := clampf((t - 8.3) / 5.2, 0.0, 1.0)
	_shot3_bg.scale = Vector2.ONE * lerpf(1.04, 1.13, p3)
	_shot3_kid.position.x = lerpf(360.0, 680.0, p3)
	_shot3_kid.position.y = 250.0 - sin(p3 * PI) * 85.0
	_shot3_kid.rotation = lerpf(-0.08, 0.08, p3)

	# Shot 4 river mist & glowing portal
	var p4 := clampf((t - 12.7) / 4.9, 0.0, 1.0)
	_shot4_bg.scale = Vector2.ONE * lerpf(1.12, 1.04, p4)
	_shot4_portal.scale = Vector2.ONE * lerpf(0.92, 1.08, p4)
	_shot4_portal.modulate.a = 0.85 + sin(t * 3.2) * 0.12

	# Shot 5 title reveal & pulsing "Coming Soon" badge
	var p5 := clampf((t - 16.9) / 1.4, 0.0, 1.0)
	var ease_p5 := 1.0 - pow(1.0 - p5, 3.0)
	_shot5_title_box.scale = Vector2.ONE * lerpf(0.92, 1.0, ease_p5)
	_shot5_portal.scale = Vector2.ONE * lerpf(0.96, 1.12, clampf((t - 16.9) / 5.1, 0.0, 1.0))
	_shot5_glow.color.a = 0.14 + sin(t * 2.5) * 0.05
	var pulse := 1.0 + sin(t * 4.2) * 0.035
	_shot5_badge.scale = Vector2.ONE * pulse

	# Global fade in & fade out
	var fade_a := 0.0
	if t < 0.7:
		fade_a = 1.0 - (t / 0.7)
	elif t > DURATION - 1.1:
		fade_a = (t - (DURATION - 1.1)) / 1.1
	_fade_rect.color.a = clampf(fade_a, 0.0, 1.0)


func _update_motes(delta: float, t: float) -> void:
	for m in _motes:
		m["x"] += m["vx"] * delta
		m["y"] += m["vy"] * delta
		if m["y"] < -10.0:
			m["y"] = VIEW_H + 10.0
		if m["x"] > VIEW_W + 10.0:
			m["x"] = -10.0
		elif m["x"] < -10.0:
			m["x"] = VIEW_W + 10.0
		var node: ColorRect = m["node"]
		node.position = Vector2(m["x"], m["y"])
		node.color.a = m["base_a"] * (0.55 + 0.45 * sin(t * 2.4 + m["phase"]))
