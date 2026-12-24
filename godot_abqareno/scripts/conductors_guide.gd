class_name ConductorsGuide
extends Node2D
## «الطريق المقطوع» — conductors & insulators.
## Salim already pushed the wooden box into the broken circuit and the door
## stayed shut. The player pulls boxes out (hold E / touch button) and pushes
## another material in: wood and rubber insulate, metal conducts, the cables
## light up and the electric door opens.

const GAP_X := 830.0
const FLOOR_Y := 545.0
const BOX_Y := 516.0

const INTRO_DIALOGUE: Array = [
	["سليم", "إيه ده! ما أنا وصلت الطرفين أهو!"],
	["علي", "يمكن المشكلة في الصندوق نفسه؟"],
	["الجد حكيم", "مش كل المواد بتسمح للتيار الكهربائي إنه يعدي خلالها يا علي."],
]
const SUCCESS_DIALOGUE: Array = [
	["سليم", "يا سلام عليك يا عبقري! طب ما كنت تقول من الأول!"],
]

var sfx: Node = null
var door_open: bool = false
var powered: bool = false
var current_material: String = ""

var _player: CharacterBody2D = null
var _boxes: Array = []
var _door: AnimatableBody2D = null
var _door_sprite: Sprite2D = null
var _door_closed_y: float = 0.0
var _salim: Sprite2D = null
var _time: float = 0.0
var _intro_done: bool = false
var _rubber_tried: bool = false
var _settle_time: float = 0.0
var _candidate: String = ""
var _pull_touch: bool = false
var _pulled_box: RigidBody2D = null
var _pull_side: float = 1.0

var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _dialogue_panel: PanelContainer = null
var _dialogue_name: Label = null
var _dialogue_text: Label = null
var _goal_label: Label = null


func _ready() -> void:
	z_index = 5
	var parent := get_parent()
	_player = parent.get_node_or_null("Player") as CharacterBody2D
	_door = parent.get_node_or_null("ElectricDoor") as AnimatableBody2D
	if _door != null:
		_door_closed_y = _door.global_position.y
		_door_sprite = _door.get_node_or_null("Sprite2D") as Sprite2D
	_salim = parent.get_node_or_null("Salim") as Sprite2D
	for kind in ["WoodBox", "MetalBox", "RubberBox"]:
		var b := parent.get_node_or_null(kind)
		if b != null:
			_boxes.append(b)
	_build_hud()
	_set_goal("الهدف: الباب الكهربائي مقفول… جرّب مادة تانية توصل الطرفين!")
	# Salim's wooden box is already in the gap; play his scene shortly in.
	get_tree().create_timer(0.7).timeout.connect(_start_intro)


func _start_intro() -> void:
	if _intro_done:
		return
	_intro_done = true
	_queue_dialogue(INTRO_DIALOGUE)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)

	# Objective banner (same style as the chemistry guide).
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -330.0
	panel.offset_top = -92.0
	panel.offset_right = 330.0
	panel.offset_bottom = -46.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.15, 0.19, 0.88), Color("#f4c24d")))
	layer.add_child(panel)
	_goal_label = Label.new()
	_goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal_label.text_direction = Control.TEXT_DIRECTION_RTL
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.add_theme_font_size_override("font_size", 18)
	_goal_label.add_theme_color_override("font_color", Color("#fef08a"))
	panel.add_child(_goal_label)

	# Dialogue panel above the objective banner.
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_dialogue_panel.offset_left = -330.0
	_dialogue_panel.offset_top = 118.0
	_dialogue_panel.offset_right = 330.0
	_dialogue_panel.offset_bottom = 190.0
	_dialogue_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.14, 0.20, 0.94), Color("#fef08a")))
	_dialogue_panel.visible = false
	layer.add_child(_dialogue_panel)
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	_dialogue_panel.add_child(vbox)
	_dialogue_name = Label.new()
	_dialogue_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_name.text_direction = Control.TEXT_DIRECTION_RTL
	_dialogue_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_name.add_theme_font_size_override("font_size", 17)
	_dialogue_name.add_theme_color_override("font_color", Color("#f4c24d"))
	vbox.add_child(_dialogue_name)
	_dialogue_text = Label.new()
	_dialogue_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_text.text_direction = Control.TEXT_DIRECTION_RTL
	_dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.add_theme_font_size_override("font_size", 21)
	_dialogue_text.add_theme_color_override("font_color", Color("#fff5dc"))
	vbox.add_child(_dialogue_text)

	# Touch pull button (keyboard: hold E, the existing "grab" action).
	var pull_btn := Button.new()
	pull_btn.text = "✋ اسحب"
	pull_btn.custom_minimum_size = Vector2(104, 52)
	pull_btn.focus_mode = Control.FOCUS_NONE
	pull_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pull_btn.offset_left = -124.0
	pull_btn.offset_top = -172.0
	pull_btn.offset_right = -20.0
	pull_btn.offset_bottom = -120.0
	pull_btn.add_theme_font_size_override("font_size", 20)
	pull_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.14, 0.36, 0.28, 0.90), Color(1, 1, 1, 0.3)))
	pull_btn.add_theme_stylebox_override("pressed", _panel_style(Color(0.20, 0.48, 0.38, 0.95), Color("#fef08a")))
	pull_btn.button_down.connect(func() -> void: _pull_touch = true)
	pull_btn.button_up.connect(func() -> void: _pull_touch = false)
	layer.add_child(pull_btn)


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _set_goal(text: String) -> void:
	if _goal_label != null and _goal_label.text != text:
		_goal_label.text = text


