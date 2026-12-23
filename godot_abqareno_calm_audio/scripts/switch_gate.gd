@tool
class_name SwitchAndGate
extends Node2D

@export var required_mass: float = 4.0
@export var gate_open_offset_y: float = -155.0

var sfx: SfxManager = null
var is_pressed: bool = false
var current_mass: float = 0.0

var _switch_area: Area2D = null
var _gate_body: AnimatableBody2D = null
var _drawn_gate_y: float = INF
var _gate_closed_y: float = 345.0
var _overlapping: Array[RigidBody2D] = []
var _lock_cooldown: float = 0.0
var _last_state_key: String = ""
var _sw_col_size: Vector2 = Vector2(100, 30)
var _gate_col_size: Vector2 = Vector2(26, 160)
var _sizes_cached: bool = false


func _resolve_children() -> void:
	if _switch_area == null:
		_switch_area = get_node_or_null("SwitchArea") as Area2D
	if _gate_body == null:
		_gate_body = get_node_or_null("GateBody") as AnimatableBody2D


func _get_child_box_size(parent: Node, fallback: Vector2) -> Vector2:
	if parent == null:
		return fallback
	for child in parent.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return fallback


func _ready() -> void:
	_resolve_children()
	_sw_col_size = _get_child_box_size(_switch_area, Vector2(100, 30))
	_gate_col_size = _get_child_box_size(_gate_body, Vector2(26, 160))
	_sizes_cached = true
	if _gate_body != null:
		_gate_closed_y = _gate_body.position.y
	if not Engine.is_editor_hint():
		set_process(false)
		if _switch_area != null:
			_switch_area.body_entered.connect(_on_body_entered)
			_switch_area.body_exited.connect(_on_body_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_resolve_children()
		var sw_p := _switch_area.position if _switch_area != null else Vector2.ZERO
		var g_p := _gate_body.position if _gate_body != null else Vector2.ZERO
		var sw_s := _get_child_box_size(_switch_area, Vector2(100, 30))
		var g_s := _get_child_box_size(_gate_body, Vector2(26, 160))
		var key := "%s|%s|%s|%s" % [sw_p, g_p, sw_s, g_s]
		if key != _last_state_key:
			_last_state_key = key
			queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is RigidBody2D:
		var rb: RigidBody2D = body
		if not _overlapping.has(rb):
			_overlapping.append(rb)


func _on_body_exited(body: Node2D) -> void:
	if body is RigidBody2D:
		_overlapping.erase(body)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _gate_body == null:
		return
	var total := 0.0
	for i in range(_overlapping.size() - 1, -1, -1):
		var rb := _overlapping[i]
		if not is_instance_valid(rb):
			_overlapping.remove_at(i)
		else:
			total += rb.mass
	current_mass = total

	_lock_cooldown = maxf(0.0, _lock_cooldown - delta)
	var prev_pressed := is_pressed
	var now_pressed := current_mass >= required_mass
	if now_pressed and not prev_pressed and _lock_cooldown <= 0.0 and sfx:
		_lock_cooldown = 0.45
		var sw_pos := _switch_area.global_position if _switch_area != null else global_position
		sfx.play_at("switch_lock", sw_pos, -3.0)
	is_pressed = now_pressed

	var target_y := _gate_closed_y + (gate_open_offset_y if is_pressed else 0.0)
	var prev_y := _gate_body.position.y
	var next_y := move_toward(prev_y, target_y, 220.0 * delta)

	var move_dist := absf(next_y - prev_y)
	_gate_body.position.y = next_y
	if move_dist > 0.25 and sfx != null:
		var intensity := clampf(move_dist / (220.0 * maxf(delta, 0.001)), 0.0, 1.0)
		sfx.set_loop_target_at("gate_grind", _gate_body.global_position, intensity, 1.0)

	# Physics sync can defer the new transform until the next tick.
	if is_pressed != prev_pressed or not is_equal_approx(_drawn_gate_y, prev_y) or move_dist > 0.0:
		queue_redraw()


func _draw() -> void:
	_resolve_children()
	var sw_area_pos := _switch_area.position if _switch_area != null else Vector2(620, 679)
	var sw_col_size := _sw_col_size if (not Engine.is_editor_hint() and _sizes_cached) else _get_child_box_size(_switch_area, Vector2(100, 30))
	var plate_pos := sw_area_pos + Vector2(0.0, 8.0)
	var plate_size := Vector2(sw_col_size.x, 14.0)

	var g_pos := _gate_body.position if _gate_body != null else Vector2(1055, 345)
	_drawn_gate_y = g_pos.y
	var g_size := _gate_col_size if (not Engine.is_editor_hint() and _sizes_cached) else _get_child_box_size(_gate_body, Vector2(26, 160))

	var rune_col := Color("#fde047") if is_pressed else Color("#f59e0b")
	var wire_col := Color(0.55, 0.92, 0.55, 0.55) if is_pressed else Color(0.95, 0.68, 0.30, 0.28)
	draw_dashed_line(plate_pos, g_pos, wire_col, 2.4, 8.0)

	var pad_offset := 4.0 if is_pressed else 0.0
	var sw_rect := Rect2(plate_pos - plate_size * 0.5 + Vector2(0, pad_offset), plate_size)
	draw_rect(sw_rect, Color("#57605a"), true)
	draw_rect(Rect2(sw_rect.position.x + 8.0, sw_rect.position.y + 3.0, sw_rect.size.x - 16.0, 4.0), rune_col, true)
	draw_rect(sw_rect, Color("#2b302d"), false, 2.2)

	var g_rect := Rect2(g_pos - g_size * 0.5, g_size)
	draw_rect(g_rect, Color("#4b534d"), true)
	draw_rect(Rect2(g_rect.position.x + 3.0, g_rect.position.y + 3.0, g_size.x - 6.0, g_size.y - 6.0), Color("#3b423d"), true)
	draw_rect(Rect2(g_pos.x - 3.5, g_rect.position.y + 12.0, 7.0, g_size.y - 24.0), rune_col, true)
	draw_rect(Rect2(g_rect.position.x, g_rect.position.y, g_size.x, 7.0), Color("#4e7a3c"), true)
	draw_rect(g_rect, Color("#262b27"), false, 2.2)
