@tool
class_name CheckpointCairn
extends Area2D

signal activated(spawn_pos: Vector2, hint_text: String)
signal flashback_triggered(law_title: String, formula: String, arabic_text: String, voice_stream: AudioStream, captions: PackedStringArray, caption_times: PackedFloat32Array)

@export_multiline var beat_hint: String = ""
@export var spawn_offset: Vector2 = Vector2(0.0, -4.0)

@export_group("Flashback Advice")
@export var flashback_law_title: String = ""
@export var flashback_formula: String = ""
@export_multiline var flashback_text: String = ""
@export var flashback_voice: AudioStream = null
@export var flashback_captions: PackedStringArray = PackedStringArray()
@export var flashback_caption_times: PackedFloat32Array = PackedFloat32Array()

var sfx: Node = null
var is_active: bool = false

var _time: float = 0.0
var _last_has_sprite: bool = false
var _cached_has_sprite: bool = false
var _ready_cached: bool = false
var _cam: Camera2D = null
var _redraw_accum: float = 0.0


func _has_sprite_tex() -> bool:
	if not Engine.is_editor_hint() and _ready_cached:
		return _cached_has_sprite
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func _ready() -> void:
	_last_has_sprite = _has_sprite_tex()
	_cached_has_sprite = _last_has_sprite
	_ready_cached = true
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		set_process(is_active)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		var has_sp := _has_sprite_tex()
		if has_sp != _last_has_sprite:
			_last_has_sprite = has_sp
			_cached_has_sprite = has_sp
			queue_redraw()
		return
	if not is_active:
		return
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + 120.0
		if absf(global_position.x - _cam.get_screen_center_position().x) > half_w:
			return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if is_active or not body.is_in_group("player"):
		return
	is_active = true
	set_process(true)
	if sfx != null and sfx.has_method("play"):
		sfx.play("checkpoint_ignite", -5.5, randf_range(0.97, 1.04))
	activated.emit(global_position + spawn_offset, beat_hint)
	if flashback_text != "" or not flashback_captions.is_empty() or flashback_voice != null:
		flashback_triggered.emit(flashback_law_title, flashback_formula, flashback_text, flashback_voice, flashback_captions, flashback_caption_times)
	queue_redraw()


func _draw() -> void:
	if _has_sprite_tex():
		if is_active:
			var glow_r := 26.0 + sin(_time * 3.0) * 3.0
			draw_circle(Vector2(0.0, -18.0), glow_r, Color(1.0, 0.88, 0.42, 0.22))
		return

	# Weathered mossy trail cairn stones (grounded at local y = +24)
	draw_set_transform(Vector2(0.0, 23.0), 0.0, Vector2(1.5, 0.40))
	draw_circle(Vector2.ZERO, 12.0, Color(0.06, 0.10, 0.06, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Bottom base boulder
	draw_colored_polygon(PackedVector2Array([
		Vector2(-15, 23), Vector2(-13, 10), Vector2(0, 8), Vector2(14, 11), Vector2(16, 23)
	]), Color("#5f665e"))
	draw_polyline(PackedVector2Array([
		Vector2(-15, 23), Vector2(-13, 10), Vector2(0, 8), Vector2(14, 11), Vector2(16, 23), Vector2(-15, 23)
	]), Color("#2e332d"), 1.6, true)

	# Middle stone
	draw_colored_polygon(PackedVector2Array([
		Vector2(-11, 9), Vector2(-9, -2), Vector2(1, -4), Vector2(10, -1), Vector2(11, 9)
	]), Color("#71786f"))
	draw_polyline(PackedVector2Array([
		Vector2(-11, 9), Vector2(-9, -2), Vector2(1, -4), Vector2(10, -1), Vector2(11, 9), Vector2(-11, 9)
	]), Color("#2e332d"), 1.5, true)

	# Top cap stone + lantern nook
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -14), Vector2(0, -18), Vector2(8, -14), Vector2(6, -3), Vector2(-7, -3)
	]), Color("#535952"))
	draw_polyline(PackedVector2Array([
		Vector2(-8, -14), Vector2(0, -18), Vector2(8, -14), Vector2(6, -3), Vector2(-7, -3), Vector2(-8, -14)
	]), Color("#2e332d"), 1.4, true)

	# Touch of meadow moss
	draw_circle(Vector2(-7.0, 10.0), 3.6, Color("#56823a"))
	draw_circle(Vector2(6.0, -3.0), 3.0, Color("#639442"))

	# Amber lantern core (dormant stone vs ignited warm firefly glow)
	var core_pos := Vector2(0.0, -9.0)
	if is_active:
		var pulse := 1.0 + sin(_time * 3.8) * 0.12
		draw_circle(core_pos, 26.0 * pulse, Color(1.0, 0.86, 0.38, 0.18))
		draw_circle(core_pos, 11.0 * pulse, Color(1.0, 0.90, 0.45, 0.42))
		draw_circle(core_pos, 4.8, Color("#fef08a"))
		for i in 3:
			var ang := _time * 1.8 + float(i) * (TAU / 3.0)
			var fp := core_pos + Vector2(cos(ang) * 14.0, -8.0 + sin(ang * 1.4) * 7.0)
			draw_circle(fp, 2.1, Color(1.0, 0.96, 0.65, 0.85))
	else:
		draw_circle(core_pos, 4.0, Color("#3a403a"))