func _queue_dialogue(lines: Array) -> void:
	for line in lines:
		_dialogue_queue.append(line)
	if _dialogue_timer <= 0.0:
		_next_dialogue_line()


func _next_dialogue_line() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_timer = 0.0
		if _dialogue_panel != null:
			_dialogue_panel.visible = false
		return
	var line: Array = _dialogue_queue.pop_front()
	_dialogue_name.text = String(line[0])
	_dialogue_text.text = String(line[1])
	_dialogue_panel.visible = true
	_dialogue_timer = 3.6


func _process(delta: float) -> void:
	_time += delta
	if _dialogue_timer > 0.0:
		_dialogue_timer -= delta
		if _dialogue_timer <= 0.0 or Input.is_action_just_pressed("grab"):
			_next_dialogue_line()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_update_pull(delta)
	_update_circuit(delta)


# --- Pull mechanic: hold E (or the touch button) near a box to drag it. ---
func _update_pull(_delta: float) -> void:
	var want_pull := Input.is_action_pressed("grab") or _pull_touch
	if not want_pull or _player == null or door_open:
		_pulled_box = null
		return
	if _pulled_box == null or not is_instance_valid(_pulled_box):
		var best: RigidBody2D = null
		var best_dist := 110.0
		for b in _boxes:
			var d := absf((b as Node2D).global_position.x - _player.global_position.x)
			if d < best_dist and absf((b as Node2D).global_position.y - BOX_Y) < 70.0:
				best_dist = d
				best = b
		_pulled_box = best
		if best != null:
			# Keep the box on the side it was grabbed from, so walking
			# backwards drags it along instead of through Ali.
			_pull_side = signf(best.global_position.x - _player.global_position.x)
			if _pull_side == 0.0:
				_pull_side = 1.0
	if _pulled_box == null:
		return
	var target := Vector2(_player.global_position.x + _pull_side * 58.0, BOX_Y)
	var to_target := target - _pulled_box.global_position
	_pulled_box.sleeping = false
	_pulled_box.linear_velocity = Vector2(
		clampf(to_target.x * 7.0, -190.0, 190.0),
		clampf(to_target.y * 7.0, -120.0, 120.0))


# --- Circuit state: which material (if any) bridges the two terminals. ---
func _box_in_gap() -> RigidBody2D:
	for b in _boxes:
		var pos := (b as Node2D).global_position
		if absf(pos.x - GAP_X) < 30.0 and absf(pos.y - BOX_Y) < 34.0:
			return b
	return null


func _update_circuit(delta: float) -> void:
	if door_open:
		return
	var in_gap := _box_in_gap()
	var kind := String(in_gap.get("material_kind")) if in_gap != null else ""
	if kind != _candidate:
		_candidate = kind
		_settle_time = 0.0
		return
	if kind == "" or kind == current_material:
		return
	_settle_time += delta
	if _settle_time < 0.45:
		return
	# A new material has settled between the terminals.
	current_material = kind
	if bool(in_gap.get("conducts")):
		_on_conductor_connected()
	else:
		_on_insulator_connected(kind)


func _on_insulator_connected(kind: String) -> void:
	powered = false
	if sfx != null and sfx.has_method("play"):
		sfx.play("dull_thud", -6.0, 0.9)
	if kind == "rubber" and not _rubber_tried:
		_rubber_tried = true
		_queue_dialogue([["الجد حكيم", "المطاط عازل برضه يا علي… التيار مش هيعدي. جرّب مادة تانية!"]])
	_set_goal("لسه مقفول! المادة دي عازلة… اسحب الصندوق بـ E وجرّب غيره.")


