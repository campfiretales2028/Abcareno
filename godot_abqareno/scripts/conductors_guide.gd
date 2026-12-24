class_name ConductorsGuide
extends Node2D
## «الطريق المقطوع» — conductors & insulators.
## A vertical wheel above the machine carries three machine-part pieces
## (wood / rubber / iron) in cradles. Rotate the wheel so a piece hangs at
## the bottom above the machine socket, pull the knife switch, and the
## cradle trapdoor drops the piece straight in. Wood and rubber insulate
## (a winch hook lifts the piece back); iron conducts and opens the door.

const WHEEL_CENTER := Vector2(830, 238)
const WHEEL_RADIUS := 148.0
const SOCKET_POS := Vector2(830, 424)
const FLOOR_Y := 545.0
const SWITCH_POS := Vector2(632, 482)

# Base angle (degrees, screen coords) of each cradle; bottom is 90.
const MATERIALS: Array = [
	{"kind": "wood", "label": "خشب", "angle": 90.0, "conducts": false,
		"texture": preload("res://assets/conductors/piece_wood.png")},
	{"kind": "iron", "label": "حديد", "angle": 210.0, "conducts": true,
		"texture": preload("res://assets/conductors/piece_iron.png")},
	{"kind": "rubber", "label": "مطاط", "angle": 330.0, "conducts": false,
		"texture": preload("res://assets/conductors/piece_rubber.png")},
]

# Dialogue lines: [speaker, text, voice stream]. Egyptian Arabic voices:
# Salim = comic boy, Ali = young Egyptian child, Grandpa = warm old man.
const INTRO_DIALOGUE: Array = [
	["سليم", "إيه ده! ما أنا وصلت الطرفين أهو!", preload("res://assets/conductors/voice/salim_confused.wav")],
	["علي", "يمكن المشكلة في الصندوق نفسه؟", preload("res://assets/conductors/voice/ali_question.wav")],
	["الجد حكيم", "مش كل المواد بتسمح للتيار الكهربائي إنه يعدي خلالها يا علي.", preload("res://assets/conductors/voice/grandpa_conductors.wav")],
]
const SUCCESS_DIALOGUE: Array = [
	["سليم", "يا سلام عليك يا عبقري! طب ما كنت تقول من الأول!", preload("res://assets/conductors/voice/salim_cheer.wav")],
]
const RUBBER_DIALOGUE: Array = [
	["الجد حكيم", "المطاط عازل برضه يا علي… التيار مش هيعدي. جرّب مادة تانية!", preload("res://assets/conductors/voice/grandpa_rubber.wav")],
]

var sfx: Node = null
var door_open: bool = false
var powered: bool = false
var current_material: String = ""
var busy: bool = false
var wheel_step: int = 0
var current_speaker: String = ""
var current_voice: AudioStream = null

var _player: CharacterBody2D = null
var _door: AnimatableBody2D = null
var _door_closed_y: float = 0.0
var _salim: AnimatedSprite2D = null
var _grandpa: AnimatedSprite2D = null
var _wheel: Node2D = null
var _switch: Sprite2D = null
var _voice_player: AudioStreamPlayer = null
var _cradles: Array = []  # {kind,label,conducts,node,piece,trap_l,trap_r,home:bool}
var _time: float = 0.0
var _intro_done: bool = false
var _rubber_tried: bool = false
var _hook_to: Vector2 = Vector2.ZERO
var _hook_active: bool = false
var _sparks: Array = []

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
	_salim = parent.get_node_or_null("Salim") as AnimatedSprite2D
	_grandpa = parent.get_node_or_null("Grandpa") as AnimatedSprite2D
	_wheel = parent.get_node_or_null("Wheel") as Node2D
	_switch = parent.get_node_or_null("KnifeSwitch") as Sprite2D
	_voice_player = AudioStreamPlayer.new()
	add_child(_voice_player)
	_build_cradles()
	_build_hud()
	_set_goal("الهدف: قطعة الخشب تحت العجلة… اسحب السكينة بـ E وشوف هيحصل إيه!")


