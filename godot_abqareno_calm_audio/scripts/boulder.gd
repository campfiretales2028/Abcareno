@tool
class_name RollingBoulder
extends RigidBody2D

@export var boulder_texture: Texture2D = preload("res://assets/boulder.png"):
	set(value):
		boulder_texture = value
		queue_redraw()
@export var density: float = 2.8

var sfx: SfxManager = null
var prev_velocity: Vector2 = Vector2.ZERO

var _spawn_grace: float = 0.45
var _hit_cooldown: float = 0.0
var _had_prev: bool = false
var _last_r: float = -1.0
var _cached_radius: float = 28.0
var _last_has_sprite: bool = false
var _cached_has_sprite: bool = false


func _has_sprite_tex() -> bool:
	if not Engine.is_editor_hint() and _last_r > 0.0:
		return _cached_has_sprite
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_ball_radius() -> float:
	if not Engine.is_editor_hint() and _last_r > 0.0:
		return _cached_radius
	for child in get_children():
		if child is CollisionShape2D and child.shape is CircleShape2D:
			return (child.shape as CircleShape2D).radius
	return 28.0


func _ready() -> void:
	_last_r = get_ball_radius()
	_cached_radius = _last_r
	_last_has_sprite = _has_sprite_tex()
	_cached_has_sprite = _last_has_sprite
	if not Engine.is_editor_hint():
		add_to_group("grabbable")
		add_to_group("momentum_balls")
		set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var r := get_ball_radius()
		var has_sp := _has_sprite_tex()
		if not is_equal_approx(r, _last_r) or has_sp != _last_has_sprite:
			_last_r = r
			_last_has_sprite = has_sp
			queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if sleeping and _spawn_grace <= 0.0 and _hit_cooldown <= 0.0:
		_had_prev = false
		return

	var dv := (linear_velocity - (prev_velocity + get_gravity() * delta)).length()
	if _had_prev and _spawn_grace <= 0.0 and _hit_cooldown <= 0.0 and get_contact_count() > 0 and dv > 135.0 and sfx != null:
		_hit_cooldown = 0.34
		var vol := clampf(-15.0 + ((dv - 135.0) / 365.0) * 12.0, -15.0, -3.0)
		sfx.play_at("stone_hit", global_position, vol, randf_range(0.88, 1.06))

	if _spawn_grace <= 0.0 and get_contact_count() > 0 and sfx != null:
		var spd := linear_velocity.length()
		if spd > 28.0:
			var intensity := clampf((spd - 28.0) / 360.0, 0.0, 1.0)
			var pitch := lerpf(0.80, 1.25, intensity)
			sfx.set_loop_target_at("roll", global_position, intensity, pitch)

	prev_velocity = linear_velocity
	_had_prev = true


func _draw() -> void:
	if _has_sprite_tex():
		return
	var r := get_ball_radius()
	if boulder_texture != null:
		var d := r * 2.12
		draw_texture_rect(boulder_texture, Rect2(-d * 0.5, -d * 0.5, d, d), false)
	else:
		draw_circle(Vector2.ZERO, r, Color("#78716c"))
