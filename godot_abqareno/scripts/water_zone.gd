@tool
class_name WaterZone
extends Area2D

const WATER_DENSITY := 1.0

@export var damp_waves := false


var sfx: SfxManager = null
var _time: float = 0.0
var _submerged_bodies: Array[Node2D] = []
var _splashes: Array[Dictionary] = []
var _splash_cooldowns: Dictionary = {}
var _last_size: Vector2 = Vector2.ZERO
var _cached_size: Vector2 = Vector2(340, 210)
var _cam: Camera2D = null


func get_zone_size() -> Vector2:
	if not Engine.is_editor_hint() and _last_size != Vector2.ZERO:
		return _cached_size
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(340, 210)


func set_surface(local_y: float, bed_y: float) -> void:
	# Extend the water upward, keeping the bed, detector and rendered edge together.
	var shape := $CollisionShape2D.shape as RectangleShape2D
	var depth := bed_y - local_y
	if is_equal_approx(shape.size.y, depth):
		return
	shape.size = Vector2(shape.size.x,depth)
	_cached_size = shape.size
	position.y = (bed_y + local_y) * 0.5
	queue_redraw()


func _spawn_splash(world_x: float, count: int) -> void:
	var local_x := to_local(Vector2(world_x, 0.0)).x
	var surf_y := -get_zone_size().y * 0.5
	for i in count:
		_splashes.append({
			"pos": Vector2(local_x + randf_range(-10.0, 10.0), surf_y),
			"vel": Vector2(randf_range(-75.0, 75.0), randf_range(-170.0, -65.0)),
			"r": randf_range(2.5, 5.0),
			"life": 0.55
		})


func _ready() -> void:
	_last_size = get_zone_size()
	_cached_size = _last_size
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
		set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_zone_size()
		if sz != _last_size:
			_last_size = sz
			_cached_size = sz
			queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	# A rebuilt area can report the pre-respawn overlap one physics tick late.
	if body.is_in_group("player"):
		var size := get_zone_size()
		var bounds := Rect2(-size * 0.5, size).grow(32.0)
		if not bounds.has_point(to_local(body.global_position)):
			return
	if not _submerged_bodies.has(body):
		_submerged_bodies.append(body)
	var bid := body.get_instance_id()
	var can_splash := not _splash_cooldowns.has(bid)
	if body.is_in_group("player"):
		body.in_water = true
		body.start_sinking()
		if can_splash:
			_splash_cooldowns[bid] = 0.55
			_spawn_splash(body.global_position.x, 8)
			if sfx:
				sfx.play_at("splash", body.global_position, -7.0, randf_range(0.95, 1.15))
	elif body is RigidBody2D:
		var rb: RigidBody2D = body
		var spd := rb.linear_velocity.length()
		if spd > 65.0 and can_splash:
			_splash_cooldowns[bid] = 0.55
			_spawn_splash(rb.global_position.x, 12)
			if sfx:
				var vol := clampf(-12.0 + (rb.mass * spd / 1800.0) * 9.0, -12.0, -2.0)
				var pitch := clampf(1.2 - rb.mass * 0.08, 0.65, 1.2)
				sfx.play_at("splash", rb.global_position, vol, pitch)


