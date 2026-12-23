@tool
class_name ReinforcedBarricade
extends StaticBody2D

signal shattered(pos: Vector2)

@export var required_momentum: float = 2200.0
@export var normal_impact_only := false
@export var transfer_through_boxes := false

var sfx: SfxManager = null
var _broken: bool = false
var _thud_cooldown: float = 0.0
var _splinters: Array[Dictionary] = []
var _last_size: Vector2 = Vector2.ZERO
var _cached_size: Vector2 = Vector2(34, 150)


func get_barricade_size() -> Vector2:
	if not Engine.is_editor_hint() and _last_size != Vector2.ZERO:
		return _cached_size
	var solid := get_node_or_null("SolidCol") as CollisionShape2D
	if solid != null and solid.shape is RectangleShape2D:
		return (solid.shape as RectangleShape2D).size
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(34, 150)


func _ready() -> void:
	_last_size = get_barricade_size()
	_cached_size = _last_size
	if not Engine.is_editor_hint():
		set_process(false)
		var sensor := get_node_or_null("ImpactSensor") as Area2D
		if sensor != null:
			sensor.body_entered.connect(_on_impact_entered)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_barricade_size()
		if sz != _last_size:
			_last_size = sz
			queue_redraw()


func _impact_speed(rb: RigidBody2D) -> float:
	var current := rb.linear_velocity
	var previous: Vector2 = rb.get("prev_velocity") if "prev_velocity" in rb else current
	if not normal_impact_only:
		return maxf(previous.length(), current.length())
	# Project each sample toward the wall from the body's side, before comparing.
	var axis := global_transform.x.normalized()
	var inward := axis * signf((global_position - rb.global_position).dot(axis))
	return maxf(0.0, maxf(previous.dot(inward), current.dot(inward)))


func _on_impact_entered(body: Node2D) -> void:
	if _broken:
		return
	if body is RigidBody2D:
		var rb: RigidBody2D = body
		var speed := _impact_speed(rb)
		var momentum := rb.mass * speed
		if momentum >= required_momentum:
			_shatter()
		elif _thud_cooldown <= 0.0 and speed > 95.0 and sfx:
			_thud_cooldown = 0.50
			sfx.play_at("dull_thud", global_position, -5.0, randf_range(0.92, 1.06))


func _check_sensor_momentum() -> void:
	if _broken:
		return
	var sensor := get_node_or_null("ImpactSensor") as Area2D
	if sensor == null:
		return
	for body in sensor.get_overlapping_bodies():
		if body is RigidBody2D:
			var rb: RigidBody2D = body
			var speed := _impact_speed(rb)
			if transfer_through_boxes and rb is PhysicsCrate:
				if _rock_impact(rb, 2):
					_shatter()
					return
			if rb.mass * speed >= required_momentum:
				_shatter()
				return


# Follow up to two touching boxes away from the wall, inside the impact zone.
func _rock_impact(box: RigidBody2D, remaining: int) -> bool:
	if not box.contact_monitor:
		return false
	for body in box.get_colliding_bodies():
		if not body is RigidBody2D or absf(to_local(body.global_position).x) <= absf(to_local(box.global_position).x):
			continue
		if body is RollingBoulder and body.mass * _impact_speed(body) >= required_momentum:
			return true
		if remaining > 1 and body is PhysicsCrate and _rock_impact(body, remaining - 1):
			return true
	return false


func _shatter() -> void:
	_broken = true
	var size := get_barricade_size()
	if has_node("SolidCol"):
		get_node("SolidCol").set_deferred("disabled", true)
	if has_node("ImpactSensor"):
		get_node("ImpactSensor").set_deferred("monitoring", false)
	if sfx:
		sfx.play_at("shatter", global_position, -1.0)
	shattered.emit(global_position)

	for i in 16:
		_splinters.append({
			"pos": Vector2(randf_range(-12.0, 12.0), randf_range(-size.y * 0.45, size.y * 0.45)),
			"vel": Vector2(randf_range(90.0, 320.0), randf_range(-240.0, 80.0)),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-9.0, 9.0),
			"sz": Vector2(randf_range(8.0, 18.0), randf_range(5.0, 10.0)),
			"life": 1.1
		})


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_thud_cooldown = maxf(0.0, _thud_cooldown - delta)
	if not _broken:
		_check_sensor_momentum()
	if _broken and _splinters.size() > 0:
		for i in range(_splinters.size() - 1, -1, -1):
			var sp: Dictionary = _splinters[i]
			sp["vel"].y += 980.0 * delta
			sp["pos"] += sp["vel"] * delta
			sp["rot"] += sp["vrot"] * delta
			sp["life"] -= delta
			if sp["life"] <= 0.0:
				_splinters.remove_at(i)
		if _splinters.is_empty():
			set_physics_process(false)
		queue_redraw()


func _draw() -> void:
	if not _broken:
		var size := get_barricade_size()
		var half := size * 0.5
		var rect := Rect2(-half, size)
		draw_rect(rect, Color("#9c5a2b"), true)
		for y_off in [-45.0, 0.0, 45.0]:
			draw_line(Vector2(-half.x, y_off), Vector2(half.x, y_off), Color("#4a250d"), 3.0)
		draw_line(Vector2(-half.x + 4, -22), Vector2(half.x - 4, 18), Color("#3b1c08"), 2.5)
		draw_line(Vector2(half.x - 6, -34), Vector2(-half.x + 6, 8), Color("#3b1c08"), 2.0)
		draw_rect(Rect2(-half.x, -half.y + 10, size.x, 10), Color("#475569"), true)
		draw_rect(Rect2(-half.x, half.y - 20, size.x, 10), Color("#475569"), true)
		draw_rect(rect, Color("#3b1c08"), false, 2.5)
	else:
		for sp in _splinters:
			var alpha := clampf(sp["life"], 0.0, 1.0)
			draw_set_transform(sp["pos"], sp["rot"], Vector2.ONE)
			var sz: Vector2 = sp["sz"]
			draw_rect(Rect2(-sz * 0.5, sz), Color(0.68, 0.42, 0.22, alpha), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
