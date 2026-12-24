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
const REACH := 72.0
const REST_OFFSET := Vector2(0, -3)
@onready var crank: Marker2D = $"../Crank"
@onready var sample: CharacterBody2D = $Sample
var _falling: Dictionary = {}
var _buttons: Array[Button] = []
var _layer: CanvasLayer
var _lever_angle := 0.0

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
	["علي", "استنى يا سليم… أنا فاكر جدو حكيم كان بيقول لي حاجة عن الكهرباء.", null],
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
@onready var _salim = $"../Salim"
@onready var _mentor: FlashbackMentor = $"../FlashbackMentor"
var _wheel: Node2D = null
var _switch: Node2D = null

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
	_mentor.flashback_started.connect(_memory_started)
	_mentor.flashback_finished.connect(_memory_finished)
	_wheel = parent.get_node_or_null("Wheel") as Node2D
	_switch = parent.get_node_or_null("KnifeSwitch") as Node2D
	get_parent().ready.connect(_bind_controls, CONNECT_ONE_SHOT)
	_build_cradles()
	_build_hud()
	_set_goal("حرّك علي ناحية السكينة لتجربة الخشب، أو دوّر العجلة لاختيار خامة أخرى.")


func _bind_controls() -> void:
	var hud = get_node("../HUD/MobileHUD")
	if not OS.has_feature("mobile"):
		_buttons[0].text = "⟲  Q"
		_buttons[1].text = "F  ⟳"
		_buttons[2].text = "اسحب السكينة  E"
	for button in _buttons:
		hud.button_zones.append(button)
	$"../ExitPortal".player_reached.connect(_finish)


func _finish() -> void:
	_layer.hide()
	_dialogue_queue.clear()
	_dialogue_timer = 0
	_next_dialogue_line()


func _near(control: Node2D) -> bool:
	return _player.is_on_floor() and not _player.is_dead and absf(_player.position.x - control.position.x) <= REACH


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
		arm.points = PackedVector2Array([Vector2(-44, 36), Vector2(-44, -50), Vector2(44, -50), Vector2(44, 36)])
		arm.width = 5.0
		arm.default_color = Color("#4a3421")
		cradle.add_child(arm)
		# Piece sprite (machine part with lifting eye + copper plate).
		var piece := Sprite2D.new()
		piece.texture = mat["texture"]
		piece.scale = Vector2.ONE * (78.0 / piece.texture.get_height())
		piece.position = REST_OFFSET
		cradle.add_child(piece)
		# Trapdoor tray: two halves that swing open on drop.
		var traps: Array = []
		for side in [-1.0, 1.0]:
			var trap := Polygon2D.new()
			trap.polygon = PackedVector2Array([
				Vector2(0, 0), Vector2(-side * 44, 0), Vector2(-side * 44, 9), Vector2(0, 9)])
			trap.color = Color("#6b4a2a")
			trap.position = Vector2(side * 44, 36)
			cradle.add_child(trap)
			traps.append(trap)
		# Label sign above the tray (cradle counter-rotates, stays readable).
		var sign := Polygon2D.new()
		sign.polygon = PackedVector2Array([
			Vector2(-34, 0), Vector2(34, 0), Vector2(34, 26), Vector2(-34, 26)])
		sign.color = Color("#5a3d22")
		sign.position = Vector2(0, -70)
		cradle.add_child(sign)
		var label := Label.new()
		label.text = String(mat["label"])
		label.position = Vector2(-34, -71)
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
	if busy or door_open or not _near(crank) or abs(dir) != 1:
		return
	busy = true
	_salim.watch_wheel()
	wheel_step += dir
	if sfx != null and sfx.has_method("play"):
		sfx.play("dull_thud", -12.0, 0.7)
	var tween := create_tween()
	tween.tween_property(_wheel, "rotation", deg_to_rad(wheel_step * 120.0), 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		busy = false
		var c := selected_cradle()
		_set_goal("الخامة المختارة: %s. امشِ للسكينة واسحبها." % String(c.get("label", ""))))


