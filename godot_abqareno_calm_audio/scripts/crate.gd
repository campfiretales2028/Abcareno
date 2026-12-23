@tool
class_name PhysicsCrate
extends RigidBody2D

@export_enum("torque", "chock", "raft", "iron") var crate_kind: String = "torque":
	set(value):
		crate_kind = value
		queue_redraw()
@export var density: float = 0.85
## Extra sliding resistance per second while pushed along the ground by a rock.
@export_range(0.0, 20.0) var boulder_drag := 0.0

var sfx: SfxManager = null
var _spawn_grace: float = 0.45
var _impact_cooldown: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _had_prev_vel: bool = false
var _tex_wood: Texture2D = null
var _tex_iron: Texture2D = null
var _last_size: Vector2 = Vector2.ZERO
var _cached_size: Vector2 = Vector2(52, 52)
var _last_has_sprite: bool = false
var _cached_has_sprite: bool = false


func _has_sprite_tex() -> bool:
	if not Engine.is_editor_hint() and _last_size != Vector2.ZERO:
		return _cached_has_sprite
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_box_size() -> Vector2:
	if not Engine.is_editor_hint() and _last_size != Vector2.ZERO:
		return _cached_size
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(52, 52)


func _ready() -> void:
	_load_textures()
	_last_size = get_box_size()
	_cached_size = _last_size
	_last_has_sprite = _has_sprite_tex()
	_cached_has_sprite = _last_has_sprite
	if not Engine.is_editor_hint():
		add_to_group("buoyant_bodies")
		set_process(false)
	queue_redraw()


func _load_textures() -> void:
	if ResourceLoader.exists("res://assets/crate_wood.png"):
		_tex_wood = load("res://assets/crate_wood.png") as Texture2D
	if ResourceLoader.exists("res://assets/weight_iron.png"):
		_tex_iron = load("res://assets/weight_iron.png") as Texture2D


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_box_size()
		var has_sp := _has_sprite_tex()
		if sz != _last_size or has_sp != _last_has_sprite:
			_last_size = sz
			_last_has_sprite = has_sp
			queue_redraw()


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if boulder_drag <= 0.0 or Engine.is_editor_hint():
		return
	var ground := Vector2.ZERO
	var pushed := false
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i)
		var normal := state.get_contact_local_normal(i)
		if other is StaticBody2D and normal.y < -0.6:
			ground = normal
		elif other is RollingBoulder and normal.x * state.linear_velocity.x > 0.0 and normal.x * other.linear_velocity.x > 0.0:
			pushed = true
	if pushed and ground != Vector2.ZERO:
		# Only damp sliding. Contact transfers resistance to the rock.
		var sliding := state.linear_velocity.slide(ground)
		state.linear_velocity -= sliding * (1.0 - exp(-boulder_drag * state.step))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if sleeping and _spawn_grace <= 0.0 and _impact_cooldown <= 0.0:
		_had_prev_vel = false
		return

	var expected_vel := _prev_vel + get_gravity() * delta
	var dv_vec := linear_velocity - expected_vel
	var dv := dv_vec.length()
	if _had_prev_vel and _spawn_grace <= 0.0 and _impact_cooldown <= 0.0 and get_contact_count() > 0:
		if absf(dv_vec.y) > 105.0 or dv > 155.0:
			_impact_cooldown = 0.34
			if sfx != null:
				var vol := clampf(-17.0 + ((dv - 105.0) / 415.0) * 13.5, -17.0, -3.5)
				var snd := "iron_hit" if crate_kind == "iron" else "wood_hit"
				sfx.play_at(snd, global_position, vol, randf_range(0.92, 1.08))

	if _spawn_grace <= 0.0 and get_contact_count() > 0 and sfx != null:
		var h_spd := absf(linear_velocity.x)
		if h_spd > 28.0 and absf(linear_velocity.y) < 120.0:
			var intensity := clampf((h_spd - 28.0) / 180.0, 0.0, 1.0)
			var pitch := lerpf(0.88, 1.12, intensity)
			sfx.set_loop_target_at("scrape_iron" if crate_kind == "iron" else "scrape_wood", global_position, intensity, pitch)

	_prev_vel = linear_velocity
	_had_prev_vel = true


func _draw() -> void:
	var box_size := get_box_size()
	var half := box_size * 0.5
	var rect := Rect2(-half, box_size)

	draw_rect(Rect2(-half + Vector2(2, 3), box_size), Color(0.06, 0.08, 0.05, 0.22), true)

	if _has_sprite_tex():
		if crate_kind == "raft":
			draw_line(Vector2(-half.x + 18, -half.y + 2), Vector2(-half.x + 18, half.y - 2), Color("#5c3214"), 3.5)
			draw_line(Vector2(half.x - 18, -half.y + 2), Vector2(half.x - 18, half.y - 2), Color("#5c3214"), 3.5)
		return

	if _tex_wood == null or _tex_iron == null:
		_load_textures()

	if crate_kind == "iron" and _tex_iron != null:
		draw_texture_rect(_tex_iron, rect, false)
	elif _tex_wood != null:
		var tint := Color(1.06, 1.0, 0.92, 1.0) if crate_kind == "raft" else Color.WHITE
		draw_texture_rect(_tex_wood, rect, false, tint)
		if crate_kind == "raft":
			draw_line(Vector2(-half.x + 18, -half.y + 2), Vector2(-half.x + 18, half.y - 2), Color("#5c3214"), 3.5)
			draw_line(Vector2(half.x - 18, -half.y + 2), Vector2(half.x - 18, half.y - 2), Color("#5c3214"), 3.5)
	else:
		draw_rect(rect, Color("#d48c46"), true)
