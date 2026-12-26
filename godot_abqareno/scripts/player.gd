@tool
class_name AbqarenoPlayer
extends CharacterBody2D

signal died

# Optional scene lighting uses idle_seconds < 0 for the original moving frames.
@export var pose_material: ShaderMaterial

enum ClimbState { NONE, LEDGE_GRAB, LEDGE_MANTLE, CLIMBING }

# Realistic Earth-scale physics (100 px = 1 meter -> g = 9.8 m/s² = 980 px/s²)
const GRAVITY := 980.0
const MOVE_SPEED := 246.0
const JUMP_VELOCITY := 405.0
const WATER_JUMP_VELOCITY := 230.0
const PLAYER_MASS := 1.6
const COYOTE_TIME := 0.11
const JUMP_BUFFER_TIME := 0.13
const MAX_PUSH_FORCE := 5200.0
const HEAVY_STRAIN_FORCE := 700.0
const FOOT_Y := 27.0
const SPRITE_MAGNIFICATION := 1.28
const CROUCH_SPEED := 108.0
const SLIDE_ENTRY_SPEED := 175.0
const SLIDE_DECEL := 460.0
const CLIMB_SPEED_Y := 130.0
const CLIMB_SPEED_X := 75.0
const MANTLE_DURATION := 0.32
const HANG_ANTICIPATION := 0.09

var facing: int = 1
const SINK_DURATION := 1.6
var drowned := false
var _sink_time := 0.0
var _sink_origin := Vector2.ZERO
var in_water: bool = false
var is_dead: bool = false
var sfx: SfxManager = null
var climb_state: ClimbState = ClimbState.NONE
var is_crouching: bool = false
var is_sliding: bool = false
var is_straining: bool = false

var _coyote_timer: float = 0.0
var _jump_buffer: float = 0.0
var _time: float = 0.0
var _actual_speed_x: float = 0.0
var _was_on_floor: bool = false
var _idle_material := ShaderMaterial.new()
var _idle_seconds := 0.0
var _last_vy: float = 0.0
var _is_pushing: bool = false
var _pushed_body: PhysicsBody2D = null
var _floor_body: PhysicsBody2D = null
var _push_dust_timer: float = 0.0
var _slide_dust_timer: float = 0.0
var _strain_time: float = 0.0
var _push_pose_time := 0.0
const PUSH_LINES := [
	preload("res://assets/sfx/voice/ali_push.wav"), # يلا، زقّة كمان! (Egyptian child voice)
	preload("res://assets/sfx/voice/ali_push_more.wav"), # قربت أوصل، أنا أقدر! (Egyptian child voice)
]
const STRAIN_LINE := preload("res://assets/sfx/voice/ali_effort.wav") # أوف، ده تقيل أوي! (Egyptian child voice)
var _push_duration := 0.0
var _push_voice_cooldown := 0.0
var _next_push_line := 0
var _push_pose_dir := 0.0
var _strain_effort_cooldown: float = 0.0
var _strain_dust_timer: float = 0.0
var _push_contact_offset: Vector2 = Vector2.ZERO
var _spawn_grace: float = 0.35
var _air_time: float = 0.0
var _land_cooldown: float = 0.0
var _step_cooldown: float = 0.0
var _land_pose_timer: float = 0.0

var _squash: Vector2 = Vector2.ONE
var _dust: Array[Dictionary] = []

var _climbable_zones: Array[Area2D] = []
var _climb_regrab_cooldown: float = 0.0
var _ledge_cooldown: float = 0.0
var _ledge_timer: float = 0.0
var _ledge_hang_pos: Vector2 = Vector2.ZERO
var _ledge_target_pos: Vector2 = Vector2.ZERO
var _ledge_body: Node2D = null
var _ledge_body_prev_pos: Vector2 = Vector2.ZERO
var _climb_pull_count: int = 0
var _last_anim_step_key: String = ""

var _base_sprite_pos: Vector2 = Vector2(0.0, -9.0)
var _base_sprite_scale: Vector2 = Vector2(0.31, 0.31)
var _sprite_cached_base: bool = false
var _sprite: AnimatedSprite2D = null
var _standing_col: CollisionShape2D = null
var _crouch_col: CollisionShape2D = null
var _push_ray_query: PhysicsRayQueryParameters2D = null
var _stand_ray_query: PhysicsRayQueryParameters2D = null
var _had_dust: bool = false
var _last_shadow_vis: bool = true
var _prev_in_water: bool = false
var _wedge_timer: float = 0.0
var _was_wedged: bool = false
var _pinch_props: Array[RigidBody2D] = []

# Touch / automated test input flags
var touch_left: bool = false
var touch_right: bool = false
var touch_up: bool = false
var touch_down: bool = false
var touch_crouch: bool = false
var touch_jump_held: bool = false
var swipe := Vector2i.ZERO


func _get_sprite() -> AnimatedSprite2D:
	if not Engine.is_editor_hint() and _sprite != null:
		return _sprite
	return get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D


func _get_standing_col() -> CollisionShape2D:
	if not Engine.is_editor_hint() and _standing_col != null:
		return _standing_col
	return get_node_or_null("CollisionShape2D") as CollisionShape2D


func _get_crouch_col() -> CollisionShape2D:
	if not Engine.is_editor_hint() and _crouch_col != null:
		return _crouch_col
	return get_node_or_null("CrouchCollisionShape2D") as CollisionShape2D


func _is_on_wood_surface() -> bool:
	if _floor_body == null or not is_instance_valid(_floor_body):
		return false
	if _floor_body.is_in_group("wood_surface") or _floor_body is TreeTrunk:
		return true
	if _floor_body is PhysicsCrate:
		return (_floor_body as PhysicsCrate).crate_kind != "iron"
	return false


