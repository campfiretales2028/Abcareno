@tool
class_name ForegroundFX
extends Node2D

var grass_enabled := true
var _time: float = 0.0
var _cam_x: float = 0.0
var _cam: Camera2D = null
var _redraw_accum: float = 0.0
var _tri_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	if not Engine.is_editor_hint() and not grass_enabled:
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not grass_enabled:
		return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum < 0.041:
		return
	_redraw_accum = 0.0
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		_cam_x = _cam.get_screen_center_position().x
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		vp = Vector2(1280, 720)

	if grass_enabled:
		# Planet of Lana signature dark olive-black foreground grass & reed silhouettes
		var fg_col := Color(0.06, 0.09, 0.06, 0.88)
		var fg_soft := Color(0.08, 0.12, 0.07, 0.65)
		var span := vp.x + 280.0
		var count := 24
		for i in count:
			var world_x := float(i) * 68.0
			var sx := fmod(world_x - _cam_x * 0.65 + 6400.0, span) - 140.0
			# Leave center lower area slightly shorter so player/controls stay unobscured
			var edge_factor := clampf(absf((sx / vp.x) - 0.5) * 2.0, 0.25, 1.0)
			var blade_h := (26.0 + float((i * 17) % 34)) * (0.55 + 0.65 * edge_factor)
			var sway := sin(_time * 2.1 + float(i) * 0.65) * 9.0
			var base_y := vp.y + 4.0
			var tip := Vector2(sx + sway, base_y - blade_h)
			_tri_pts[0] = Vector2(sx - 5.5, base_y)
			_tri_pts[1] = tip
			_tri_pts[2] = Vector2(sx + 5.5, base_y)
			draw_colored_polygon(_tri_pts, fg_col if i % 2 == 0 else fg_soft)

			# Occasional tall foreground reed stalk with soft cattail tip near edges
			if i % 7 == 2 and edge_factor > 0.6:
				var reed_h := blade_h * 1.45
				var rtip := Vector2(sx + sway * 1.2, base_y - reed_h)
				draw_line(Vector2(sx, base_y), rtip, fg_col, 3.0, false)
				draw_circle(rtip, 4.5, fg_col)

	# Subtle warm cinematic edge vignette
	var vig_col := Color(0.05, 0.07, 0.05, 0.18)
	draw_rect(Rect2(0.0, 0.0, vp.x, 18.0), vig_col, true)
	draw_rect(Rect2(0.0, vp.y - 18.0, vp.x, 18.0), Color(0.04, 0.06, 0.04, 0.34), true)
	draw_rect(Rect2(0.0, 0.0, 18.0, vp.y), vig_col, true)
	draw_rect(Rect2(vp.x - 18.0, 0.0, 18.0, vp.y), vig_col, true)