func _on_conductor_connected() -> void:
	powered = true
	door_open = true
	if sfx != null and sfx.has_method("play"):
		sfx.play("switch_lock", -3.0, 1.05)
		sfx.play("checkpoint_ignite", -5.0, 1.1)
	if _salim != null:
		_salim.texture = preload("res://assets/conductors/salim_cheer.png")
	_dialogue_queue.clear()
	_dialogue_timer = 0.0
	_queue_dialogue(SUCCESS_DIALOGUE)
	_set_goal("التيار عدى والباب اتفتح! ادخل من الباب يا علي ⚡")
	# Slide the electric door up into its arch and drop its collision.
	if _door != null:
		var shape := _door.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape != null:
			shape.set_deferred("disabled", true)
		var tween := create_tween()
		tween.tween_property(_door, "global_position:y", _door_closed_y - 205.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if sfx != null and sfx.has_method("set_loop_target"):
			sfx.set_loop_target("gate_grind", 0.8, 1.0)
			tween.tween_callback(func() -> void:
				if sfx != null and sfx.has_method("set_loop_target"):
					sfx.set_loop_target("gate_grind", 0.0, 1.0))


# --- Drawing: cables, current flow, feedback marks, shadows. ---
func _cable_points() -> Array:
	var left := [Vector2(168, 520), Vector2(300, 548), Vector2(520, 552), Vector2(700, 548), Vector2(762, 528)]
	var right := [Vector2(898, 528), Vector2(990, 550), Vector2(1075, 548), Vector2(1148, 528)]
	return [left, right]


func _draw() -> void:
	# Soft shadows under the standing characters and generator.
	for entry in [[245.0, 52.0], [465.0, 58.0], [105.0, 84.0]]:
		draw_set_transform(Vector2(entry[0], FLOOR_Y + 4.0), 0.0, Vector2(1.0, 0.20))
		draw_circle(Vector2.ZERO, entry[1], Color(0.05, 0.04, 0.03, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Heavy insulated cables along the floor.
	for pts in _cable_points():
		var arr := PackedVector2Array(pts)
		draw_polyline(arr, Color(0.08, 0.09, 0.11, 0.55), 9.0, true)
		draw_polyline(arr, Color("#23272e"), 6.0, true)
		draw_polyline(arr, Color(0.45, 0.50, 0.55, 0.5), 1.6, true)

	if powered:
		# Glowing current pulses racing along both cables and through the box.
		for pts in _cable_points():
			draw_polyline(PackedVector2Array(pts), Color(1.0, 0.80, 0.25, 0.35), 7.0, true)
			_draw_pulses(pts)
		draw_line(Vector2(798, 516), Vector2(862, 516), Color(1.0, 0.85, 0.30, 0.8), 4.0, true)
		for i in 7:
			var t := fposmod(_time * 0.9 + float(i) / 7.0, 1.0)
			var p := Vector2(lerpf(800.0, 860.0, t), 516.0 + sin(t * TAU * 3.0 + _time * 6.0) * 7.0)
			draw_circle(p, 4.5, Color(1.0, 0.92, 0.45, 0.95))
		# Green lamp on the door frame (follows the door as it rises).
		var lamp := Vector2(1165, (_door.global_position.y - 108.0) if _door != null else 322.0)
		draw_circle(lamp, 26.0 + sin(_time * 5.0) * 3.0, Color(0.30, 0.95, 0.45, 0.28))
		draw_circle(lamp, 11.0, Color("#35e065"))
		draw_circle(lamp + Vector2(-3, -3), 4.0, Color(0.9, 1.0, 0.9, 0.9))
	else:
		# Red lamp while the circuit is broken.
		var lamp := Vector2(1165, 322)
		draw_circle(lamp, 20.0, Color(0.95, 0.25, 0.20, 0.22))
		draw_circle(lamp, 10.0, Color("#e03428"))
		draw_circle(lamp + Vector2(-3, -3), 3.5, Color(1.0, 0.85, 0.8, 0.9))
		# Red X over an insulator sitting in the gap.
		if current_material != "" and _box_in_gap() != null:
			var c := Vector2(GAP_X, 452.0 + sin(_time * 2.4) * 3.0)
			draw_circle(c, 21.0, Color(0.10, 0.12, 0.16, 0.55))
			draw_arc(c, 21.0, 0.0, TAU, 40, Color("#f0524a"), 3.5, true)
			draw_line(c + Vector2(-10, -10), c + Vector2(10, 10), Color("#f0524a"), 5.0, true)
			draw_line(c + Vector2(10, -10), c + Vector2(-10, 10), Color("#f0524a"), 5.0, true)


func _draw_pulses(pts: Array) -> void:
	var total := 0.0
	for i in pts.size() - 1:
		total += (pts[i + 1] as Vector2).distance_to(pts[i])
	for k in 9:
		var d := fposmod(_time * 260.0 + total * float(k) / 9.0, total)
		var walked := 0.0
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg := a.distance_to(b)
			if walked + seg >= d:
				draw_circle(a.lerp(b, (d - walked) / maxf(seg, 0.001)), 4.0, Color(1.0, 0.92, 0.45, 0.95))
				break
			walked += seg