func _set_crouching(active: bool) -> void:
	if is_crouching == active:
		return
	is_crouching = active
	var st := _get_standing_col()
	var cr := _get_crouch_col()
	if st != null:
		st.disabled = active
	if cr != null:
		cr.disabled = not active
	if not Engine.is_editor_hint() and sfx != null and _spawn_grace <= 0.0:
		sfx.play("crouch_cloth", -11.0, randf_range(0.92, 1.08))


func _can_stand_up() -> bool:
	var space := get_world_2d().direct_space_state
	if _stand_ray_query == null:
		_stand_ray_query = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 13)
		_stand_ray_query.exclude = [get_rid()]
	for x_off in [-11.0, 0.0, 11.0]:
		_stand_ray_query.from = global_position + Vector2(x_off, -2.0)
		_stand_ray_query.to = global_position + Vector2(x_off, -28.0)
		if not space.intersect_ray(_stand_ray_query).is_empty():
			return false
	return true


func _ready() -> void:
	_sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	_standing_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	_crouch_col = get_node_or_null("CrouchCollisionShape2D") as CollisionShape2D
	var sp := _sprite
	if sp != null:
		_base_sprite_pos = sp.position
		_base_sprite_scale = sp.scale * SPRITE_MAGNIFICATION
		_sprite_cached_base = true
		if sp.sprite_frames != null and sp.sprite_frames.has_animation(&"idle"):
			sp.play(&"idle")
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if pose_material:
		_idle_material = pose_material
		sp.material = pose_material
	else:
		_idle_material.shader = preload("res://scripts/kid_idle.gdshader")
	var excl := [get_rid()]
	_push_ray_query = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 13)
	_push_ray_query.exclude = excl
	_stand_ray_query = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 13)
	_stand_ray_query.exclude = excl
	add_to_group("player")


func _spawn_dust(world_pos: Vector2, count: int, spread: float = 48.0, color: Color = Color(0.95, 0.92, 0.82, 0.72)) -> void:
	for i in count:
		_dust.append({
			"pos": world_pos + Vector2(randf_range(-6.0, 6.0), randf_range(-2.0, 2.0)),
			"vel": Vector2(randf_range(-spread, spread), randf_range(-42.0, -8.0)),
			"r": randf_range(2.4, 5.0),
			"life": randf_range(0.24, 0.44),
			"max_life": 0.44,
			"col": color
		})


func prepare_victory_sprite() -> AnimatedSprite2D:
	# A landing or takeoff can leave the sprite temporarily stretched.
	_sprite.scale = _base_sprite_scale
	_sprite.position = _base_sprite_pos
	_sprite.material = pose_material
	if pose_material:
		pose_material.set_shader_parameter("idle_seconds", -1.0)
	return _sprite


func request_jump() -> void:
	if is_dead:
		return
	_jump_buffer = JUMP_BUFFER_TIME


func return_to_bank(spawn: Vector2) -> void:
	drowned = false
	is_dead = false
	in_water = false
	_sink_time = 0.0
	_floor_body = null
	_ledge_body = null
	climb_state = ClimbState.NONE
	_jump_buffer = 0.0
	_set_crouching(false)
	global_position = spawn
	velocity = Vector2.ZERO
	modulate.a = 1.0
	var sprite := _get_sprite()
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE
	if sfx:
		sfx.set_underwater(false)


func start_sinking() -> void:
	if is_dead:
		return
	if sfx:
		sfx.set_underwater(true)
	drowned = true
	is_dead = true
	_sink_origin = global_position
	velocity = Vector2.ZERO
	_jump_buffer = 0.0
	climb_state = ClimbState.NONE
	_is_pushing = false
	_pushed_body = null
	is_sliding = false
	_dust.clear()
	var sprite := _get_sprite()
	if sprite:
		sprite.position = _base_sprite_pos
		sprite.scale = _base_sprite_scale
		sprite.material = null
		sprite.speed_scale = 1.0
		sprite.play(&"sink")
	queue_redraw()


func _sink_tick(delta: float) -> void:
	if _sink_time >= SINK_DURATION:
		return
	_sink_time += delta
	var progress := minf(_sink_time / SINK_DURATION, 1.0)
	velocity.y = move_toward(velocity.y, 100.0, 320.0 * delta)
	move_and_collide(velocity * delta)
	var sprite := _get_sprite()
	if sprite:
		sprite.rotation = facing * (0.1 * sin(progress * TAU) - 0.5 * smoothstep(0.35, 1.0, progress))
		sprite.modulate = Color.WHITE.lerp(Color(0.52, 0.81, 0.91), progress)
	modulate.a = 1.0 - smoothstep(0.62, 1.0, progress)
	queue_redraw()
	if progress >= 1.0:
		velocity = Vector2.ZERO
		died.emit()


func kill() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit()


func enter_climbable(zone: Area2D) -> void:
	if zone != null and not _climbable_zones.has(zone):
		_climbable_zones.append(zone)


func exit_climbable(zone: Area2D) -> void:
	_climbable_zones.erase(zone)
	if climb_state == ClimbState.CLIMBING and _climbable_zones.is_empty():
		climb_state = ClimbState.NONE
		_climb_regrab_cooldown = 0.16


func _prune_climbables() -> void:
	for i in range(_climbable_zones.size() - 1, -1, -1):
		if not is_instance_valid(_climbable_zones[i]):
			_climbable_zones.remove_at(i)


func _get_active_climbable() -> Area2D:
	_prune_climbables()
	return _climbable_zones[0] if not _climbable_zones.is_empty() else null


func _get_climbable_top_y(zone: Area2D) -> float:
	if zone == null:
		return -99999.0
	for ch in zone.get_children():
		if ch is CollisionShape2D and ch.shape is RectangleShape2D:
			var rect := ch.shape as RectangleShape2D
			return zone.global_position.y + (ch as CollisionShape2D).position.y - rect.size.y * 0.5
	return zone.global_position.y - 70.0


func _push_mass(body: RigidBody2D) -> float:
	return body.total_mass() if body.has_method("total_mass") else body.mass


