extends Control

# InputEventScreenDrag positions are already in the stretched viewport's units.
const JOY_SIZE := 136
const JOY_RADIUS := 64.0
const JOY_KNOB_RADIUS := 26.0
const JOY_MAX_TRAVEL := 38.0
const JOY_DEADZONE := 13.0
const JOY_VERT_DEADZONE := 28.0
const JOY_MARGIN_X := 28
const JOY_MARGIN_Y := 22
const JUMP_SIZE := 114
const SEC_SIZE := 72
const ACT_GAP := 12
const ACT_MARGIN_X := 28
const ACT_MARGIN_Y := 22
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
var _btn_left := false
var _btn_right := false
var _btn_up := false
var _btn_down := false
var _joy_up := false
var _joy_down := false
var _dpad_touch_idx := -1
var _joy_offset := Vector2.ZERO
var _pad_left: Control
var _pad_right: VBoxContainer

func _ready() -> void:
	arrows.z_index = 1
	arrows.draw.connect(_draw_arrows)
	add_child(arrows, false, Node.INTERNAL_MODE_BACK)
	_build_touch_buttons()
	process_physics_priority = -1 # Resolve held touches before player movement.
	get_viewport().size_changed.connect(_layout)
	_layout()

func _make_circle_btn(direction: Vector2, btn_size: int, label: String, on_down: Callable, on_up: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = label
	b.draw.connect(func():
		var center := b.size * 0.5
		var r := minf(b.size.x, b.size.y) * 0.5 - 3.0
		var scale_f := float(btn_size) / 114.0
		# Subtle cyan inner halo matching the Last Survivor action button
		b.draw_circle(center, r - 3.0, Color(0.06, 0.56, 0.68, 0.22))
		# Crisp white double-chevron icon
		for offset_i: float in [-6.5, 5.5]:
			var c: Vector2 = center + direction * (offset_i * scale_f)
			var tip: Vector2 = c + direction * (10.0 * scale_f)
			var back: Vector2 = c - direction * (4.0 * scale_f)
			var side: Vector2 = direction.orthogonal() * (13.0 * scale_f)
			b.draw_polyline(PackedVector2Array([back - side, tip, back + side]), Color.WHITE, maxf(3.0, 4.2 * scale_f), false)
	)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2.ONE * btn_size
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.16, 0.23, 0.86)
	sb.border_color = Color(0.98, 0.82, 0.36, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(btn_size / 2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sb_down := sb.duplicate()
	sb_down.bg_color = Color(0.09, 0.42, 0.52, 0.92)
	sb_down.border_color = Color(1.0, 0.92, 0.58, 1.0)
	b.add_theme_stylebox_override("pressed", sb_down)
	b.button_down.connect(on_down)
	b.button_up.connect(on_up)
	return b

func _draw_dpad() -> void:
	if _pad_left == null:
		return
	var center := _pad_left.size * 0.5
	var active := _dpad_touch_idx != -1
	# Translucent circular joystick base + crisp frosted ring
	_pad_left.draw_circle(center, JOY_RADIUS, Color(0.05, 0.12, 0.18, 0.30 if active else 0.22))
	_pad_left.draw_arc(center, JOY_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.72 if active else 0.50), 2.2, true)
	# Floating frosted thumb knob
	var knob_pos := center + _joy_offset
	_pad_left.draw_circle(knob_pos, JOY_KNOB_RADIUS, Color(1.0, 1.0, 1.0, 0.74 if active else 0.62))
	_pad_left.draw_arc(knob_pos, JOY_KNOB_RADIUS, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.94), 1.8, true)