func _build_cradles() -> void:
	if _wheel == null:
		return
	for mat in MATERIALS:
		var ang := deg_to_rad(float(mat["angle"]))
		var cradle := Node2D.new()
		cradle.position = Vector2(cos(ang), sin(ang)) * WHEEL_RADIUS
		_wheel.add_child(cradle)
		# Hanger arm from the rim down to the tray.
		var arm := Line2D.new()
		arm.points = PackedVector2Array([Vector2(-38, -52), Vector2(-38, 34), Vector2(38, 34), Vector2(38, -52)])
		arm.width = 5.0
		arm.default_color = Color("#4a3421")
		cradle.add_child(arm)
		# Piece sprite (machine part with lifting eye + copper plate).
		var piece := Sprite2D.new()
		piece.texture = mat["texture"]
		piece.scale = Vector2.ONE * (104.0 / 564.0)
		piece.position = Vector2(0, -6)
		cradle.add_child(piece)
		# Trapdoor tray: two halves that swing open on drop.
		var traps: Array = []
		for side in [-1.0, 1.0]:
			var trap := Polygon2D.new()
			trap.polygon = PackedVector2Array([
				Vector2(0, 0), Vector2(side * 46, 0), Vector2(side * 46, 9), Vector2(0, 9)])
			trap.color = Color("#6b4a2a")
			trap.position = Vector2(0, 36)
			cradle.add_child(trap)
			traps.append(trap)
		# Label sign under the tray (cradle counter-rotates, stays readable).
		var sign := Polygon2D.new()
		sign.polygon = PackedVector2Array([
			Vector2(-34, 0), Vector2(34, 0), Vector2(34, 26), Vector2(-34, 26)])
		sign.color = Color("#5a3d22")
		sign.position = Vector2(0, 48)
		cradle.add_child(sign)
		var label := Label.new()
		label.text = String(mat["label"])
		label.position = Vector2(-34, 47)
		label.size = Vector2(68, 28)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_direction = Control.TEXT_DIRECTION_RTL
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_color_override("font_color", Color("#ffe9b0"))
		cradle.add_child(label)
		_cradles.append({
			"kind": String(mat["kind"]), "label": String(mat["label"]),
			"conducts": bool(mat["conducts"]), "node": cradle, "piece": piece,
			"trap_l": traps[0], "trap_r": traps[1], "home": true})


func selected_cradle() -> Dictionary:
	for c in _cradles:
		var base := 0.0
		for mat in MATERIALS:
			if String(mat["kind"]) == String(c["kind"]):
				base = float(mat["angle"])
		if int(round(fposmod(base + wheel_step * 120.0, 360.0))) == 90:
			return c
	return {}


func selected_material() -> String:
	var c := selected_cradle()
	return String(c.get("kind", ""))


func rotate_wheel(dir: int) -> void:
	if busy or door_open or _wheel == null:
		return
	busy = true
	wheel_step += dir
	if sfx != null and sfx.has_method("play"):
		sfx.play("dull_thud", -12.0, 0.7)
	var tween := create_tween()
	tween.tween_property(_wheel, "rotation", deg_to_rad(wheel_step * 120.0), 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		busy = false
		var c := selected_cradle()
		_set_goal("قطعة ال%s تحت العجلة دلوقتي… اسحب السكينة بـ E!" % String(c.get("label", ""))))