func _on_body_exited(body: Node2D) -> void:
	_submerged_bodies.erase(body)
	if body.is_in_group("player"):
		body.in_water = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	if not _splash_cooldowns.is_empty():
		for bid in _splash_cooldowns.keys():
			var rem: float = float(_splash_cooldowns[bid]) - delta
			if rem <= 0.0:
				_splash_cooldowns.erase(bid)
			else:
				_splash_cooldowns[bid] = rem
	var size := get_zone_size()
	var surface_y := global_position.y - size.y * 0.5

	for body in _submerged_bodies:
		if not is_instance_valid(body):
			continue
		if body is RigidBody2D:
			var rb: RigidBody2D = body
			var body_density: float = float(rb.get("density")) if rb.get("density") != null else 1.0
			var body_h: float = 46.0
			if rb.has_method("get_box_size"):
				body_h = float(rb.call("get_box_size").y)
			elif rb.has_method("get_ball_radius"):
				body_h = float(rb.call("get_ball_radius")) * 2.0

			var bottom_y := rb.global_position.y + body_h * 0.5
			var submerged_h := clampf(bottom_y - surface_y, 0.0, body_h)
			var sub_fraction := submerged_h / maxf(1.0, body_h)

			var buoy_ratio := WATER_DENSITY / maxf(0.1, body_density)
			var force_y := -rb.mass * 980.0 * sub_fraction * buoy_ratio
			rb.apply_central_force(Vector2(0.0, force_y))

			if sub_fraction > 0.1:
				var righting_torque := -rb.rotation * 18000.0 * rb.mass * sub_fraction
				rb.apply_torque(righting_torque)

			if damp_waves:
				rb.apply_central_force(Vector2.UP * rb.mass * rb.linear_velocity.y * 5.0 * minf(1.0, sub_fraction * 4.0))
			var drag := 1.15 if rb is PhysicsCrate and rb.crate_kind == "raft" else 3.4
			var lin_drag := exp(-drag * sub_fraction * delta)
			var ang_drag := exp(-5.0 * sub_fraction * delta)
			rb.linear_velocity *= lin_drag
			rb.angular_velocity *= ang_drag

	for i in range(_splashes.size() - 1, -1, -1):
		var sp: Dictionary = _splashes[i]
		sp["vel"].y += 620.0 * delta
		sp["pos"] += sp["vel"] * delta
		sp["life"] -= delta
		if sp["life"] <= 0.0:
			_splashes.remove_at(i)

	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + size.x * 0.6 + 80.0
		if absf(global_position.x - _cam.get_screen_center_position().x) > half_w:
			return
	queue_redraw()


func _draw() -> void:
	var size := get_zone_size()
	var half := size * 0.5
	var pts := PackedVector2Array()
	pts.append(Vector2(-half.x, half.y))
	var step := 18.0
	var x := -half.x
	while x <= half.x + step:
		var cx := minf(x, half.x)
		var wave := sin(cx * 0.05 + _time * 3.0) * 3.2 + cos(cx * 0.09 - _time * 2.1) * 1.6
		pts.append(Vector2(cx, -half.y + wave))
		x += step
	pts.append(Vector2(half.x, half.y))
	for band in 6:
		var t0 := float(band) / 6.0
		var band_pts := PackedVector2Array()
		for p in pts:
			band_pts.append(Vector2(p.x, lerpf(p.y, half.y, t0)) if p.y < half.y else p)
		draw_colored_polygon(band_pts, Color(0.08, 0.55, 0.78, 0.16))
	for side in [-1.0, 1.0]:
		var fade := PackedVector2Array([Vector2(side * half.x, -half.y), Vector2(side * (half.x - 46.0), -half.y), Vector2(side * (half.x - 46.0), half.y), Vector2(side * half.x, half.y)])
		draw_colored_polygon(fade, Color(0.75, 0.93, 0.97, 0.20))

	for c in 5:
		var rx := -half.x + 36.0 + float(c) * (size.x / 5.0) + sin(_time * 1.4 + float(c)) * 14.0
		var caustic := PackedVector2Array([
			Vector2(rx, -half.y + 6.0),
			Vector2(rx + 22.0, -half.y + 6.0),
			Vector2(rx - 14.0, half.y - 6.0),
			Vector2(rx - 32.0, half.y - 6.0)
		])
		draw_colored_polygon(caustic, Color(0.85, 0.99, 1.0, 0.12))

	var foam := PackedVector2Array()
	x = -half.x
	while x <= half.x + step:
		var cx := minf(x, half.x)
		var wave := sin(cx * 0.05 + _time * 3.0) * 3.2 + cos(cx * 0.09 - _time * 2.1) * 1.6
		foam.append(Vector2(cx, -half.y + wave))
		x += step
	draw_polyline(foam, Color(0.88, 0.98, 1.0, 0.95), 4.5, true)

	for sp in _splashes:
		var a := clampf(sp["life"] / 0.55, 0.0, 1.0)
		draw_circle(sp["pos"], sp["r"] * a, Color(0.88, 0.98, 1.0, 0.85 * a))
