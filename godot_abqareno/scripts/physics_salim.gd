extends AnimatedSprite2D
## Salim in the physics levels: his own little brain. He wanders freely near
## Ali, walks with his stride sheet, stops to watch, fidgets, hops, reacts to
## Ali's jumps, and speaks Egyptian lines. He never just mirrors Ali.

const WALK_SHEET := preload("res://assets/conductors/salim_walk.png")
const WALK_SPEED := 150.0
const RUN_SPEED := 300.0

var ali: Node2D
var opening_line := ""
var mid_line := ""
var win_line := ""
var mid_x := 600.0

var _clock := 0.0
var _talk_until := 0.0
var _mid_done := false
var _won := false
var _bubble: Label
var _panel: PanelContainer
var _rng := RandomNumberGenerator.new()

# Autonomous behaviour state
var _state := "idle"  # idle | wander | watch | hop
var _state_until := 0.0
var _target_x := 0.0
var _ground_y := 0.0
var _hop_t := -1.0
var _base_y := 0.0


func _ready() -> void:
	_rng.randomize()
	sprite_frames = preload("res://assets/conductors/salim_frames.tres").duplicate()
	sprite_frames.add_animation(&"stride")
	for i in 8:
		var cell := AtlasTexture.new()
		cell.atlas = WALK_SHEET
		cell.region = Rect2(roundf((i % 4 + 0.5) * 443.5) - 160, 444 if i >= 4 else 0, 320, 440)
		sprite_frames.add_frame(&"stride", cell)
	sprite_frames.set_animation_speed(&"stride", 9.0)
	sprite_frames.set_animation_loop(&"stride", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	scale = Vector2(0.197, 0.197)
	z_index = 6
	play(&"idle")
	_ground_y = global_position.y
	_base_y = global_position.y
	_target_x = global_position.x
	_panel = PanelContainer.new()
	_panel.z_index = 20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.98, 0.92, 0.96)
	sb.border_color = Color("#f4c24d")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_bubble = Label.new()
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.custom_minimum_size = Vector2(230, 0)
	_bubble.text_direction = Control.TEXT_DIRECTION_RTL
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.add_theme_font_size_override("font_size", 17)
	_bubble.add_theme_color_override("font_color", Color("#21313b"))
	_panel.add_child(_bubble)
	_panel.visible = false
	add_child(_panel)
	_pick_state(1.2)
	if opening_line != "":
		say(opening_line, 4.5)


func say(text: String, seconds: float = 3.5) -> void:
	_bubble.text = text
	_panel.visible = true
	_talk_until = _clock + seconds
	if not _won:
		play(&"talk")
		_state = "idle"
		_state_until = _clock + seconds


func celebrate() -> void:
	_won = true
	play(&"cheer")
	_hop_t = 0.0
	if win_line != "":
		say(win_line, 5.0)


func _pick_state(force_seconds: float = 0.0) -> void:
	if _won or ali == null:
		return
	var roll := _rng.randf()
	if roll < 0.55:
		# Wander to his own chosen spot near Ali (not Ali's position).
		_state = "wander"
		var offset := _rng.randf_range(120.0, 300.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_target_x = clampf(ali.global_position.x + offset, 70.0, ali.global_position.x + 340.0)
		_state_until = _clock + 6.0
	elif roll < 0.8:
		_state = "watch"
		_state_until = _clock + _rng.randf_range(1.2, 2.4)
		play(&"watch")
	else:
		_state = "idle"
		_state_until = _clock + _rng.randf_range(1.0, 2.2)
		play(&"idle")
	if force_seconds > 0.0:
		_state_until = _clock + force_seconds


func _process(delta: float) -> void:
	_clock += delta
	if ali == null:
		return
	# Ground follows the terrain Ali stands on, eased so Salim walks slopes.
	_ground_y = lerpf(_ground_y, ali.global_position.y + 6.0, 1.0 - exp(-delta * 2.5))
	# If Ali runs far away, Salim hurries after him on his own feet.
	var gap_to_ali := ali.global_position.x - global_position.x
	if absf(gap_to_ali) > 430.0 and not _won:
		_state = "wander"
		_target_x = ali.global_position.x - signf(gap_to_ali) * 160.0
		_state_until = _clock + 4.0
	if not _mid_done and ali.global_position.x > mid_x:
		_mid_done = true
		play(&"surprise")
		_hop_t = 0.0
		if mid_line != "":
			say(mid_line, 3.5)
	# React to Ali jumping near him.
	if ali is CharacterBody2D and not (ali as CharacterBody2D).is_on_floor() and absf(gap_to_ali) < 220.0 and _state == "idle" and _clock > _talk_until:
		play(&"watch")
		_state = "watch"
		_state_until = _clock + 0.9
	match _state:
		"wander":
			var dx := _target_x - global_position.x
			if absf(dx) < 8.0 or _clock > _state_until:
				_pick_state()
			else:
				var speed := RUN_SPEED if absf(gap_to_ali) > 430.0 else WALK_SPEED
				global_position.x += signf(dx) * minf(speed * delta, absf(dx))
				flip_h = dx < 0.0
				if animation != &"stride" and _clock > _talk_until:
					play(&"stride")
		_:
			if _clock > _state_until and _clock > _talk_until:
				_pick_state()
			elif _state != "watch" and _clock > _talk_until and animation not in [&"idle", &"cheer"]:
				play(&"idle")
			# Face Ali while watching or idle, with his own timing.
			if _state == "watch":
				flip_h = ali.global_position.x < global_position.x
	# Hop arc (celebration / surprise), feet return to the ground line.
	var hop_h := 0.0
	if _hop_t >= 0.0:
		_hop_t += delta / 0.55
		if _hop_t >= 1.0:
			_hop_t = -1.0
		else:
			hop_h = sin(_hop_t * PI) * 46.0
	global_position.y = _ground_y - hop_h
	if _clock > _talk_until:
		_panel.visible = false
	_panel.scale = Vector2.ONE / scale
	_panel.position = Vector2(-125.0 / scale.x, -780.0)
