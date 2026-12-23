@tool
class_name ChemBg
extends CanvasLayer

@export var bg_texture: Texture2D = preload("res://assets/bg_meadow.jpg"):
	set(v):
		bg_texture = v
		if _backdrop != null:
			_backdrop.queue_redraw()
@export var warm_tint: Color = Color(0.95, 0.96, 0.90, 1.0)
@export var arch_tint: Color = Color(0.22, 0.34, 0.32, 0.36)

var _backdrop: Control
var _cam: Camera2D
var _time: float = 0.0


func _ready() -> void:
	layer = -10
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.draw.connect(_on_draw)
	add_child(_backdrop)


func _process(delta: float) -> void:
	_time += delta
	if _backdrop != null:
		_backdrop.queue_redraw()


func _on_draw() -> void:
	var vp := _backdrop.size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var cam_x := 0.0
	var world_span := 2400.0
	if not Engine.is_editor_hint():
		if _cam == null or not is_instance_valid(_cam):
			_cam = get_viewport().get_camera_2d()
		if _cam != null:
			cam_x = _cam.get_screen_center_position().x
			world_span = maxf(1600.0, float(_cam.limit_right) - float(_cam.limit_left))

	# Real painterly watercolor background matching Levels 1-3
	if bg_texture != null:
		var t_sz := bg_texture.get_size()
		var scale_cover := maxf((vp.x * 1.22) / t_sz.x, vp.y / t_sz.y)
		var draw_sz := t_sz * scale_cover
		var max_shift := maxf(0.0, draw_sz.x - vp.x)
		var progress := clampf(cam_x / world_span, 0.0, 1.0)
		var shift_x := progress * max_shift
		var y_off := (vp.y - draw_sz.y) * 0.5
		_backdrop.draw_texture_rect(bg_texture, Rect2(-shift_x, y_off, draw_sz.x, draw_sz.y), false, warm_tint)
	else:
		_backdrop.draw_rect(Rect2(Vector2.ZERO, vp), Color("#dceee8"))

	# Soft atmospheric glasshouse veil so foreground props pop clearly
	_backdrop.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.95, 0.92, 0.84, 0.14))

	# Sunbeams slanting through arched glasshouse roof
	for r in 3:
		var ray_x := vp.x * (0.18 + float(r) * 0.30) - fmod(cam_x * 0.05, 180.0)
		var ray_w := 80.0 + float(r % 2) * 34.0
		var pulse := 0.06 + sin(_time * 0.8 + float(r) * 1.5) * 0.02
		var poly := PackedVector2Array([
			Vector2(ray_x + 120.0, 0.0),
			Vector2(ray_x + 120.0 + ray_w, 0.0),
			Vector2(ray_x - 120.0 + ray_w * 1.6, vp.y),
			Vector2(ray_x - 120.0, vp.y),
		])
		_backdrop.draw_colored_polygon(poly, Color(1.0, 0.96, 0.82, pulse))

	# Subtle wrought-iron conservatory ribs & hanging herbs (parallax 0.22x)
	var span := 420.0
	var start_x := -fmod(cam_x * 0.22, span) - span
	var ax := start_x
	while ax < vp.x + span:
		# Iron pillar with highlight edge
		_backdrop.draw_rect(Rect2(ax - 7.0, 0.0, 14.0, vp.y), arch_tint)
		_backdrop.draw_line(Vector2(ax - 7.0, 0.0), Vector2(ax - 7.0, vp.y), Color(1.0, 0.94, 0.80, 0.18), 2.0)
		# Curved skylight arch
		_backdrop.draw_arc(Vector2(ax + span * 0.5, vp.y * 0.28), span * 0.5, PI, TAU, 26, arch_tint, 10.0, true)
		_backdrop.draw_arc(Vector2(ax + span * 0.5, vp.y * 0.28), span * 0.5 - 6.0, PI, TAU, 26, Color(0.88, 0.65, 0.36, 0.18), 2.5, true)
		# Hanging botanical pot silhouette
		var sway := sin(_time * 1.0 + ax * 0.01) * 4.5
		var cx := ax + span * 0.5 + sway
		var py := vp.y * 0.21
		_backdrop.draw_line(Vector2(ax + span * 0.5, 0.0), Vector2(cx, py), Color(0.24, 0.20, 0.16, 0.26), 2.0)
		_backdrop.draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 12, py), Vector2(cx + 12, py), Vector2(cx + 8, py + 14), Vector2(cx - 8, py + 14)
		]), Color(0.62, 0.36, 0.24, 0.42))
		_backdrop.draw_circle(Vector2(cx - 6, py - 2), 8.0, Color(0.26, 0.48, 0.30, 0.36))
		_backdrop.draw_circle(Vector2(cx + 6, py - 1), 7.5, Color(0.32, 0.54, 0.32, 0.36))
		ax += span

	# Warm drifting sunlit pollen/steam motes
	for i in 16:
		var mx := fmod(float(i) * 165.0 + sin(_time * 0.6 + float(i)) * 24.0 - cam_x * 0.24 + 4000.0, vp.x + 80.0) - 40.0
		var my := fmod(float(i) * 87.0 - _time * 8.0 + 2000.0, vp.y)
		var alpha := 0.20 + 0.18 * sin(_time * 2.0 + float(i))
		_backdrop.draw_circle(Vector2(mx, my), 2.0 + float(i % 3) * 0.8, Color(1.0, 0.96, 0.76, alpha))