func _find_push_target(dir: float) -> Dictionary:
	if dir == 0.0:
		return {}
	var space := get_world_2d().direct_space_state
	if _push_ray_query == null:
		_push_ray_query = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 13)
		_push_ray_query.exclude = [get_rid()]
	var reach := 22.0 * signf(dir)
	var best_hit: Dictionary = {}
	var best_dist := INF
	for y_off in [-22.0, -12.0, -2.0, 8.0, 18.0, 23.0]:
		var origin := global_position + Vector2(0.0, y_off)
		_push_ray_query.from = origin
		_push_ray_query.to = origin + Vector2(reach, 0.0)
		var hit := space.intersect_ray(_push_ray_query)
		if hit.is_empty():
			continue
		var collider: Object = hit.collider
		var n: Vector2 = hit.normal
		var valid_body: PhysicsBody2D = null
		if collider is RigidBody2D:
			var rb := collider as RigidBody2D
			if rb != _floor_body:
				var is_heavy := (rb.collision_layer & 4) == 0
				var valid_face := (absf(n.x) > 0.35 and n.x * dir < 0.0) or (is_heavy and n.y > 0.20 and n.x * dir < -0.08)
				if valid_face:
					valid_body = rb
		elif collider is StaticBody2D:
			var sb := collider as StaticBody2D
			if (sb.collision_layer & 8) != 0 and sb != _floor_body and absf(n.x) > 0.35 and n.x * dir < 0.0:
				valid_body = sb
		if valid_body == null:
			continue
		var contact_dist := clampf(absf(hit.position.x - global_position.x), 12.0, 19.5)
		if contact_dist < best_dist:
			best_dist = contact_dist
			best_hit = {"body": valid_body, "dist": contact_dist, "point": hit.position}
	return best_hit


func _try_ledge_grab(dir: float, want_up: bool, jump_held: bool) -> bool:
	if dir == 0.0 and not want_up and not jump_held:
		return false
	if dir != 0.0:
		facing = int(signf(dir))
	var f := float(facing)
	var space := get_world_2d().direct_space_state
	var exclude := [get_rid()]

	# 1. Chest/waist wall hit facing the obstacle
	var wall_q := PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0.0, -5.0),
		global_position + Vector2(f * 22.0, -5.0),
		5,
		exclude
	)
	var wall_hit := space.intersect_ray(wall_q)
	if wall_hit.is_empty() or wall_hit.collider.is_in_group("loose_cargo"):
		return false
	var wall_n: Vector2 = wall_hit.normal
	if absf(wall_n.x) < 0.78 or wall_n.x * f >= 0.0:
		return false

	# 2. Head clearance above ledge lip
	var head_q := PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0.0, -34.0),
		global_position + Vector2(f * 26.0, -34.0),
		5,
		exclude
	)
	if not space.intersect_ray(head_q).is_empty():
		return false

	# 3. Standable top surface just past wall hit
	var probe_x: float = float(wall_hit.position.x) + f * 7.0
	var top_q := PhysicsRayQueryParameters2D.create(
		Vector2(probe_x, global_position.y - 36.0),
		Vector2(probe_x, global_position.y + 8.0),
		5,
		exclude
	)
	var top_hit := space.intersect_ray(top_q)
	if top_hit.is_empty():
		return false
	if top_hit.normal.y > -0.75:
		return false

	var target_pos := Vector2(float(top_hit.position.x) + f * 3.0, float(top_hit.position.y) - FOOT_Y - 1.5)
	# 4. Ceiling clearance above final stand spot
	var ceil_q := PhysicsRayQueryParameters2D.create(
		Vector2(target_pos.x, float(top_hit.position.y) - 3.0),
		Vector2(target_pos.x, float(top_hit.position.y) - 54.0),
		5,
		exclude
	)
	if not space.intersect_ray(ceil_q).is_empty():
		return false

	_ledge_hang_pos = Vector2(float(wall_hit.position.x) - f * 14.0, float(top_hit.position.y) + 18.0)
	_ledge_target_pos = target_pos
	_ledge_body = wall_hit.collider as Node2D
	_ledge_body_prev_pos = _ledge_body.global_position if _ledge_body != null else Vector2.ZERO
	_ledge_timer = 0.0
	_set_crouching(false)
	is_sliding = false
	_is_pushing = false
	_push_pose_time = 0.0
	is_straining = false
	_pushed_body = null
	_floor_body = null
	climb_state = ClimbState.LEDGE_GRAB
	_wedge_timer = 0.0
	_was_wedged = false
	global_position = _ledge_hang_pos
	velocity = Vector2.ZERO
	_coyote_timer = 0.0
	_jump_buffer = 0.0
	_spawn_dust(wall_hit.position, 4, 28.0)
	if sfx != null:
		sfx.play("climb_grab", -5.0, randf_range(0.94, 1.06))
	return true