func _update_dpad_pos(global_pos: Vector2) -> void:
	if _pad_left == null:
		return
	var center := _pad_left.get_global_rect().get_center()
	var delta := global_pos - center
	if delta.length() > JOY_MAX_TRAVEL:
		delta = delta.normalized() * JOY_MAX_TRAVEL
	_joy_offset = delta
	_btn_left = delta.x < -JOY_DEADZONE
	_btn_right = delta.x > JOY_DEADZONE
	_joy_up = delta.y < -JOY_VERT_DEADZONE and absf(delta.y) > absf(delta.x) * 0.85
	_joy_down = delta.y > JOY_VERT_DEADZONE and absf(delta.y) > absf(delta.x) * 0.75
	_pad_left.queue_redraw()
	_merge()

func _build_touch_buttons() -> void:
	# Bottom-left floating virtual joystick
	_pad_left = Control.new()
	_pad_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_pad_left.offset_left = JOY_MARGIN_X
	_pad_left.offset_top = -JOY_MARGIN_Y - JOY_SIZE
	_pad_left.offset_right = JOY_MARGIN_X + JOY_SIZE
	_pad_left.offset_bottom = -JOY_MARGIN_Y
	_pad_left.draw.connect(_draw_dpad)
	add_child(_pad_left)
	button_zones.append(_pad_left)

	# Bottom-right stacked secondary (Down/Crouch) above primary (JUMP)
	_pad_right = VBoxContainer.new()
	_pad_right.alignment = BoxContainer.ALIGNMENT_END
	_pad_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_pad_right.offset_left = -ACT_MARGIN_X - JUMP_SIZE
	_pad_right.offset_top = -ACT_MARGIN_Y - JUMP_SIZE - ACT_GAP - SEC_SIZE
	_pad_right.offset_right = -ACT_MARGIN_X
	_pad_right.offset_bottom = -ACT_MARGIN_Y
	_pad_right.add_theme_constant_override("separation", ACT_GAP)
	_pad_right.add_child(_make_circle_btn(Vector2.DOWN, SEC_SIZE, LocaleManager.tr_pair("تحت", "Down"), func(): _btn_down = true; _merge(), func(): _btn_down = false; _merge()))
	_pad_right.add_child(_make_circle_btn(Vector2.UP, JUMP_SIZE, LocaleManager.tr_pair("نط", "Jump"), func(): _btn_up = true; _merge(), func(): _btn_up = false; _merge()))
	add_child(_pad_right)
	button_zones.append(_pad_right)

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
	_btn_left = false
	_btn_right = false
	_btn_up = false
	_btn_down = false
	_joy_up = false
	_joy_down = false
	_dpad_touch_idx = -1
	_joy_offset = Vector2.ZERO
	if _pad_left != null:
		_pad_left.queue_redraw()
	if is_instance_valid(player):
		player.swipe = Vector2i.ZERO

func _input(event: InputEvent) -> void:
	if player.is_dead:
		_clear()
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if event.index == _dpad_touch_idx:
				_dpad_touch_idx = -1
				_btn_left = false
				_btn_right = false
				_joy_up = false
				_joy_down = false
				_joy_offset = Vector2.ZERO
				if _pad_left != null:
					_pad_left.queue_redraw()
				_merge()
				return
			origins.erase(event.index)
			arrows.visible = not origins.is_empty()
			arrows.queue_redraw()
			axes.erase(event.index)
			offsets.erase(event.index)
			pending_time.erase(event.index)
			_merge()
			return
		if _pad_left != null and _pad_left.is_visible_in_tree() and _pad_left.get_global_rect().grow(16.0).has_point(event.position):
			_dpad_touch_idx = event.index
			_update_dpad_pos(event.position)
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
	elif event is InputEventScreenDrag:
		if event.index == _dpad_touch_idx:
			_update_dpad_pos(event.position)
			return
		if not origins.has(event.index):
			return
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
	if not is_instance_valid(player):
		return
	var combined := Vector2i.ZERO
	for axis in axes.values():
		combined += Vector2i(axis)
	if _btn_left:
		combined.x -= 1
	if _btn_right:
		combined.x += 1
	if _btn_up or _joy_up:
		combined.y -= 1
	if _btn_down or _joy_down:
		combined.y += 1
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
