@tool
class_name TreeTrunk
extends RigidBody2D

var sfx: Node = null
var _spawn_grace: float = 0.55
var _thud_cooldown: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _prev_ang_vel: float = 0.0
var _had_prev: bool = false
var _last_size: Vector2 = Vector2.ZERO
var _cached_size: Vector2 = Vector2(360, 26)
var _last_com_x: float = 0.0
var _last_has_sprite: bool = false


func _has_sprite_tex() -> bool:
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_trunk_size() -> Vector2:
	if not Engine.is_editor_hint() and _last_size != Vector2.ZERO:
		return _cached_size
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(360, 26)


func _ready() -> void:
	_last_size = get_trunk_size()
	_cached_size = _last_size
	_last_com_x = center_of_mass.x
	_last_has_sprite = _has_sprite_tex()
	if not Engine.is_editor_hint():
		set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_trunk_size()
		var has_sp := _has_sprite_tex()
		if sz != _last_size or not is_equal_approx(center_of_mass.x, _last_com_x) or has_sp != _last_has_sprite:
			_last_size = sz
			_last_com_x = center_of_mass.x
			_last_has_sprite = has_sp
			queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_thud_cooldown = maxf(0.0, _thud_cooldown - delta)
	if sleeping and _spawn_grace <= 0.0 and _thud_cooldown <= 0.0:
		_had_prev = false
		return

	var lin_dv := (linear_velocity - (_prev_vel + get_gravity() * delta)).length()
	var tip_dv := absf(angular_velocity - _prev_ang_vel) * (get_trunk_size().x * 0.45)
	var impact_dv := maxf(lin_dv, tip_dv)
	if _had_prev and _spawn_grace <= 0.0 and _thud_cooldown <= 0.0 and impact_dv > 150.0 and sfx != null:
		_thud_cooldown = 0.42
		var vol := clampf(-15.0 + ((impact_dv - 150.0) / 350.0) * 12.0, -15.0, -3.0)
		sfx.play_at("trunk_thud", global_position, vol, randf_range(0.90, 1.06))

	if _spawn_grace <= 0.0 and sfx != null:
		var ang_spd := absf(angular_velocity)
		if ang_spd > 0.30:
			var intensity := clampf((ang_spd - 0.30) / 1.4, 0.0, 1.0)
			var pitch := lerpf(0.86, 1.12, intensity)
			sfx.set_loop_target_at("creak", global_position, intensity, pitch)

	_prev_vel = linear_velocity
	_prev_ang_vel = angular_velocity
	_had_prev = true


func _draw() -> void:
	if _has_sprite_tex():
		return

	var trunk_size := get_trunk_size()
	var half_w := trunk_size.x * 0.5
	var half_h := trunk_size.y * 0.5
	var left_h := half_h * 0.78
	var right_h := half_h * 1.24

	var trunk_poly := PackedVector2Array([
		Vector2(-half_w + 4.0, -left_h),
		Vector2(0.0, -half_h),
		Vector2(half_w - 6.0, -right_h * 0.96),
		Vector2(half_w + 8.0, -right_h * 1.15),
		Vector2(half_w + 10.0, right_h * 1.12),
		Vector2(half_w - 6.0, right_h * 0.98),
		Vector2(0.0, half_h),
		Vector2(-half_w + 4.0, left_h),
		Vector2(-half_w - 2.0, 0.0)
	])
	draw_colored_polygon(trunk_poly, Color("#7c4f2b"))

	var hi_poly := PackedVector2Array([
		Vector2(-half_w + 4.0, -left_h),
		Vector2(0.0, -half_h),
		Vector2(half_w - 4.0, -right_h * 0.96),
		Vector2(half_w - 4.0, -right_h * 0.35),
		Vector2(0.0, -half_h * 0.35),
		Vector2(-half_w + 4.0, -left_h * 0.35)
	])
	draw_colored_polygon(hi_poly, Color("#9e6b3d"))

	draw_line(Vector2(-half_w + 26.0, -2.0), Vector2(half_w - 24.0, -3.5), Color("#59371c"), 2.2, true)
	draw_line(Vector2(-half_w + 55.0, 5.0), Vector2(half_w - 12.0, 6.5), Color("#523218"), 2.4, true)
	var knot_x := clampf(center_of_mass.x + 28.0, -half_w + 20.0, half_w - 20.0)
	draw_circle(Vector2(knot_x, 2.0), 5.5, Color("#59371c"))
	draw_arc(Vector2(knot_x, 2.0), 5.5, 0.0, TAU, 14, Color("#9e6b3d"), 1.3, true)

	draw_circle(Vector2(-36.0, -half_h + 2.0), 7.0, Color("#5d8a3c"))
	draw_circle(Vector2(74.0, -half_h - 1.0), 8.5, Color("#689942"))

	var outline := trunk_poly.duplicate()
	outline.append(trunk_poly[0])
	draw_polyline(outline, Color("#3b251b"), 2.4, true)
