extends Control

# InputEventScreenDrag positions are already in the stretched viewport's units.
const ENGAGE := 40.0
const RELEASE := 18.0
const CONFIRM_SECONDS := 0.05
const JUMP_RADIUS := 64.0
var player: AbqarenoPlayer
var button_zones: Array[Control] = []
var origins := {}
var axes := {}
var offsets := {}
var pending_time := {}
var arrows := Node2D.new()

func _ready() -> void:
	arrows.z_index = 1
	arrows.draw.connect(_draw_arrows)
	add_child(arrows, false, Node.INTERNAL_MODE_BACK)
	process_physics_priority = -1 # Resolve held touches before player movement.
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	_clear()
	var viewport := get_viewport()
	var full := viewport.get_visible_rect()
	var safe := full
	if OS.has_feature("mobile"):
		var display := Rect2(DisplayServer.get_display_safe_area())
		if display.has_area():
			safe = full.intersection(viewport.get_screen_transform().affine_inverse() * display)
	if safe.has_area():
		offset_left = safe.position.x
		offset_top = safe.position.y
		offset_right = safe.end.x - full.end.x
		offset_bottom = safe.end.y - full.end.y

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_clear()

func _clear() -> void:
	arrows.hide()
	origins.clear()
	axes.clear()
	offsets.clear()
	pending_time.clear()
	if is_instance_valid(player):
		player.swipe = Vector2i.ZERO

func _input(event: InputEvent) -> void:
	if player.is_dead:
		_clear()
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			origins.erase(event.index)
			arrows.visible = not origins.is_empty()
			arrows.queue_redraw()
			axes.erase(event.index)
			offsets.erase(event.index)
			pending_time.erase(event.index)
			_merge()
			return
		for zone in button_zones:
			if zone.is_visible_in_tree() and zone.get_global_rect().has_point(event.position):
				return
		origins[event.index] = event.position
		arrows.show()
		arrows.queue_redraw()
		axes[event.index] = Vector2i.ZERO
		offsets[event.index] = Vector2.ZERO
		pending_time[event.index] = 0.0
	elif event is InputEventScreenDrag and origins.has(event.index):
		var delta: Vector2 = event.position - origins[event.index]
		offsets[event.index] = delta
		arrows.queue_redraw()
		var axis: Vector2i = axes[event.index]
		# Jump immediately, even while the horizontal intent is uncertain.
		var threshold := RELEASE if axis.y else maxf(ENGAGE, absf(delta.x) * 0.52)
		axis.y = int(signf(delta.y)) if absf(delta.y) >= threshold else 0
		axes[event.index] = axis
		_update_horizontal(event.index, 0.0)
		_merge()

func _physics_process(delta: float) -> void:
	if axes.is_empty():
		return
	if player.is_dead:
		_clear()
		return
	# A stationary finger sends no drag events while held.
	for index in axes:
		_update_horizontal(index, delta)
	_merge()

func _update_horizontal(index: int, delta: float) -> void:
	var offset: Vector2 = offsets[index]
	var axis: Vector2i = axes[index]
	var direction := int(signf(offset.x))
	var airborne := not player.is_on_floor() and not player.in_water and player.climb_state == AbqarenoPlayer.ClimbState.NONE
	# Keep the current horizontal direction (including straight up) inside the ring.
	# Returning inside also cancels a partially confirmed turn.
	if airborne and offset.length_squared() <= JUMP_RADIUS * JUMP_RADIUS:
		pending_time[index] = 0.0
		return
	# A mostly vertical drag outside the ring should not reverse a running jump.
	var reversing := airborne and axis.x != 0 and direction != axis.x
	var threshold := maxf(ENGAGE, absf(offset.y) * (0.70 if reversing else 0.52))
	if axis.x != 0 and not airborne and offset.x * axis.x < RELEASE:
		axis.x = 0
	# Signed time resets on drift back to neutral or a change of direction.
	var held: float = pending_time[index]
	if direction == axis.x or absf(offset.x) < threshold:
		held = 0.0
	else:
		held = direction * (maxf(0.0, held * direction) + delta)
		if absf(held) >= CONFIRM_SECONDS:
			axis.x = direction
			held = 0.0
	pending_time[index] = held
	if axes[index] != axis:
		arrows.queue_redraw()
	axes[index] = axis

func _merge() -> void:
	var combined := Vector2i.ZERO
	for axis in axes.values():
		combined += Vector2i(axis)
	combined = combined.sign()
	if combined.y < 0 and player.swipe.y >= 0:
		player.request_jump()
	player.swipe = combined

func _arrow_direction(index: int) -> Vector2:
	var axis := Vector2(axes[index])
	if axis != Vector2.ZERO:
		return axis.normalized()
	var offset: Vector2 = offsets[index]
	return offset.normalized() if offset.length() > 10.0 else Vector2.UP

func _draw_arrows() -> void:
	for index in origins:
		var start := arrows.to_local(origins[index])
		var direction := _arrow_direction(index)
		var length := clampf(Vector2(offsets[index]).length() + 45.0, 82.0, 155.0)
		var tip := start + direction * length
		var base := tip - direction * 23.0
		var wing := direction.orthogonal() * 18.0
		var head := PackedVector2Array([base + wing, tip, base - wing])
		var gold := Color("#ffe27a")
		var ink := Color("#102e35")
		arrows.draw_circle(start, JUMP_RADIUS, Color("#102e3544"), true, -1, true)
		arrows.draw_circle(start, JUMP_RADIUS, Color("#102e35aa"), false, 6, true)
		arrows.draw_circle(start, JUMP_RADIUS, gold, false, 2.5, true)
		arrows.draw_circle(start, 10, ink, true, -1, true)
		arrows.draw_circle(start, 7, gold, true, -1, true)
		for stroke in [[28.0, Color("#ffbe3938")], [15.0, ink], [9.0, gold], [3.0, Color.WHITE]]:
			arrows.draw_line(start + direction * 13.0, tip, stroke[1], stroke[0], true)
			arrows.draw_polyline(head, stroke[1], stroke[0], true)