func pull_switch() -> void:
	if busy or door_open:
		return
	var c := selected_cradle()
	if c.is_empty() or not bool(c["home"]):
		return
	busy = true
	# Lever pulls down, linkage tugs, trapdoor swings open.
	if _switch != null:
		var st := create_tween()
		st.tween_property(_switch, "rotation", -0.16, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		st.tween_property(_switch, "rotation", 0.0, 0.5).set_delay(0.35)
	if sfx != null and sfx.has_method("play"):
		sfx.play("switch_lock", -4.0, 0.95)
	var tt := create_tween()
	tt.set_parallel(true)
	tt.tween_property(c["trap_l"], "rotation", 1.25, 0.3).set_delay(0.18)
	tt.tween_property(c["trap_r"], "rotation", -1.25, 0.3).set_delay(0.18)
	tt.chain().tween_callback(_drop_piece.bind(c))


func _drop_piece(c: Dictionary) -> void:
	var piece := c["piece"] as Sprite2D
	c["home"] = false
	var gp := piece.global_position
	piece.reparent(get_parent())
	piece.global_position = gp
	piece.z_index = 4
	var tween := create_tween()
	tween.tween_property(piece, "global_position", SOCKET_POS, 0.48) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(piece, "global_position:y", SOCKET_POS.y - 7.0, 0.09)
	tween.tween_property(piece, "global_position:y", SOCKET_POS.y, 0.09)
	tween.tween_callback(_on_piece_landed.bind(c))


func _on_piece_landed(c: Dictionary) -> void:
	current_material = String(c["kind"])
	if sfx != null and sfx.has_method("play"):
		sfx.play("dull_thud", -4.0, 0.75 if current_material == "iron" else 1.0)
	if bool(c["conducts"]):
		_on_conductor_connected()
		return
	powered = false
	if current_material == "wood" and not _intro_done:
		_intro_done = true
		_queue_dialogue(INTRO_DIALOGUE)
	elif current_material == "rubber" and not _rubber_tried:
		_rubber_tried = true
		_queue_dialogue(RUBBER_DIALOGUE)
	_set_goal("لسه مقفول! المادة دي عازلة… الونش هيرجعها، دوّر العجلة وجرّب غيرها.")
	# Winch hook lowers, grabs the lifting eye, lifts the piece back home.
	var piece := c["piece"] as Sprite2D
	_hook_active = true
	_hook_to = piece.global_position + Vector2(0, -46)
	var home_pos := (c["node"] as Node2D).global_position + Vector2(0, -6)
	var tween := create_tween()
	tween.tween_interval(1.7)
	tween.tween_property(piece, "global_position", home_pos, 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_hook_active = false
		piece.reparent(c["node"])
		piece.position = Vector2(0, -6)
		piece.z_index = 0
		c["home"] = true
		current_material = ""
		var ct := create_tween()
		ct.set_parallel(true)
		ct.tween_property(c["trap_l"], "rotation", 0.0, 0.3)
		ct.tween_property(c["trap_r"], "rotation", 0.0, 0.3)
		ct.chain().tween_callback(func() -> void:
			busy = false
			_set_goal("دوّر العجلة بالأسهم أو Q/R لحد ما القطعة الصح تبقى تحت، وبعدين اسحب السكينة!")))


func _on_conductor_connected() -> void:
	powered = true
	door_open = true
	_spawn_sparks()
	if sfx != null and sfx.has_method("play"):
		sfx.play("checkpoint_ignite", -5.0, 1.1)
	if _salim != null:
		_salim.play("cheer")
	_dialogue_queue.clear()
	_dialogue_timer = 0.0
	_queue_dialogue(SUCCESS_DIALOGUE)
	_set_goal("التيار عدى والباب اتفتح! ادخل من الباب يا علي ⚡")
	if _door != null:
		var shape := _door.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape != null:
			shape.set_deferred("disabled", true)
		var tween := create_tween()
		tween.tween_property(_door, "global_position:y", _door_closed_y - 205.0, 1.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if sfx != null and sfx.has_method("set_loop_target"):
			sfx.set_loop_target("gate_grind", 0.8, 1.0)
			tween.tween_callback(func() -> void:
				if sfx != null and sfx.has_method("set_loop_target"):
					sfx.set_loop_target("gate_grind", 0.0, 1.0))
	busy = false


func _spawn_sparks() -> void:
	for i in 26:
		_sparks.append({
			"pos": SOCKET_POS + Vector2(randf_range(-34, 34), randf_range(-30, 6)),
			"vel": Vector2(randf_range(-90, 90), randf_range(-160, -40)),
			"life": randf_range(0.35, 0.8)})


# --- Input: Q/R rotate, E near the switch pulls it. Buttons mirror this. ---
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_Q:
				rotate_wheel(-1)
			KEY_R:
				rotate_wheel(1)
			KEY_E:
				if _player != null and absf(_player.global_position.x - SWITCH_POS.x) < 110.0:
					pull_switch()


func _process(delta: float) -> void:
	_time += delta
	# Ferris-wheel gondolas: cradles stay upright while the wheel turns.
	if _wheel != null:
		for c in _cradles:
			(c["node"] as Node2D).rotation = -_wheel.rotation
	if _hook_active:
		var c := selected_cradle()
		if not c.is_empty() and is_instance_valid(c["piece"]):
			_hook_to = (c["piece"] as Node2D).global_position + Vector2(0, -46)
	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		sp["life"] = float(sp["life"]) - delta
		sp["vel"] = (sp["vel"] as Vector2) + Vector2(0, 420) * delta
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		if float(sp["life"]) <= 0.0:
			_sparks.remove_at(i)
	if _dialogue_timer > 0.0:
		_dialogue_timer -= delta
		if _dialogue_timer <= 0.0:
			_next_dialogue_line()
	queue_redraw()


# --- HUD ---
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -350.0
	panel.offset_top = -92.0
	panel.offset_right = 350.0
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

	# Rotate buttons (bottom-left) + switch button (bottom-right).
	_make_button(layer, "⟲ دوّر", Vector2(20, -172), func() -> void: rotate_wheel(-1))
	_make_button(layer, "دوّر ⟳", Vector2(140, -172), func() -> void: rotate_wheel(1))
	_make_button(layer, "اسحب السكينة", Vector2(-190, -172), func() -> void: pull_switch(), true)


func _make_button(layer: CanvasLayer, text: String, offset: Vector2, action: Callable, right: bool = false) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(112, 52)
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT)
	btn.offset_left = offset.x
	btn.offset_top = offset.y
	btn.offset_right = offset.x + (170.0 if right else 112.0)
	btn.offset_bottom = offset.y + 52.0
	btn.add_theme_font_size_override("font_size", 19)
	btn.add_theme_stylebox_override("normal", _panel_style(Color(0.14, 0.36, 0.28, 0.90), Color(1, 1, 1, 0.3)))
	btn.add_theme_stylebox_override("pressed", _panel_style(Color(0.20, 0.48, 0.38, 0.95), Color("#fef08a")))
	btn.pressed.connect(action)
	layer.add_child(btn)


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


# --- Dialogue + voice + talk animation ---
func _queue_dialogue(lines: Array) -> void:
	for line in lines:
		_dialogue_queue.append(line)
	if _dialogue_timer <= 0.0:
		_next_dialogue_line()


func _next_dialogue_line() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_timer = 0.0
		current_speaker = ""
		current_voice = null
		if _voice_player != null:
			_voice_player.stop()
		if _dialogue_panel != null:
			_dialogue_panel.visible = false
		_set_character_animation("")
		return
	var line: Array = _dialogue_queue.pop_front()
	current_speaker = String(line[0])
	_dialogue_name.text = current_speaker
	_dialogue_text.text = String(line[1])
	_dialogue_panel.visible = true
	_dialogue_timer = 3.6
	current_voice = line[2] as AudioStream if line.size() > 2 else null
	if current_voice != null and _voice_player != null:
		_voice_player.stop()
		_voice_player.stream = current_voice
		_voice_player.play()
		_dialogue_timer = maxf(2.6, current_voice.get_length() + 0.45)
	_set_character_animation(current_speaker)


func _set_character_animation(speaker: String) -> void:
	if _salim != null:
		if door_open:
			_salim.play("cheer")
		elif speaker == "سليم":
			_salim.play("talk")
		else:
			_salim.play("idle")
	if _grandpa != null:
		_grandpa.play("talk" if speaker == "الجد حكيم" else "idle")


# --- Drawing: supports, cables, linkage, hook, sparks, lamp, shadows. ---
func _draw() -> void:
	for entry in [[175.0, 52.0], [355.0, 58.0], [830.0, 150.0]]:
		draw_set_transform(Vector2(entry[0], FLOOR_Y + 4.0), 0.0, Vector2(1.0, 0.20))
		draw_circle(Vector2.ZERO, entry[1], Color(0.05, 0.04, 0.03, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Linkage rod from the knife switch to the bottom trapdoor latch.
	var latch := WHEEL_CENTER + Vector2(48, WHEEL_RADIUS + 40)
	draw_line(SWITCH_POS + Vector2(26, -38), latch, Color(0.35, 0.28, 0.20, 0.85), 3.0, true)
	# Winch hook cable while returning a piece.
	if _hook_active:
		var top := WHEEL_CENTER + Vector2(0, WHEEL_RADIUS + 30)
		draw_line(top, _hook_to, Color("#2c2c30"), 3.0, true)
		draw_arc(_hook_to + Vector2(0, 6), 8.0, PI * 0.9, PI * 2.1, 16, Color("#c8c8ce"), 3.5, true)
	# Cable from the machine to the electric door.
	var cable := PackedVector2Array([
		Vector2(940, 520), Vector2(1010, 548), Vector2(1085, 546), Vector2(1148, 526)])
	draw_polyline(cable, Color(0.08, 0.09, 0.11, 0.55), 9.0, true)
	draw_polyline(cable, Color("#23272e"), 6.0, true)
	if powered:
		draw_polyline(cable, Color(1.0, 0.80, 0.25, 0.35), 7.0, true)
		_draw_pulses(cable)
		var lamp := Vector2(1165, (_door.global_position.y - 108.0) if _door != null else 322.0)
		draw_circle(lamp, 26.0 + sin(_time * 5.0) * 3.0, Color(0.30, 0.95, 0.45, 0.28))
		draw_circle(lamp, 11.0, Color("#35e065"))
		draw_circle(lamp + Vector2(-3, -3), 4.0, Color(0.9, 1.0, 0.9, 0.9))
	else:
		var lamp := Vector2(1165, 322)
		draw_circle(lamp, 20.0, Color(0.95, 0.25, 0.20, 0.22))
		draw_circle(lamp, 10.0, Color("#e03428"))
		draw_circle(lamp + Vector2(-3, -3), 3.5, Color(1.0, 0.85, 0.8, 0.9))
		if current_material != "":
			var c := Vector2(SOCKET_POS.x, SOCKET_POS.y - 78.0 + sin(_time * 2.4) * 3.0)
			draw_circle(c, 21.0, Color(0.10, 0.12, 0.16, 0.55))
			draw_arc(c, 21.0, 0.0, TAU, 40, Color("#f0524a"), 3.5, true)
			draw_line(c + Vector2(-10, -10), c + Vector2(10, 10), Color("#f0524a"), 5.0, true)
			draw_line(c + Vector2(10, -10), c + Vector2(-10, 10), Color("#f0524a"), 5.0, true)
	for sp in _sparks:
		draw_circle(sp["pos"], 3.2, Color(1.0, 0.85, 0.35, clampf(float(sp["life"]) * 1.6, 0.0, 1.0)))


func _draw_pulses(pts: PackedVector2Array) -> void:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i + 1].distance_to(pts[i])
	for k in 9:
		var d := fposmod(_time * 260.0 + total * float(k) / 9.0, total)
		var walked := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			if walked + seg >= d:
				draw_circle(pts[i].lerp(pts[i + 1], (d - walked) / maxf(seg, 0.001)),
					4.0, Color(1.0, 0.92, 0.45, 0.95))
				break
			walked += seg