func pull_switch() -> void:
	if busy or door_open or not _near(_switch):
		return
	var c := selected_cradle()
	if c.is_empty() or not bool(c["home"]):
		return
	busy = true
	_salim.watch_drop()
	# Lever pulls down, linkage tugs, trapdoor swings open.
	if _switch != null:
		var st := create_tween()
		st.tween_property(self, "_lever_angle", 0.92, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		st.tween_property(self, "_lever_angle", 0.0, 0.5).set_delay(0.35)
	if sfx != null and sfx.has_method("play"):
		sfx.play("switch_lock", -4.0, 0.95)
	var tt := create_tween()
	tt.set_parallel(true)
	tt.tween_property(c["trap_l"], "rotation", 1.53, 0.3).set_delay(0.18)
	tt.tween_property(c["trap_r"], "rotation", -1.53, 0.3).set_delay(0.18)
	tt.chain().tween_callback(_drop_piece.bind(c))


func _drop_piece(c: Dictionary) -> void:
	var piece := c["piece"] as Sprite2D
	c["home"] = false
	sample.global_position = piece.global_position
	sample.velocity = Vector2.ZERO
	piece.reparent(sample)
	piece.position = Vector2.ZERO
	_falling = c


func _physics_process(delta: float) -> void:
	if _falling.is_empty():
		return
	# The guide rails constrain the sample to a vertical drop onto two fixed pads.
	var gravity := Vector2.DOWN * AbqarenoPlayer.GRAVITY
	var travel := (sample.velocity + gravity * delta * 0.5) * delta
	sample.velocity += gravity * delta
	if sample.move_and_collide(travel) != null:
		sample.velocity = Vector2.ZERO
		var landed := _falling
		_falling = {}
		_on_piece_landed(landed)


func _on_piece_landed(c: Dictionary) -> void:
	current_material = String(c["kind"])
	if sfx != null and sfx.has_method("play"):
		sfx.play("dull_thud", -4.0, 0.75 if current_material == "iron" else 1.0)
	if bool(c["conducts"]):
		_on_conductor_connected()
		return
	powered = false
	_salim.react()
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
	_hook_to = piece.global_position + Vector2(0, -33)
	var home_pos := (c["node"] as Node2D).global_position + REST_OFFSET
	var tween := create_tween()
	tween.tween_interval(1.7)
	tween.tween_property(piece, "global_position", home_pos, 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_hook_active = false
		piece.reparent(c["node"])
		piece.position = REST_OFFSET
		piece.z_index = 0
		c["home"] = true
		current_material = ""
		var ct := create_tween()
		ct.set_parallel(true)
		ct.tween_property(c["trap_l"], "rotation", 0.0, 0.3)
		ct.tween_property(c["trap_r"], "rotation", 0.0, 0.3)
		ct.chain().tween_callback(func() -> void:
			busy = false
			_set_goal("ارجع لذراع التدوير واختار خامة تانية.")))


func _on_conductor_connected() -> void:
	powered = true
	_spawn_sparks()
	if sfx != null and sfx.has_method("play"):
		sfx.play("checkpoint_ignite", -5.0, 1.1)
	_salim.celebrate()
	_mentor.dismiss()
	_dialogue_queue.clear()
	_dialogue_timer = 0.0
	_queue_dialogue(SUCCESS_DIALOGUE)
	_set_goal("الحديد أكمل الدائرة! المحرك بيرفع الباب.")
	if _door != null:
		var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_property(_door, "position:y", _door_closed_y - 235.0, 1.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		sfx.set_loop_target("gate_grind", 0.8, 1.0)
		tween.tween_callback(_door_raised)


func _door_raised() -> void:
	sfx.set_loop_target("gate_grind", 0.0, 1.0)
	door_open = true
	busy = false
	$"../ExitPortal".set_deferred("monitoring", true)
	_set_goal("الباب مفتوح. امشِ ناحية المخرج يا علي!")


func _spawn_sparks() -> void:
	for i in 26:
		_sparks.append({
			"pos": SOCKET_POS + Vector2(randf_range(-34, 34), randf_range(-30, 6)),
			"vel": Vector2(randf_range(-90, 90), randf_range(-160, -40)),
			"life": randf_range(0.35, 0.8)})


# --- Input: Q/F rotate, E near the switch pulls it. Buttons mirror this. ---
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_Q:
				rotate_wheel(-1)
			KEY_F:
				rotate_wheel(1)
			KEY_E:
				pull_switch()


func _process(delta: float) -> void:
	_time += delta
	for i in _buttons.size():
		_buttons[i].disabled = busy or door_open or not _near(_switch if i == 2 else crank)
	# Ferris-wheel gondolas: cradles stay upright while the wheel turns.
	if _wheel != null:
		for c in _cradles:
			(c["node"] as Node2D).rotation = -_wheel.rotation
	if _hook_active:
		var c := selected_cradle()
		if not c.is_empty() and is_instance_valid(c["piece"]):
			_hook_to = (c["piece"] as Node2D).global_position + Vector2(0, -33)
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
	_layer = layer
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
	btn.add_theme_stylebox_override("disabled", _panel_style(Color("#202e38cc"), Color("#67767b")))
	btn.add_theme_color_override("font_disabled_color", Color("#b6c0c2"))
	btn.pressed.connect(action)
	layer.add_child(btn)
	_buttons.append(btn)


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
	if _dialogue_timer <= 0.0 and not _mentor.is_showing():
		_next_dialogue_line()


func _memory_started(_title: String) -> void:
	# The shared mentor owns voice playback until the cloud fades.
	_dialogue_panel.hide()
	_dialogue_timer = 0
	_salim.speaking = false
	current_speaker = "الجد حكيم"
	# A manual replay may already be showing the next hint. Keep other materials queued.
	if not _dialogue_queue.is_empty() and _dialogue_queue.front()[0] == "الجد حكيم" and _dialogue_queue.front()[2] == _mentor._current_voice:
		_dialogue_queue.pop_front()
	current_voice = _mentor._current_voice


func _memory_finished() -> void:
	# The mentor disables its own processing just after emitting this signal.
	_next_dialogue_line.call_deferred()


func _next_dialogue_line() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_timer = 0.0
		current_speaker = ""
		current_voice = null
		if sfx != null:
			sfx.stop_voice()
		if _dialogue_panel != null:
			_dialogue_panel.visible = false
		_salim.speaking = false
		return
	var line: Array = _dialogue_queue.pop_front()
	current_speaker = String(line[0])
	current_voice = line[2] as AudioStream
	if current_speaker == "الجد حكيم":
		_mentor.show_flashback(_mentor.opening_law_title, "", String(line[1]), current_voice)
		return
	_salim.speaking = current_speaker == "سليم" and not powered
	_dialogue_name.text = current_speaker
	_dialogue_text.text = String(line[1])
	_dialogue_panel.visible = true
	_dialogue_timer = 3.6
	if current_voice != null and sfx != null:
		sfx.play_voice(current_voice)
		_dialogue_timer = maxf(2.6, current_voice.get_length() + 0.45)


# --- Drawing: supports, cables, linkage, hook, sparks, lamp, shadows. ---
const INK := Color("#172a34")
const BRASS := Color("#eab563")
const LIVE := Color("#ffe18b")

func _knob(center: Vector2, radius: float, color: Color) -> void:
	draw_circle(center, radius+1, INK)
	draw_circle(center, radius, color.darkened(0.48))
	draw_circle(center+Vector2.UP*radius*0.16, radius*0.8, color)
	draw_circle(center+Vector2(-0.26,-0.45)*radius, radius*0.22, color.lightened(0.65))


func _draw_controls() -> void:
	var hub := crank.position
	var handle := hub + Vector2.RIGHT.rotated(_wheel.rotation * 3.0) * 27.0
	# A three-to-one chain drive turns the large wheel by one detent.
	for side in [-1,1]:
		draw_line(hub + Vector2(side * 7,side * 9), WHEEL_CENTER + Vector2(side * 21,side * 27), INK, 4,true)
	draw_line(hub, Vector2(hub.x, FLOOR_Y), INK, 14)
	draw_circle(hub,35,INK)
	draw_arc(hub,32,0,TAU,40,BRASS,5,true)
	for i in 6:
		var spoke := Vector2.RIGHT.rotated(_wheel.rotation * 3 + i * TAU/6)
		draw_line(hub,hub+spoke*30,Color("#966433"),5,true)
		draw_line(hub,hub+spoke*30,BRASS,2,true)
	draw_line(hub,handle,BRASS,7,true)
	_knob(hub,9,BRASS)
	_knob(handle,10,Color("#d0572c"))
	var base := _switch.position
	var grip := base + Vector2(-23,-49).rotated(_lever_angle)
	draw_line(base, Vector2(base.x,base.y+8), INK, 14)
	draw_rect(Rect2(base - Vector2(28,7), Vector2(56,19)),INK)
	draw_line(base, grip, INK, 13,true)
	draw_line(base, grip, BRASS, 7,true)
	draw_circle(base,8,BRASS)
	draw_circle(grip,13,INK)
	_knob(grip,11,Color("#ec563c"))
	draw_line(base + Vector2(16,0), WHEEL_CENTER + Vector2(-44,WHEEL_RADIUS + 36),Color("#78553b"),4,true)
	for control in [crank, _switch]:
		if not busy and not door_open and _near(control):
			draw_arc(control.position,43,0,TAU,48,LIVE,3,true)


func _wire(path: PackedVector2Array, color: Color) -> void:
	draw_polyline(path,INK,8,true)
	draw_polyline(path,color,4,true)
	if powered and not door_open:
		_draw_pulses(path)


func _draw_circuit() -> void:
	var pos: Vector2 = $Contacts/Positive.position
	var neg: Vector2 = $Contacts/Negative.position
	var motor := Vector2(1040,210)
	var drum := Vector2(1165,116)
	# Series loop: battery, two isolated pads, sample, motor, travel limit, battery.
	_wire([Vector2(975,443),Vector2(975,508),Vector2(pos.x,508),pos],Color("#e26248"))
	_wire([neg,Vector2(neg.x,484),Vector2(957,484),Vector2(957,257),Vector2(1040,257),motor],BRASS)
	_wire([motor,Vector2(1080,210),Vector2(1080,312)],Color("#76b9db"))
	_wire([Vector2(1080,345),Vector2(1080,459),Vector2(1030,459),Vector2(1030,443)],Color("#76b9db"))
	draw_line(Vector2(1080,345),Vector2(1058 if door_open else 1080,312),BRASS,6,true)
	for y in [312,345]:
		draw_circle(Vector2(1080,y),6,BRASS)
	for pad in [pos,neg]:
		draw_rect(Rect2(pad-Vector2(6,5),Vector2(12,10)),LIVE if powered else BRASS)
	if powered:
		draw_polyline(PackedVector2Array([pos,pos+Vector2.UP*13,neg+Vector2.UP*13,neg]),LIVE,3,true)
	draw_rect(Rect2(958,399,89,43),INK)
	draw_rect(Rect2(958,399,89,43),BRASS,false,2)
	for x in [975,1030]:
		draw_rect(Rect2(x-7,393,14,6), BRASS)
	for x in [975,1030]:
		draw_circle(Vector2(x,443),6,BRASS)
		draw_line(Vector2(x-6,420),Vector2(x+6,420),Color.WHITE,3)
	draw_line(Vector2(975,414),Vector2(975,426),Color.WHITE,3)
	for side in [-1,1]:
		draw_line(motor + Vector2(8,11)*side,drum + Vector2(11,15)*side,INK,5,true)
	draw_line(drum,Vector2(drum.x,_door.position.y-62),INK,5,true)
	var angle := (_door_closed_y - _door.position.y) / 19.0
	draw_circle(drum,21,INK)
	_knob(drum,18,BRASS)
	draw_line(drum,drum+Vector2.RIGHT.rotated(angle)*16,INK,5,true)
	draw_circle(motor,28,INK)
	for i in 8:
		_knob(motor + Vector2.RIGHT.rotated(i*TAU/8)*21,2,BRASS)
	draw_arc(motor,25,0,TAU,36,BRASS,3,true)
	draw_string(ThemeDB.fallback_font,motor+Vector2(-18,7),"M",HORIZONTAL_ALIGNMENT_CENTER,36,20,LIVE)


func _draw() -> void:
	for entry in [[830.0, 150.0]]:
		draw_set_transform(Vector2(entry[0], FLOOR_Y + 4.0), 0.0, Vector2(1.0, 0.20))
		draw_circle(Vector2.ZERO, entry[1], Color(0.05, 0.04, 0.03, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_controls()
	_draw_circuit()
	# Winch hook cable while returning a piece.
	if _hook_active:
		var top := WHEEL_CENTER + Vector2(0, WHEEL_RADIUS - 50)
		draw_line(top, _hook_to, Color("#2c2c30"), 3.0, true)
		draw_arc(_hook_to + Vector2(0, 6), 8.0, PI * 0.9, PI * 2.1, 16, Color("#c8c8ce"), 3.5, true)
	if powered:
		var lamp := Vector2(1165, maxf(_door.global_position.y - 108.0, 151.0) if _door != null else 322.0)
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
	for k in 4:
		var d := fposmod(_time * 260.0 + total * float(k) / 4.0, total)
		var walked := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			if walked + seg >= d:
				draw_circle(pts[i].lerp(pts[i + 1], (d - walked) / maxf(seg, 0.001)),
					4.0, Color(1.0, 0.92, 0.45, 0.95))
				break
			walked += seg
