class_name CinematicCamera2D
extends Camera2D

@export var target_path: NodePath = NodePath("../Player")

@export_group("Framing & Zoom")
@export var base_zoom: Vector2 = Vector2(1.42, 1.42)
@export var run_zoom_out: float = 0.10
@export var crouch_zoom_in: float = 0.06
@export var vertical_composition_offset: float = -38.0
@export var crouch_vertical_shift: float = 16.0

@export_group("Look-Ahead & Deadzone")
@export var deadzone_x: float = 14.0
@export var look_ahead_idle: float = 42.0
@export var look_ahead_move: float = 112.0
@export var look_ahead_speed: float = 3.2
@export var fall_look_down: float = 55.0

@export_group("Smoothing")
@export var follow_speed_x: float = 8.0
@export var follow_speed_y_ground: float = 5.0
@export var follow_speed_y_air: float = 1.8
@export var air_vertical_deadzone: float = 72.0
@export var zoom_speed: float = 2.6

var _target: Node2D = null
var _target_body: CharacterBody2D = null
var _focus_x: float = 0.0
var _grounded_y: float = 0.0
var _look_ahead_x: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	limit_smoothed = true
	position_smoothing_enabled = false
	_resolve_target()
	snap_to_target()


func _resolve_target() -> void:
	if target_path != NodePath("") and has_node(target_path):
		_target = get_node(target_path) as Node2D
		_target_body = _target as CharacterBody2D
	else:
		_target = null
		_target_body = null


func snap_to_target() -> void:
	if _target == null or not is_instance_valid(_target):
		_resolve_target()
	if _target == null:
		return
	var facing_raw = _target.get("facing")
	var facing_dir: float = float(facing_raw) if facing_raw != null else 1.0
	_focus_x = _target.global_position.x
	_grounded_y = _target.global_position.y
	_look_ahead_x = facing_dir * look_ahead_idle
	global_position = Vector2(_focus_x + _look_ahead_x, _grounded_y + vertical_composition_offset)
	zoom = _fit_height(base_zoom)
	offset = Vector2.ZERO
	reset_smoothing()


func _fit_height(desired: Vector2) -> Vector2:
	# Tall tablets can otherwise see past both the sky and riverbed.
	var height := maxf(1.0, limit_bottom - limit_top)
	return Vector2.ONE * maxf(desired.y, get_viewport_rect().size.y / height)


func add_shake(strength: float, duration: float = 0.22) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(duration, 0.05)
	_shake_timer = maxf(_shake_timer, _shake_duration)


func _physics_process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_resolve_target()
		if _target == null:
			return

	var t_pos := _target.global_position
	var vel: Vector2
	var grounded: bool
	if _target_body != null:
		vel = _target_body.velocity
		grounded = _target_body.is_on_floor()
	else:
		var vel_raw = _target.get("velocity")
		vel = vel_raw if vel_raw != null else Vector2.ZERO
		grounded = _target.has_method("is_on_floor") and bool(_target.call("is_on_floor"))
	var facing_raw = _target.get("facing")
	var facing_val: float = float(facing_raw) if facing_raw != null else 1.0
	var crouch_raw = _target.get("is_crouching")
	var crouching: bool = bool(crouch_raw) if crouch_raw != null else false
	var climb_raw = _target.get("climb_state")
	var climbing: bool = (int(climb_raw) != 0) if climb_raw != null else false
	if climbing:
		grounded = true

	# 1. Horizontal deadzone + velocity-weighted look-ahead
	var dx := t_pos.x - _focus_x
	if absf(dx) > deadzone_x:
		_focus_x = t_pos.x - signf(dx) * deadzone_x

	var desired_ahead := (signf(vel.x) * look_ahead_move) if absf(vel.x) > 25.0 else (facing_val * look_ahead_idle)
	var ahead_alpha := 1.0 - exp(-look_ahead_speed * delta)
	_look_ahead_x = lerpf(_look_ahead_x, desired_ahead, ahead_alpha)
	var goal_x := _focus_x + _look_ahead_x

	# 2. Vertical platform snapping & jump hysteresis (suppresses micro-hop bob)
	if grounded:
		_grounded_y = lerpf(_grounded_y, t_pos.y, 1.0 - exp(-follow_speed_y_ground * delta))
	else:
		var air_dy := t_pos.y - _grounded_y
		if absf(air_dy) > air_vertical_deadzone:
			_grounded_y = lerpf(
				_grounded_y,
				t_pos.y - signf(air_dy) * air_vertical_deadzone,
				1.0 - exp(-follow_speed_y_air * delta)
			)

	var down_look := clampf((vel.y - 220.0) / 350.0, 0.0, 1.0) * fall_look_down
	var crouch_shift := crouch_vertical_shift if crouching else 0.0
	var goal_y := _grounded_y + vertical_composition_offset + crouch_shift + down_look

	var x_alpha := 1.0 - exp(-follow_speed_x * delta)
	var y_rate := follow_speed_y_ground if grounded else follow_speed_y_air
	var y_alpha := 1.0 - exp(-y_rate * delta)
	global_position = Vector2(
		lerpf(global_position.x, goal_x, x_alpha),
		lerpf(global_position.y, goal_y, y_alpha)
	)

	# 3. Dynamic cinematic zoom breathing (wide on sprint, intimate on crouch)
	var goal_zoom := base_zoom
	if crouching:
		goal_zoom = base_zoom + Vector2(crouch_zoom_in, crouch_zoom_in)
	elif absf(vel.x) > 135.0 and not climbing:
		var sprint_t := clampf((absf(vel.x) - 135.0) / 105.0, 0.0, 1.0)
		goal_zoom = base_zoom - Vector2(run_zoom_out, run_zoom_out) * sprint_t
	zoom = _fit_height(zoom.lerp(goal_zoom, 1.0 - exp(-zoom_speed * delta)))

	# 4. Decoupled damped screen shake on Camera2D.offset
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_timer / maxf(0.05, _shake_duration)
		var mag := _shake_strength * decay
		offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
			offset = Vector2.ZERO
	else:
		offset = Vector2.ZERO
