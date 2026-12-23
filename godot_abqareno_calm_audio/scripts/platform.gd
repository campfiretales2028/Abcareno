@tool
class_name CartoonPlatform
extends StaticBody2D

@export var is_stone_wall: bool = false:
	set(value):
		is_stone_wall = value
		queue_redraw()
@export var tint: Color = Color(1.06, 1.03, 0.90, 1.0):
	set(value):
		tint = value
		queue_redraw()
@export var ground_texture: Texture2D = preload("res://assets/ground_meadow.jpg"):
	set(value):
		ground_texture = value
		queue_redraw()

var _time: float = 0.0
var _last_size: Vector2 = Vector2.ZERO
var _cached_size: Vector2 = Vector2(200, 40)
var _cam: Camera2D = null


func get_platform_size() -> Vector2:
	if not Engine.is_editor_hint() and _cached_size != Vector2.ZERO:
		return _cached_size
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(200, 40)


func _ready() -> void:
	_last_size = get_platform_size()
	_cached_size = _last_size
	if not Engine.is_editor_hint() and is_stone_wall:
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_platform_size()
		if sz != _last_size:
			_last_size = sz
			_cached_size = sz
			queue_redraw()
		return
	if is_stone_wall:
		return
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + 120.0
		var cx := _cam.get_screen_center_position().x
		var p_half := _cached_size.x * 0.5
		if global_position.x + p_half < cx - half_w or global_position.x - p_half > cx + half_w:
			return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var size := get_platform_size()
	var half := size * 0.5
	var r := Rect2(-half, size)

	if is_stone_wall:
		draw_rect(r, Color("#49555e"), true)
		draw_rect(Rect2(-half.x + 5, -half.y + 5, size.x - 10, size.y - 10), Color("#3c464f"), true)
		draw_rect(r, Color("#262f36"), false, 2.5)
		return

	if ground_texture != null:
		var t_sz := ground_texture.get_size()
		var tile_h := maxf(size.y, 160.0)
		var tile_w := t_sz.x * (tile_h / t_sz.y)
		var x := -half.x
		while x < half.x:
			var seg_w := minf(tile_w, half.x - x)
			var src_w := t_sz.x * (seg_w / tile_w)
			var src_h := t_sz.y * minf(1.0, size.y / tile_h)
			draw_texture_rect_region(ground_texture, Rect2(x, -half.y, seg_w, size.y), Rect2(0.0, 0.0, src_w, src_h), tint)
			x += seg_w
	else:
		draw_rect(r, Color("#6b4c35"), true)
		draw_rect(Rect2(-half.x, -half.y, size.x, minf(16.0, size.y * 0.5)), Color("#769e43"), true)

	draw_line(Vector2(-half.x, -half.y + 1.0), Vector2(half.x, -half.y + 1.0), Color(0.92, 0.98, 0.68, 0.58), 2.6)

	var gx := -half.x + 12.0
	var idx := 0
	while gx < half.x - 12.0:
		var wind := sin(_time * 2.5 + (global_position.x + gx) * 0.03) * 4.2
		draw_line(Vector2(gx, -half.y + 2.0), Vector2(gx - 2.0 + wind, -half.y - 9.0), Color("#6f9b38"), 2.1, false)
		draw_line(Vector2(gx + 4.0, -half.y + 2.0), Vector2(gx + 5.0 + wind * 0.85, -half.y - 7.0), Color("#92b849"), 1.8, false)
		if idx % 5 == 1:
			draw_circle(Vector2(gx + 1.5 + wind * 0.9, -half.y - 9.5), 2.4, Color("#fef9c3"))
		elif idx % 7 == 3:
			draw_circle(Vector2(gx + 3.0 + wind * 0.85, -half.y - 8.5), 2.1, Color("#ffffff"))
		gx += 26.0
		idx += 1