func _sync_moving_ledge_delta() -> void:
	if _ledge_body != null and is_instance_valid(_ledge_body):
		var dpos := _ledge_body.global_position - _ledge_body_prev_pos
		_ledge_hang_pos += dpos
		_ledge_target_pos += dpos
		_ledge_body_prev_pos = _ledge_body.global_position


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if drowned:
		_sink_tick(delta)
		return
	if is_dead:
		return

	_time += delta
	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_land_cooldown = maxf(0.0, _land_cooldown - delta)
	_step_cooldown = maxf(0.0, _step_cooldown - delta)
	_land_pose_timer = maxf(0.0, _land_pose_timer - delta)
	_climb_regrab_cooldown = maxf(0.0, _climb_regrab_cooldown - delta)
	_ledge_cooldown = maxf(0.0, _ledge_cooldown - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_strain_effort_cooldown = maxf(0.0, _strain_effort_cooldown - delta)
	_push_voice_cooldown = maxf(0.0, _push_voice_cooldown - delta)

	if in_water != _prev_in_water:
		_prev_in_water = in_water
		if sfx != null:
			sfx.set_underwater(in_water)

	if Input.is_action_just_pressed("jump"):
		request_jump()

	var jump_held := Input.is_action_pressed("jump") or touch_jump_held or swipe.y < 0
	var want_up := Input.is_action_pressed("move_up") or touch_up or swipe.y < 0
	var want_down := Input.is_action_pressed("move_down") or touch_down or swipe.y > 0
	var want_crouch := want_down or Input.is_action_pressed("crouch") or touch_crouch

	var dir := 0.0
	if Input.is_action_pressed("move_left") or touch_left or swipe.x < 0:
		dir -= 1.0
	if Input.is_action_pressed("move_right") or touch_right or swipe.x > 0:
		dir += 1.0

	# --- 1. Ledge Grab & Mantle State ---
	if climb_state == ClimbState.LEDGE_GRAB:
		_sync_moving_ledge_delta()
		global_position = _ledge_hang_pos
		velocity = Vector2.ZERO
		if want_down:
			climb_state = ClimbState.NONE
			_ledge_cooldown = 0.25
		else:
			_ledge_timer += delta
			var commit := want_up or jump_held or (dir != 0.0 and signf(dir) == float(facing))
			if _ledge_timer >= HANG_ANTICIPATION or (commit and _ledge_timer >= 0.03):
				climb_state = ClimbState.LEDGE_MANTLE
				_ledge_timer = 0.0
				if sfx != null:
					sfx.play("climb_effort", -7.0, randf_range(0.95, 1.07))
		_update_visual_and_dust(delta, false)
		return

	if climb_state == ClimbState.LEDGE_MANTLE:
		_sync_moving_ledge_delta()
		_ledge_timer += delta
		var u := clampf(_ledge_timer / MANTLE_DURATION, 0.0, 1.0)
		var y_t := clampf(u / 0.62, 0.0, 1.0)
		y_t = y_t * y_t * (3.0 - 2.0 * y_t)
		var x_t: float
		if u < 0.55:
			x_t = (u / 0.55) * 0.22
		else:
			var step_u := (u - 0.55) / 0.45
			x_t = lerpf(0.22, 1.0, step_u * step_u * (3.0 - 2.0 * step_u))
		global_position = Vector2(
			lerpf(_ledge_hang_pos.x, _ledge_target_pos.x, x_t),
			lerpf(_ledge_hang_pos.y, _ledge_target_pos.y, y_t)
		)
		velocity = Vector2.ZERO
		if u >= 1.0:
			global_position = _ledge_target_pos
			velocity = Vector2(float(facing) * 35.0, 10.0)
			climb_state = ClimbState.NONE
			_ledge_cooldown = 0.25
			_was_on_floor = true
			if sfx != null:
				sfx.play("step_wood" if _is_on_wood_surface() else "step", -22.0, randf_range(0.92, 1.05))
		_update_visual_and_dust(delta, true)
		return

	# --- 2. Vertical Vine / Ladder Climbing State ---
	var active_zone := _get_active_climbable()
	var climb_up := want_up or (touch_jump_held and active_zone != null) or (jump_held and not is_on_floor())
	if climb_state != ClimbState.CLIMBING and active_zone != null and _climb_regrab_cooldown <= 0.0:
		if climb_up or (want_down and not is_on_floor()):
			_set_crouching(false)
			is_sliding = false
			climb_state = ClimbState.CLIMBING
			_wedge_timer = 0.0
			_was_wedged = false
			velocity = Vector2.ZERO
			_jump_buffer = 0.0
			_is_pushing = false
			is_straining = false
			_pushed_body = null
			_floor_body = null
			if sfx != null:
				sfx.play("climb_grab", -6.0, randf_range(0.95, 1.06))

	if climb_state == ClimbState.CLIMBING:
		if active_zone == null:
			climb_state = ClimbState.NONE
		else:
			if dir != 0.0:
				facing = int(signf(dir))
			var up_active := climb_up or (jump_held and dir == 0.0)
			var v_dir := (-1.0 if up_active else 0.0) + (1.0 if want_down else 0.0)
			velocity = Vector2(dir * CLIMB_SPEED_X, v_dir * CLIMB_SPEED_Y)
			move_and_slide()
			_actual_speed_x = absf(velocity.x)

			# Jump cleanly off vine (when pressing Space with side/no-up, or explicit side jump)
			if Input.is_action_just_pressed("jump") and dir != 0.0 and not want_up:
				climb_state = ClimbState.NONE
				_climb_regrab_cooldown = 0.26
				velocity.y = -JUMP_VELOCITY * 0.90
				velocity.x = dir * MOVE_SPEED * 0.92
				_squash = Vector2(0.86, 1.15)
				if sfx != null:
					sfx.play_jump(_is_on_wood_surface())
			elif is_on_floor() and want_down:
				climb_state = ClimbState.NONE
				_climb_regrab_cooldown = 0.20
			else:
				var top_y := _get_climbable_top_y(active_zone)
				if up_active and global_position.y <= top_y + 10.0:
					climb_state = ClimbState.NONE
					_climb_regrab_cooldown = 0.28
					velocity = Vector2(float(facing) * 85.0, -250.0)
					if sfx != null:
						sfx.play("climb_effort", -7.5, randf_range(0.96, 1.08))

			_update_visual_and_dust(delta, false)
			return

	# --- 3. Normal Ground / Air / Push Locomotion ---
	var grav := get_gravity().y
	if grav <= 0.0:
		grav = GRAVITY
	if in_water:
		velocity.y += grav * 0.20 * delta
		velocity.y *= exp(-5.2 * delta)
		velocity.x *= exp(-4.0 * delta)
	else:
		var grav_mult := 1.0
		if velocity.y < -100.0 and not jump_held:
			grav_mult = 2.15
		elif absf(velocity.y) <= 60.0:
			grav_mult = 0.92
		elif velocity.y > 60.0:
			grav_mult = 1.18
		velocity.y += grav * grav_mult * delta
		velocity.y = clampf(velocity.y, -850.0, 850.0)

	var on_floor := is_on_floor()
	var is_wedged := (not on_floor) and (not in_water) and _wedge_timer >= 0.08
	var supported_ground := on_floor or is_wedged
	var just_landed_vy := _last_vy if (on_floor and not _was_on_floor and _last_vy > 100.0) else 0.0
	if on_floor:
		if not _was_on_floor and _last_vy > 120.0:
			var impact := clampf(_last_vy / 520.0, 0.22, 1.0)
			_squash = Vector2(1.0 + 0.14 * impact, 1.0 - 0.12 * impact)
			_land_pose_timer = 0.11 if impact > 0.35 else 0.0
			_spawn_dust(global_position + Vector2(0, FOOT_Y - 1.0), 6, 72.0 * impact)
			if sfx and _spawn_grace <= 0.0 and _land_cooldown <= 0.0 and _air_time >= 0.09 and _last_vy > 145.0:
				_land_cooldown = 0.24
				var vol := lerpf(-21.0, -11.0, clampf(impact, 0.0, 1.0))
				sfx.play("land", vol, randf_range(0.92, 1.08))
		_air_time = 0.0
		_coyote_timer = COYOTE_TIME
	elif is_wedged:
		_air_time = 0.0
		_coyote_timer = COYOTE_TIME
		_floor_body = null
	else:
		_air_time += delta
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_floor_body = null
	_was_on_floor = on_floor
	_was_wedged = is_wedged

	if dir != 0.0:
		facing = int(signf(dir))

	# Crouch entry / exit with ceiling clearance lock
	if on_floor and not in_water and want_crouch:
		if not is_crouching:
			_set_crouching(true)
			_squash = Vector2(1.10, 0.90)
			if absf(velocity.x) >= SLIDE_ENTRY_SPEED:
				is_sliding = true
				velocity.x = clampf(velocity.x * 1.06, -310.0, 310.0)
				_slide_dust_timer = 0.0
				_spawn_dust(global_position + Vector2(0.0, FOOT_Y - 1.0), 5, 48.0)
				if sfx != null:
					sfx.play("crouch_slide", -7.0, randf_range(0.94, 1.06))
	elif is_crouching:
		if _can_stand_up():
			_set_crouching(false)
			is_sliding = false

	# Check if pushing a movable prop or heavy obstacle ahead
	var probe := _find_push_target(dir) if ((supported_ground or in_water) and not is_crouching) else {}
	var forward_body: PhysicsBody2D = probe.get("body", null)
	var target_max_speed := MOVE_SPEED
	if is_crouching:
		target_max_speed = CROUCH_SPEED
	elif forward_body != null:
		if forward_body is RigidBody2D and ((forward_body as RigidBody2D).collision_layer & 4) != 0:
			target_max_speed = clampf(520.0 / (_push_mass(forward_body as RigidBody2D) + 1.4), 55.0, 230.0)
		else:
			target_max_speed = 42.0

	if is_sliding and on_floor:
		var fn := get_floor_normal()
		var slide_dir := signf(velocity.x)
		if fn.x * slide_dir > 0.10:
			velocity.x += fn.x * GRAVITY * 0.45 * delta
		velocity.x = move_toward(velocity.x, 0.0, SLIDE_DECEL * delta)
		_slide_dust_timer -= delta
		if _slide_dust_timer <= 0.0:
			_slide_dust_timer = 0.07
			_spawn_dust(global_position + Vector2(-slide_dir * 6.0, FOOT_Y - 1.0), 2, 26.0)
		if absf(velocity.x) <= CROUCH_SPEED * 1.05 or (dir != 0.0 and signf(dir) != slide_dir):
			is_sliding = false
	else:
		is_sliding = false
		var accel := (900.0 if is_crouching else 1550.0) if supported_ground else 520.0
		var decel := (1400.0 if is_crouching else 1800.0) if supported_ground else 140.0
		if dir != 0.0:
			velocity.x = move_toward(velocity.x, dir * target_max_speed, accel * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)

	if _jump_buffer > 0.0:
		if _coyote_timer > 0.0:
			if is_crouching and not _can_stand_up():
				_jump_buffer = 0.0
			else:
				_set_crouching(false)
				is_sliding = false
				velocity.y = -JUMP_VELOCITY
				_coyote_timer = 0.0
				_jump_buffer = 0.0
				_wedge_timer = 0.0
				_was_wedged = false
				if is_wedged or not _pinch_props.is_empty():
					for p_rb in _pinch_props:
						if is_instance_valid(p_rb):
							p_rb.sleeping = false
							var away := signf(p_rb.global_position.x - global_position.x)
							if absf(away) < 0.1:
								away = -float(facing)
							p_rb.apply_central_impulse(Vector2(away * p_rb.mass * 170.0, -p_rb.mass * 25.0))
					if _can_stand_up():
						global_position.y -= 4.0
				_squash = Vector2(0.86, 1.15)
				_land_pose_timer = 0.0
				_spawn_dust(global_position + Vector2(0, FOOT_Y - 1.0), 5, 58.0)
				if sfx:
					sfx.play_jump(_is_on_wood_surface())
		elif in_water and velocity.y > -35.0:
			velocity.y = -WATER_JUMP_VELOCITY
			_jump_buffer = 0.0
			_squash = Vector2(0.88, 1.12)
			_spawn_dust(global_position + Vector2(0, 12), 5, 65.0, Color(0.82, 0.96, 1.0, 0.8))
			if sfx:
				sfx.play("splash", -10.0, 1.25)

	_last_vy = velocity.y
	var prev_pos_x := global_position.x
	var prev_pos_y := global_position.y
	move_and_slide()
	var moved_x := absf(global_position.x - prev_pos_x)
	var moved_y := absf(global_position.y - prev_pos_y)
	_actual_speed_x = moved_x / maxf(0.0001, delta)

	# Detect stationary V-wedge / steep-notch pinch between adjacent bodies so player never freezes in jump_air
	var has_left_wall := false
	var has_right_wall := false
	var has_steep_support := false
	_pinch_props.clear()
	for wi in get_slide_collision_count():
		var wcol := get_slide_collision(wi)
		var wn := wcol.get_normal()
		if wn.x > 0.25:
			has_left_wall = true
		elif wn.x < -0.25:
			has_right_wall = true
		if wn.y < -0.30:
			has_steep_support = true
		var wobj: Object = wcol.get_collider()
		if wobj is RigidBody2D:
			var wrb := wobj as RigidBody2D
			if (wrb.collision_layer & 4) != 0 and not _pinch_props.has(wrb):
				_pinch_props.append(wrb)
	# Slide contacts can alternate between the two corners of a narrow gap.
	on_floor = is_on_floor()
	var stalled := moved_y <= 36.0 * delta and _last_vy >= -20.0
	if stalled and not on_floor and not in_water:
		has_left_wall = has_left_wall or test_move(global_transform, Vector2.LEFT * 2.0)
		has_right_wall = has_right_wall or test_move(global_transform, Vector2.RIGHT * 2.0)
	if not on_floor and not (has_left_wall and has_right_wall):
		if _wedge_timer <= 0.0:
			_pinch_props.clear()
	if in_water or on_floor or not stalled:
		_wedge_timer = 0.0
	elif (has_left_wall and has_right_wall) or has_steep_support:
		_wedge_timer = minf(1.0, _wedge_timer + delta)
	else:
		_wedge_timer = maxf(0.0, minf(_wedge_timer, 0.12) - delta)
	is_wedged = (not on_floor) and (not in_water) and _wedge_timer >= 0.08
	supported_ground = on_floor or is_wedged

	# Auto-catch nearby solid ledges while airborne near apex or falling
	if not is_on_floor() and not in_water and _ledge_cooldown <= 0.0 and velocity.y > -240.0:
		if _try_ledge_grab(dir, want_up, jump_held):
			_update_visual_and_dust(delta, false)
			return

	# Newtonian interaction: downward weight on tree trunk/raft + capped head bump + prop/heavy pushing
	var standing_body: PhysicsBody2D = null
	var slide_push_body: PhysicsBody2D = null
	var slide_contact_offset := Vector2.ZERO
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody2D:
			var rb: RigidBody2D = collider
			var normal := col.get_normal()
			var contact_offset := col.get_position() - rb.global_position
			if normal.y < -0.5:
				standing_body = rb
				rb.apply_impulse(Vector2(0.0, PLAYER_MASS * GRAVITY * delta), contact_offset)
				if just_landed_vy > 0.0:
					var land_imp := minf(PLAYER_MASS * just_landed_vy * 0.22, 150.0)
					rb.apply_impulse(Vector2(0.0, land_imp), contact_offset)
					just_landed_vy = 0.0
			elif normal.y > 0.5 and _last_vy < -40.0:
				var bump_imp := minf(PLAYER_MASS * absf(_last_vy) * 0.08, 55.0)
				rb.apply_impulse(Vector2(0.0, -bump_imp), contact_offset)
			elif rb != standing_body and rb != _floor_body and dir != 0.0:
				var is_heavy_rb := (rb.collision_layer & 4) == 0
				var min_nx := 0.18 if ((not is_heavy_rb) and (is_wedged or (has_left_wall and has_right_wall))) else 0.38
				var side_push := absf(normal.x) > min_nx and signf(dir) == -signf(normal.x)
				var sloped_block := is_heavy_rb and normal.y > 0.20 and normal.x * dir < -0.08
				if side_push or sloped_block:
					slide_push_body = rb
					slide_contact_offset = contact_offset
		elif collider is StaticBody2D:
			var sb: StaticBody2D = collider
			if (sb.collision_layer & 8) != 0:
				var normal := col.get_normal()
				if normal.y < -0.5:
					standing_body = sb
				elif sb != standing_body and sb != _floor_body and dir != 0.0 and absf(normal.x) > 0.38 and signf(dir) == -signf(normal.x):
					slide_push_body = sb
					slide_contact_offset = col.get_position() - sb.global_position

	_floor_body = standing_body if on_floor else null
	var candidate_body: PhysicsBody2D = slide_push_body if slide_push_body != null else forward_body
	if candidate_body == _floor_body:
		candidate_body = null
	_pushed_body = null if is_crouching else candidate_body
	var can_water_push := in_water and _pushed_body is RigidBody2D and ((_pushed_body as RigidBody2D).collision_layer & 4) != 0
	_is_pushing = (not is_crouching) and _pushed_body != null and dir != 0.0 and (supported_ground or can_water_push)

	if _is_pushing and is_instance_valid(_pushed_body):
		if slide_push_body == _pushed_body:
			_push_contact_offset = slide_contact_offset
		else:
			var hit_pt: Vector2 = probe.get("point", _pushed_body.global_position) as Vector2
			_push_contact_offset = hit_pt - _pushed_body.global_position

		var is_rigid := _pushed_body is RigidBody2D
		var is_prop := is_rigid and ((_pushed_body as RigidBody2D).collision_layer & 4) != 0
		if is_rigid:
			var rb := _pushed_body as RigidBody2D
			rb.sleeping = false
			if is_prop:
				if in_water and not on_floor:
					rb.apply_central_force(Vector2(signf(dir) * 1650.0, 0.0))
					is_straining = false
				else:
					var push_mass := _push_mass(rb)
					var push_speed := clampf(520.0 / (push_mass + 1.4), 55.0, 230.0)
					var target_vx := dir * push_speed
					if absf(velocity.x) > push_speed:
						velocity.x = move_toward(velocity.x, target_vx, 1900.0 * delta)

					var friction_comp := signf(dir) * push_mass * GRAVITY * 0.52
					var speed_drive := (target_vx - rb.linear_velocity.x) * (push_mass * 22.0 + 60.0)
					var force_x := clampf(friction_comp + speed_drive, -MAX_PUSH_FORCE, MAX_PUSH_FORCE)
					# Pushing from behind cannot pull a free-rolling cart back.
					if not rb.has_method("total_mass") or force_x * dir > 0.0:
						rb.apply_central_force(Vector2(force_x, 0.0))

					_push_dust_timer -= delta
					if absf(rb.linear_velocity.x) > 14.0 and _push_dust_timer <= 0.0:
						_push_dust_timer = 0.24
						_spawn_dust(global_position + Vector2(-facing * 8.0, FOOT_Y - 1.0), 2, 22.0)

					is_straining = _actual_speed_x < 14.0 and absf(rb.linear_velocity.x) < 14.0
			else:
				is_straining = true
				var strain_pulse := 0.65 + 0.35 * sin(_strain_time * 5.2 - PI * 0.5)
				rb.apply_force(Vector2(signf(dir) * HEAVY_STRAIN_FORCE * strain_pulse, 0.0), _push_contact_offset)
				velocity.x = move_toward(velocity.x, dir * 24.0, 1900.0 * delta)
		else:
			is_straining = true
			velocity.x = move_toward(velocity.x, dir * 24.0, 1900.0 * delta)

		if is_straining:
			_strain_time += delta
			var heave := 0.5 + 0.5 * sin(_strain_time * 5.2 - PI * 0.5)
			_strain_dust_timer -= delta
			if _strain_dust_timer <= 0.0:
				_strain_dust_timer = 0.34
				_spawn_dust(global_position + Vector2(-facing * 10.0, FOOT_Y - 1.0), 2, 24.0)
			if _strain_time >= 0.75 and _strain_effort_cooldown <= 0.0 and sfx != null and not sfx.is_voice_playing():
				_strain_effort_cooldown = randf_range(1.15, 1.45)
				sfx.play("climb_effort", -10.5, randf_range(0.88, 1.00))
			if is_rigid and not is_prop and sfx != null:
				sfx.set_loop_target("creak", 0.16 + 0.18 * heave, 0.80 + 0.08 * heave)
		else:
			_strain_time = 0.0
			_strain_dust_timer = 0.08
	else:
		is_straining = false
		_strain_time = 0.0
		_push_dust_timer = 0.04
		_strain_dust_timer = 0.08

	# Gentle pinch-relief assist when wedged and pressing Left/Right
	if _wedge_timer >= 0.12 and dir != 0.0 and moved_x < 0.45:
		if _is_pushing and _pushed_body is RigidBody2D and ((_pushed_body as RigidBody2D).collision_layer & 4) != 0:
			var prb := _pushed_body as RigidBody2D
			prb.sleeping = false
			prb.apply_central_force(Vector2(signf(dir) * MAX_PUSH_FORCE, 0.0))
		else:
			velocity.y = minf(velocity.y, -190.0)
			velocity.x = dir * 145.0
			for p_rb in _pinch_props:
				if is_instance_valid(p_rb):
					p_rb.sleeping = false
					var away := signf(p_rb.global_position.x - global_position.x)
					if absf(away) < 0.1:
						away = -signf(dir)
					p_rb.apply_central_impulse(Vector2(away * p_rb.mass * 90.0, 0.0))

	# Bridge brief probe gaps without applying any extra force to the prop.
	if _is_pushing:
		_push_pose_time = 0.09
		_push_pose_dir = dir
	elif dir != _push_pose_dir or not supported_ground or is_crouching:
		_push_pose_time = 0.0
	else:
		_push_pose_time = maxf(0.0, _push_pose_time - delta)
	_update_push_voice(delta)
	_update_visual_and_dust(delta, supported_ground)


func _update_push_voice(delta: float) -> void:
	if _push_pose_time <= 0.0:
		_push_duration = 0.0
		return
	if not _is_pushing or _push_duration >= 0.4:
		return
	# Speak only once per sustained push. Leave Grandpa's narration uninterrupted.
	_push_duration += delta
	if _push_duration < 0.4 or _push_voice_cooldown > 0.0:
		return
	if sfx == null or sfx.muted or sfx.is_voice_playing():
		return
	if is_straining:
		sfx.play_voice(STRAIN_LINE)
	else:
		sfx.play_voice(PUSH_LINES[_next_push_line])
		_next_push_line = (_next_push_line + 1) % PUSH_LINES.size()
	_push_voice_cooldown = 8.0


func _update_visual_and_dust(delta: float, grounded: bool) -> void:
	_squash = _squash.lerp(Vector2.ONE, minf(1.0, delta * 13.0))

	for idx in range(_dust.size() - 1, -1, -1):
		var d: Dictionary = _dust[idx]
		d["pos"] += d["vel"] * delta
		d["vel"] *= exp(-3.5 * delta)
		d["life"] -= delta
		if d["life"] <= 0.0:
			_dust.remove_at(idx)

	var sp := _get_sprite()
	if sp != null and sp.sprite_frames != null:
		if not _sprite_cached_base:
			_base_sprite_pos = sp.position
			_base_sprite_scale = sp.scale * SPRITE_MAGNIFICATION
			_sprite_cached_base = true

		sp.flip_h = facing < 0

		var anim := &"idle"
		# A moving box can carry the player without a single footstep.
		var stride_speed := minf(_actual_speed_x, absf(velocity.x))
		var spd_scale := 1.0
		var should_pause := false

		if climb_state == ClimbState.LEDGE_GRAB:
			anim = &"ledge_grab"
		elif climb_state == ClimbState.LEDGE_MANTLE:
			anim = &"ledge_mantle"
		elif climb_state == ClimbState.CLIMBING:
			anim = &"climb"
			var climb_spd := velocity.length()
			if climb_spd < 12.0:
				should_pause = true
			else:
				spd_scale = clampf(climb_spd / CLIMB_SPEED_Y, 0.55, 1.35)
		elif not grounded and not is_crouching:
			if velocity.y < -180.0:
				anim = &"jump_takeoff"
			elif velocity.y > 180.0:
				anim = &"fall"
			else:
				anim = &"jump_air"
		elif is_crouching:
			if is_sliding:
				anim = &"crouch_slide"
			elif stride_speed > 10.0:
				anim = &"crouch_walk"
				spd_scale = clampf(stride_speed / 85.0, 0.45, 1.35)
			else:
				anim = &"crouch_idle"
		elif _land_pose_timer > 0.0:
			anim = &"land"
		elif _is_pushing or _push_pose_time > 0.0:
			anim = &"push"
			if is_straining:
				should_pause = true
			elif _actual_speed_x < 10.0:
				should_pause = true
			else:
				spd_scale = clampf(_actual_speed_x / 95.0, 0.35, 1.45)
		elif stride_speed > 165.0:
			anim = &"run"
			spd_scale = clampf(stride_speed / 230.0, 0.78, 1.35)
		elif stride_speed > 12.0:
			anim = &"walk"
			spd_scale = clampf(stride_speed / 120.0, 0.50, 1.45)
		else:
			anim = &"idle"

		if sp.sprite_frames.has_animation(anim):
			if sp.animation != anim:
				sp.play(anim)
				_last_anim_step_key = ""
			sp.speed_scale = 0.0 if should_pause else spd_scale
			if should_pause:
				sp.pause()
				if anim == &"push":
					# Both boots are planted on the third push frame.
					sp.frame = 2
			elif not sp.is_playing():
				sp.play(anim)

		# Sync footstep / climb-step audio directly to contact frames
		var frame_idx := sp.frame
		var frame_key := "%s:%d" % [anim, frame_idx]
		if frame_key != _last_anim_step_key:
			_last_anim_step_key = frame_key
			if (anim == &"walk" and (frame_idx == 0 or frame_idx == 4)) or (anim == &"run" and (frame_idx == 0 or frame_idx == 3)):
				if grounded and _actual_speed_x > 14.0:
					_spawn_dust(global_position + Vector2(-facing * 5.0, FOOT_Y - 1.0), 2, 18.0)
					if sfx != null and not _is_pushing and _step_cooldown <= 0.0:
						_step_cooldown = 0.19
						var step_vol := lerpf(-26.0, -19.5, clampf(_actual_speed_x / MOVE_SPEED, 0.0, 1.0))
						sfx.play("step_wood" if _is_on_wood_surface() else "step", step_vol, randf_range(0.92, 1.08))
			elif anim == &"crouch_walk" and (frame_idx == 0 or frame_idx == 2):
				if grounded and _actual_speed_x > 10.0:
					if sfx != null and _step_cooldown <= 0.0:
						_step_cooldown = 0.24
						sfx.play("step_wood" if _is_on_wood_surface() else "step", -27.0, randf_range(0.90, 1.05))
			elif anim == &"climb" and climb_state == ClimbState.CLIMBING and not should_pause and (frame_idx == 0 or frame_idx == 2):
				_climb_pull_count += 1
				if sfx != null:
					sfx.play("climb_step", -9.5, randf_range(0.92, 1.10))
					if velocity.y < -20.0 and _climb_pull_count % 3 == 0:
						sfx.play("climb_effort", -10.0, randf_range(0.95, 1.07))

		if anim == &"idle" and grounded:
			_idle_seconds += delta
			_idle_material.set_shader_parameter("idle_seconds", _idle_seconds)
			sp.material = _idle_material
		elif sp.material == _idle_material and _idle_seconds > 0.0:
			sp.material = pose_material
			if pose_material:
				pose_material.set_shader_parameter("idle_seconds", -1.0)
			_idle_seconds = 0.0

		var sy := _squash.y
		var sx := _squash.x
		# Keep the painted stance intact and breathe from the foot pivot.
		if anim == &"push" and should_pause and is_straining:
			sy *= 1.0 - 0.015 * (1.0 - cos(_strain_time * 5.2))
		var dy_from_foot := _base_sprite_pos.y - FOOT_Y
		sp.position = Vector2(_base_sprite_pos.x, FOOT_Y + dy_from_foot * sy)
		sp.scale = Vector2(_base_sprite_scale.x * sx, _base_sprite_scale.y * sy)
		sp.rotation = 0.0

	var has_dust := not _dust.is_empty()
	var shadow_vis := grounded and climb_state == ClimbState.NONE
	if has_dust or _had_dust or shadow_vis != _last_shadow_vis:
		_had_dust = has_dust
		_last_shadow_vis = shadow_vis
		queue_redraw()


func _draw() -> void:
	if drowned:
		# Anchor bubbles in the water so they rise independently of Ali.
		for i in 8:
			var age := _sink_time - i * 0.105
			if age < 0.0 or age > 0.85:
				continue
			var offset := Vector2(facing * 10.0 + sin(age * 7.0 + i) * 4.0, -16.0 + i * 3.0 - age * 56.0)
			var center := to_local(_sink_origin + offset)
			var radius := 1.3 + (i % 3) * 0.65
			var alpha := 0.85 - age
			draw_arc(center, radius, 0.0, TAU, 14, Color(0.7, 0.96, 1.0, alpha), 0.8, true)
			draw_circle(center - Vector2.ONE * radius * 0.4, 0.65, Color(1, 1, 1, alpha))
		return
	# World-space dust puffs
	for d in _dust:
		var lp := to_local(d["pos"])
		var alpha := clampf(d["life"] / d["max_life"], 0.0, 1.0)
		var col: Color = d["col"]
		col.a *= alpha
		draw_circle(lp, d["r"] * (0.6 + 0.5 * alpha), col)

	# Grounded contact shadow
	if Engine.is_editor_hint() or (is_on_floor() and climb_state == ClimbState.NONE):
		draw_set_transform(Vector2(0.0, FOOT_Y - 0.5), 0.0, Vector2(1.45, 0.38))
		draw_circle(Vector2.ZERO, 10.0, Color(0.06, 0.10, 0.07, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
