@tool
class_name NatureBackground
extends Node2D

@export var bg_texture: Texture2D = preload("res://assets/bg_meadow.jpg"):
	set(v):
		bg_texture = v
		_sync_bg_sprite()
		queue_redraw()
@export var warm_tint: Color = Color(1.0, 0.98, 0.94, 1.0):
	set(v):
		warm_tint = v
		_sync_bg_sprite()
		queue_redraw()

var _time: float = 0.0
var _cam_x: float = 0.0
var _world_span: float = 1400.0
var _cam: Camera2D = null
var _bg_sprite: Sprite2D = null
var _redraw_accum: float = 0.0
var _ray_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	if not Engine.is_editor_hint():
		_bg_sprite = Sprite2D.new()
		_bg_sprite.centered = false
		_bg_sprite.z_index = -1
		add_child(_bg_sprite)
		_sync_bg_sprite()
	queue_redraw()


func _sync_bg_sprite() -> void:
	if _bg_sprite == null:
		return
	_bg_sprite.texture = bg_texture
	_bg_sprite.modulate = warm_tint
	_bg_sprite.visible = bg_texture != null
	if bg_texture == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		vp = Vector2(1280, 720)
	var tex_sz := bg_texture.get_size()
	var scale_cover := maxf((vp.x * 1.18) / maxf(1.0, tex_sz.x), vp.y / maxf(1.0, tex_sz.y))
	var draw_sz := tex_sz * scale_cover
	var max_shift := maxf(0.0, draw_sz.x - vp.x)
	var progress := clampf(_cam_x / maxf(1400.0, _world_span), 0.0, 1.0)
	_bg_sprite.scale = Vector2(scale_cover, scale_cover)
	_bg_sprite.position = Vector2(-progress * max_shift, (vp.y - draw_sz.y) * 0.5)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		_cam_x = _cam.get_screen_center_position().x
		_world_span = maxf(1400.0, float(_cam.limit_right) - float(_cam.limit_left))
	_sync_bg_sprite()
	_redraw_accum += delta
	if _redraw_accum >= 0.041:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		vp = Vector2(1280, 720)

	if _bg_sprite == null:
		if bg_texture != null:
			var tex_sz := bg_texture.get_size()
			var scale_cover := maxf((vp.x * 1.18) / tex_sz.x, vp.y / tex_sz.y)
			var draw_sz := tex_sz * scale_cover
			var max_shift := maxf(0.0, draw_sz.x - vp.x)
			var progress := clampf(_cam_x / maxf(1400.0, _world_span), 0.0, 1.0)
			var shift_x := progress * max_shift
			var y_off := (vp.y - draw_sz.y) * 0.5
			draw_texture_rect(bg_texture, Rect2(-shift_x, y_off, draw_sz.x, draw_sz.y), false, warm_tint)
		else:
			draw_rect(Rect2(Vector2.ZERO, vp), Color("#4aa3df"), true)
	elif bg_texture == null:
		draw_rect(Rect2(Vector2.ZERO, vp), Color("#4aa3df"), true)

	for r in 3:
		var ray_x := vp.x * (0.24 + float(r) * 0.28) - fmod(_cam_x * 0.04, 160.0)
		var ray_w := 68.0 + float(r % 2) * 32.0
		var pulse := 0.05 + sin(_time * 0.7 + float(r) * 1.5) * 0.02
		_ray_pts[0] = Vector2(ray_x + 150.0, 0.0)
		_ray_pts[1] = Vector2(ray_x + 150.0 + ray_w, 0.0)
		_ray_pts[2] = Vector2(ray_x - 160.0 + ray_w * 1.5, vp.y)
		_ray_pts[3] = Vector2(ray_x - 160.0, vp.y)
		draw_colored_polygon(_ray_pts, Color(1.0, 0.96, 0.80, pulse))

	for b in 3:
		var bx := fmod(float(b) * 130.0 + _time * 26.0 - _cam_x * 0.08 + 1800.0, vp.x + 200.0) - 100.0
		var by := 115.0 + float(b) * 28.0 + sin(_time * 2.0 + float(b)) * 7.0
		var wing := sin(_time * 7.0 + float(b) * 1.7) * 4.5
		draw_line(Vector2(bx - 6, by + wing), Vector2(bx, by), Color(0.16, 0.24, 0.30, 0.45), 1.6, false)
		draw_line(Vector2(bx, by), Vector2(bx + 6, by + wing), Color(0.16, 0.24, 0.30, 0.45), 1.6, false)

	for p in 14:
		var mx := fmod(float(p) * 147.0 + _time * 12.0 + sin(_time + float(p)) * 18.0 - _cam_x * 0.35 + 3000.0, vp.x)
		var my := fmod(float(p) * 89.0 + sin(_time * 0.8 + float(p) * 1.7) * 20.0 + _time * 5.0, vp.y)
		var alpha := 0.22 + 0.28 * sin(_time * 2.2 + float(p))
		draw_circle(Vector2(mx, my), 1.6 + float(p % 3) * 0.6, Color(1.0, 0.98, 0.78, alpha))
