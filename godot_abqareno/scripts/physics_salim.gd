extends AnimatedSprite2D
## Salim companion for the physics levels: follows Ali, reacts, and speaks
## Egyptian lines in a bubble. Same exact Salim design/frames as electricity.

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


func _ready() -> void:
	sprite_frames = preload("res://assets/conductors/salim_frames.tres")
	scale = Vector2(0.197, 0.197)
	z_index = 6
	play(&"idle")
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
	if opening_line != "":
		say(opening_line, 4.5)


func say(text: String, seconds: float = 3.5) -> void:
	_bubble.text = text
	_panel.visible = true
	_talk_until = _clock + seconds
	if not _won:
		play(&"talk")


func celebrate() -> void:
	_won = true
	play(&"cheer")
	if win_line != "":
		say(win_line, 5.0)


func _process(delta: float) -> void:
	_clock += delta
	if ali == null:
		return
	# Follow behind Ali on the ground line, never crowding him.
	var side := 95.0 if ali.global_position.x < 320.0 else -95.0
	var target := ali.global_position + Vector2(side, 6.0)
	var step := 1.0 - exp(-delta * 3.2)
	global_position = global_position.lerp(target, step)
	flip_h = ali.global_position.x < global_position.x - 4.0
	if not _mid_done and ali.global_position.x > mid_x:
		_mid_done = true
		play(&"surprise")
		if mid_line != "":
			say(mid_line, 3.5)
	if _clock > _talk_until:
		_panel.visible = false
		if not _won and animation == &"talk":
			play(&"idle")
	# Bubble sits above Salim's head, unscaled by his sprite scale.
	_panel.scale = Vector2.ONE / scale
	_panel.position = Vector2(-125.0 / scale.x, -780.0)
