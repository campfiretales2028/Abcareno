@tool
class_name ExitPortal
extends Area2D

signal player_reached

@export var portal_texture: Texture2D = preload("res://assets/portal_arch.png"):
	set(value):
		portal_texture = value
		queue_redraw()

var sfx: SfxManager = null
var _time: float = 0.0
var _triggered: bool = false
var _last_r: float = -1.0
var _last_has_sprite: bool = false
var _cached_radius: float = 34.0
var _cached_has_sprite: bool = false
var _cam: Camera2D = null
var _redraw_accum: float = 0.0


func _has_sprite_tex() -> bool:
	if not Engine.is_editor_hint() and _last_r > 0.0:
		return _cached_has_sprite
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_portal_radius() -> float:
	if not Engine.is_editor_hint() and _last_r > 0.0:
		return _cached_radius
	for child in get_children():
		if child is CollisionShape2D and child.shape is CircleShape2D:
			return maxf(16.0, (child.shape as CircleShape2D).radius - 12.0)
	return 34.0


func _ready() -> void:
	_last_r = get_portal_radius()
	_last_has_sprite = _has_sprite_tex()
	_cached_radius = _last_r
	_cached_has_sprite = _last_has_sprite
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not _triggered and body.is_in_group("player"):
		_triggered = true
		if sfx:
			sfx.play("win", -2.0)
		player_reached.emit()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		var r := get_portal_radius()
		var has_sp := _has_sprite_tex()
		if not is_equal_approx(r, _last_r) or has_sp != _last_has_sprite:
			_last_r = r
			_last_has_sprite = has_sp
			_cached_radius = r
			_cached_has_sprite = has_sp
			queue_redraw()
		return
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + _cached_radius * 2.5
		var cx := _cam.get_screen_center_position().x
		if absf(global_position.x - cx) > half_w:
			return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var radius := get_portal_radius()
	var pulse := 1.0 + sin(_time * 3.2) * 0.06
	draw_circle(Vector2(0.0, -4.0), radius * 1.65 * pulse, Color(1.0, 0.93, 0.55, 0.22))

	if not _has_sprite_tex():
		if portal_texture != null:
			var arch_h := radius * 3.4
			var t_sz := portal_texture.get_size()
			var arch_w := arch_h * (t_sz.x / maxf(1.0, t_sz.y))
			draw_texture_rect(portal_texture, Rect2(-arch_w * 0.5, 44.0 - arch_h, arch_w, arch_h), false)
		else:
			draw_circle(Vector2.ZERO, radius, Color("#facc15"))

	for i in 5:
		var ang := _time * 1.9 + float(i) * (TAU / 5.0)
		var fp := Vector2(cos(ang) * radius * 1.35, -10.0 + sin(ang) * radius * 1.1)
		draw_circle(fp, 2.8, Color(1.0, 0.96, 0.65, 0.85))
