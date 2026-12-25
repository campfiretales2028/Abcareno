class_name ConductorsGuide
extends Node2D
## «الطريق المقطوع» — 3-station conductors & insulators workshop.
## Left -> Right along a single visible copper power line:
## 1. Parts Rack (wood, rubber, iron, copper): Ali carries one piece at a time.
## 2. Station 1 (Open Wire Gap): needs a conductor (iron or copper) to send power forward.
## 3. Station 2 (Electrified Floor Grate): crackles with live arcs once Station 1 is powered;
##    needs an insulator (rubber or wood) laid on top so Ali can safely cross without getting zapped.
## 4. Station 3 (Door Motor Gap): needs the second conductor to power the motor and open the door.

const FLOOR_Y := 545.0
const RACK_X := 342.0
const STATION1_X := 476.0
const STATION1_Y := 434.0
const GRATE_X := 803.0
const GRATE_Y := 524.0
const GRATE_HALF_W := 118.0
const STATION3_X := 1068.0
const TERMINAL3_POS := Vector2(1106, 408)
const REACH := 95.0

const MATERIALS: Array[Dictionary] = [
	{"kind": "wood", "label": "خشب", "conducts": false, "tex": preload("res://assets/conductors/bar_wood.png"), "rack_y": 356.0},
	{"kind": "rubber", "label": "مطاط", "conducts": false, "tex": preload("res://assets/conductors/bar_rubber.png"), "rack_y": 383.0},
	{"kind": "iron", "label": "حديد", "conducts": true, "tex": preload("res://assets/conductors/bar_iron.png"), "rack_y": 410.0},
	{"kind": "copper", "label": "نحاس", "conducts": true, "tex": preload("res://assets/conductors/bar_copper.png"), "rack_y": 437.0},
]

const INTRO_DIALOGUE: Array = [
	["سليم", "إيه ده! ما أنا وصلت الطرفين أهو!", preload("res://assets/conductors/voice/salim_confused.wav")],
	["علي", "استنى يا سليم… أنا فاكر جدو حكيم كان بيقول لي حاجة عن الكهرباء.", preload("res://assets/conductors/voice/ali_remember.wav")],
	["الجد حكيم", "مش كل المواد بتسمح للتيار الكهربائي إنه يعدي خلالها يا علي.", preload("res://assets/conductors/voice/grandpa_conductors.wav")],
]
const RUBBER_DIALOGUE: Array = [
	["الجد حكيم", "المطاط عازل برضه يا علي… التيار مش هيعدي. جرّب مادة تانية!", preload("res://assets/conductors/voice/grandpa_rubber.wav")],
]
const STATION1_OK_DIALOGUE: Array = [
	["سليم", "برافو! المعدن وصّل الكهرباء… بس استنى! الشبكة اللي في الأرض بدأت تطلّع شرارة!", preload("res://assets/conductors/voice/salim_grate_live.wav")],
	["علي", "الأرض بقت بتكهرب! لازم نفرش عليها مادة عازلة (مطاط أو خشب) عشان نعدّي بأمان.", preload("res://assets/conductors/voice/ali_grate_insulate.wav")],
]
const ZAP_DIALOGUE: Array = [
	["علي", "آخ! الأرض بتكهرب! محتاجين نفرش فوقها مادة عازلة تمنع الكهرباء عن رجلينا.", preload("res://assets/conductors/voice/ali_zap.wav")],
]
const INSULATED_DIALOGUE: Array = [
	["سليم", "الله! العازل غطّى الكهرباء وبقيت تقدر تمشي فوقها بأمان!", preload("res://assets/conductors/voice/salim_insulated.wav")],
	["الجد حكيم", "شاطر يا علي! العازل مش بس بيوقف التيار، ده كمان بيحمينا من الكهرباء.", preload("res://assets/conductors/voice/grandpa_insulator_safety.wav")],
	["علي", "فاضل آخر فراغ جنب الباب… هجيب المعدن التاني علشان أوصّل التيار للمحرك!", preload("res://assets/conductors/voice/ali_second_metal.wav")],
]
const SUCCESS_DIALOGUE: Array = [
	["سليم", "يا سلام عليك يا عبقري! طب ما كنت تقول من الأول!", preload("res://assets/conductors/voice/salim_cheer.wav")],
]

var sfx: Node = null
var door_open: bool = false
var powered: bool = false
var busy: bool = false
var held_material: String = ""
var station1_material: String = ""
var station2_material: String = ""
var station3_material: String = ""
var current_speaker: String = ""
var current_voice: AudioStream = null

var _player: CharacterBody2D = null
var _door: AnimatableBody2D = null
var _door_closed_y: float = 0.0
@onready var _salim = $"../Salim"
@onready var _mentor: FlashbackMentor = $"../FlashbackMentor"

var _time: float = 0.0
var _zap_cooldown: float = 0.0
var _intro_done: bool = false
var _rubber_tried: bool = false
var _station1_talk_done: bool = false
var _zap_talk_done: bool = false
var _insulated_talk_done: bool = false
var _reject_pos: Vector2 = Vector2.ZERO
var _reject_timer: float = 0.0
var _sparks: Array = []
var _taps: Dictionary = {}

var _pick_buttons: Array[Button] = []
var _place_button: Button = null
var _layer: CanvasLayer = null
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
	if sfx == null:
		sfx = parent.get_node_or_null("SfxManager")
	if _door != null:
		_door_closed_y = _door.global_position.y
	_mentor.flashback_started.connect(_memory_started)
	_mentor.flashback_finished.connect(_memory_finished)
	get_parent().ready.connect(_bind_controls, CONNECT_ONE_SHOT)
	_build_hud()
	_set_goal("١/٣ • خذ خامة من الرف وضعها في الفراغ الأول لتوصيل الكهرباء.")


func _bind_controls() -> void:
	var hud = get_node("../HUD/MobileHUD")
	for btn in _pick_buttons:
		hud.button_zones.append(btn)
	if _place_button != null:
		hud.button_zones.append(_place_button)
		if not OS.has_feature("mobile"):
			_place_button.text = "ضع القطعة  E"
	$"../ExitPortal".player_reached.connect(_finish)


func _finish() -> void:
	_layer.hide()
	_dialogue_queue.clear()
	_dialogue_timer = 0.0
	_next_dialogue_line()


func _mat_info(kind: String) -> Dictionary:
	for m in MATERIALS:
		if String(m["kind"]) == kind:
			return m
	return {}


func is_material_installed(kind: String) -> bool:
	return kind != "" and (kind == station1_material or kind == station2_material or kind == station3_material)


func is_grate_live() -> bool:
	return station1_material != "" and station2_material == "" and not door_open


func _near_x(x: float, radius: float = REACH) -> bool:
	return _player != null and _player.is_on_floor() and not _player.is_dead and absf(_player.position.x - x) <= radius


func _near_grate_edge() -> bool:
	if _player == null or not _player.is_on_floor() or _player.is_dead:
		return false
	return absf(_player.position.x - (GRATE_X - GRATE_HALF_W - 26.0)) <= 72.0 \
		or absf(_player.position.x - (GRATE_X + GRATE_HALF_W + 26.0)) <= 72.0 \
		or (station2_material != "" and absf(_player.position.x - GRATE_X) <= GRATE_HALF_W + 30.0)


func nearest_station() -> int:
	if _near_x(STATION1_X, 82.0):
		return 1
	if _near_grate_edge():
		return 2
	if _near_x(STATION3_X, 95.0):
		return 3
	return 0


func pick_material(kind: String) -> bool:
	if busy or door_open or not _near_x(RACK_X, 98.0):
		return false
	if is_material_installed(kind):
		_set_goal("القطعة دي راكبة بالفعل… اختار خامة تانية من الرف.")
		return false
	var info := _mat_info(kind)
	if info.is_empty():
		return false
	held_material = kind
	_salim.watch_wheel()
	if sfx != null and sfx.has_method("play"):
		sfx.play("climb_grab", -10.0, 1.05)
	var label := String(info["label"])
	if station1_material == "":
		_set_goal("شايل: %s — امشِ للفراغ الأول (الطاولة) واضغط «ضع القطعة»." % label)
	elif station2_material == "":
		_set_goal("شايل: %s — امشِ للشبكة المكهربة في النص وافرشها فوقها." % label)
	else:
		_set_goal("شايل: %s — عدّي فوق العازل وامشِ للفراغ اللي جنب الباب." % label)
	return true


func place_at_nearest() -> bool:
	if busy or door_open:
		return false
	var st := nearest_station()
	if st == 0 or held_material == "":
		return false
	return place_at_station(st)


func place_at_station(st: int) -> bool:
	if busy or door_open or held_material == "":
		return false
	var info := _mat_info(held_material)
	if info.is_empty():
		return false
	var conducts := bool(info["conducts"])
	var kind := held_material

	if st == 1:
		if station1_material != "":
			_set_goal("الفراغ الأول متوصّل بالفعل! كمّل ناحية الشبكة.")
			return false
		if sfx != null and sfx.has_method("play"):
			sfx.play("dull_thud", -5.0, 0.8 if conducts else 1.05)
		if conducts:
			station1_material = kind
			held_material = ""
			_spawn_sparks(Vector2(STATION1_X, STATION1_Y), 20)
			if sfx != null and sfx.has_method("play"):
				sfx.play("checkpoint_ignite", -6.0, 1.08)
			if station2_material != "":
				_mentor.dismiss()
				_dialogue_queue.clear()
				_dialogue_timer = 0.0
				_queue_dialogue([INSULATED_DIALOGUE[2]])
				_set_goal("٣/٣ • ممتاز! الكهرباء عدّت بأمان تحت العازل. هات المعدن التاني وعدّي بيه للباب.")
			else:
				if not _station1_talk_done:
					_station1_talk_done = true
					_mentor.dismiss()
					_dialogue_queue.clear()
					_dialogue_timer = 0.0
					_queue_dialogue(STATION1_OK_DIALOGUE)
				_set_goal("٢/٣ • الكهرباء وصلت للشبكة وبقت بتكهرب! هات عازل (مطاط أو خشب) وافرشه فوقها.")
			return true
		_salim.react()
		_reject_pos = Vector2(STATION1_X, 430)
		_reject_timer = 1.6
		if kind == "wood" and not _intro_done:
			_intro_done = true
			_queue_dialogue(INTRO_DIALOGUE)
		elif kind == "rubber" and not _rubber_tried:
			_rubber_tried = true
			_queue_dialogue(RUBBER_DIALOGUE)
		_set_goal("المادة دي عازلة مش بتوصّل التيار! ارجع للرف وجرّب معدن (حديد أو نحاس).")
		return false

	if st == 2:
		if station2_material != "":
			_set_goal("الشبكة معزولة بأمان! عدّي فوقها للفراغ اللي جنب الباب.")
			return false
		if not conducts:
			station2_material = kind
			held_material = ""
			if sfx != null and sfx.has_method("play"):
				sfx.play("dull_thud", -5.0, 0.95)
				sfx.play("checkpoint_ignite", -7.0, 1.18)
			if station1_material == "":
				if not _insulated_talk_done:
					_insulated_talk_done = true
					_mentor.dismiss()
					_dialogue_queue.clear()
					_dialogue_timer = 0.0
					_queue_dialogue([INSULATED_DIALOGUE[0], INSULATED_DIALOGUE[1]])
				_set_goal("جميل! فرشت العازل على الشبكة. دلوقتي وصّل الفراغ الأول بمعدن (حديد أو نحاس).")
			else:
				if not _insulated_talk_done:
					_insulated_talk_done = true
					_mentor.dismiss()
					_dialogue_queue.clear()
					_dialogue_timer = 0.0
					_queue_dialogue(INSULATED_DIALOGUE)
				_set_goal("٣/٣ • ممتاز! العازل حماك من الكهرباء. هات المعدن التاني وعدّي بيه للباب.")
			return true
		_spawn_sparks(Vector2(GRATE_X, 535), 24)
		_salim.react()
		_reject_pos = Vector2(GRATE_X, 475)
		_reject_timer = 1.6
		if sfx != null and sfx.has_method("play"):
			sfx.play("switch_lock", -4.0, 1.35)
		_set_goal("لأ! المعدن بيوصّل الكهرباء فهيكهربك برضه! هات عازل (مطاط أو خشب) من الرف.")
		return false

	if st == 3:
		if station1_material == "":
			_set_goal("وصّل الفراغ الأول قبل ما توصّل المحرك!")
			return false
		if conducts:
			station3_material = kind
			held_material = ""
			_on_all_connected()
			return true
		_salim.react()
		_reject_pos = Vector2(STATION3_X, 420)
		_reject_timer = 1.6
		if sfx != null and sfx.has_method("play"):
			sfx.play("dull_thud", -5.0, 1.05)
		_set_goal("المادة دي عازلة مش هتوصّل للمحرك! هات المعدن التاني (حديد أو نحاس).")
		return false

	return false


func _on_all_connected() -> void:
	powered = true
	busy = true
	_spawn_sparks(Vector2(STATION3_X, 468), 28)
	if sfx != null and sfx.has_method("play"):
		sfx.play("checkpoint_ignite", -5.0, 1.12)
	_salim.celebrate()
	_mentor.dismiss()
	_dialogue_queue.clear()
	_dialogue_timer = 0.0
	_queue_dialogue(SUCCESS_DIALOGUE)
	_set_goal("المعدن التاني أكمل الدائرة! المحرك بيرفع الباب.")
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


func _spawn_sparks(origin: Vector2, count: int = 20) -> void:
	for i in count:
		_sparks.append({
			"pos": origin + Vector2(randf_range(-28, 28), randf_range(-18, 10)),
			"vel": Vector2(randf_range(-100, 100), randf_range(-170, -40)),
			"life": randf_range(0.3, 0.75)})


func _input(event: InputEvent) -> void:
	if busy or door_open:
		return
	if event is InputEventScreenDrag:
		if _taps.has(event.index) and event.position.distance_to(_taps[event.index]) > 18:
			_taps.erase(event.index)
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_taps[event.index] = event.position
		else:
			var start: Vector2 = _taps.get(event.index, Vector2.INF)
			_taps.erase(event.index)
			if not event.canceled and start.distance_to(event.position) <= 18:
				_handle_world_tap(get_canvas_transform().affine_inverse() * event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_1:
				pick_material("wood")
			KEY_2:
				pick_material("rubber")
			KEY_3:
				pick_material("iron")
			KEY_4:
				pick_material("copper")
			KEY_E:
				if not place_at_nearest() and _near_x(RACK_X, 98.0):
					_pick_next_available()


func _pick_next_available() -> void:
	var start_idx := 0
	for i in MATERIALS.size():
		if String(MATERIALS[i]["kind"]) == held_material:
			start_idx = (i + 1) % MATERIALS.size()
			break
	for offset in MATERIALS.size():
		var kind := String(MATERIALS[(start_idx + offset) % MATERIALS.size()]["kind"])
		if not is_material_installed(kind):
			pick_material(kind)
			return


func _handle_world_tap(point: Vector2) -> void:
	# Tapping directly on a rack shelf item picks it up when near the rack.
	if _near_x(RACK_X, 98.0) and absf(point.x - RACK_X) <= 68.0:
		for m in MATERIALS:
			if absf(point.y - float(m["rack_y"])) <= 18.0:
				pick_material(String(m["kind"]))
				return
	if held_material != "":
		if absf(point.x - STATION1_X) <= 68.0 and absf(point.y - STATION1_Y) <= 68.0 and _near_x(STATION1_X, 82.0):
			place_at_station(1)
		elif absf(point.x - GRATE_X) <= GRATE_HALF_W + 24.0 and absf(point.y - GRATE_Y) <= 65.0 and _near_grate_edge():
			place_at_station(2)
		elif absf(point.x - TERMINAL3_POS.x) <= 78.0 and absf(point.y - TERMINAL3_POS.y) <= 85.0 and _near_x(STATION3_X, 95.0):
			place_at_station(3)


func _physics_process(delta: float) -> void:
	_zap_cooldown = maxf(0.0, _zap_cooldown - delta)
	if is_grate_live() and _player != null and not _player.is_dead:
		# Prevent walking or low-jumping across the live uninsulated grate.
		if absf(_player.position.x - GRATE_X) <= GRATE_HALF_W - 6.0 and _player.position.y >= 390.0:
			if _zap_cooldown <= 0.0:
				_zap_cooldown = 0.75
				var bounce_dir := -1.0 if _player.position.x <= GRATE_X else 1.0
				_player.velocity = Vector2(bounce_dir * 310.0, -220.0)
				_player.position.x = GRATE_X + bounce_dir * (GRATE_HALF_W + 14.0)
				_spawn_sparks(_player.position + Vector2(0, 18), 22)
				_salim.react()
				if sfx != null and sfx.has_method("play"):
					sfx.play("switch_lock", -3.0, 1.45)
				if not _zap_talk_done:
					_zap_talk_done = true
					_queue_dialogue(ZAP_DIALOGUE)
				_set_goal("آخ! الشبكة بتكهرب! ارجع للرف وهات عازل (مطاط أو خشب) وافرشه فوقها.")


func _process(delta: float) -> void:
	_time += delta
	_reject_timer = maxf(0.0, _reject_timer - delta)
	var at_rack := _near_x(RACK_X, 98.0) and not busy and not door_open
	for i in _pick_buttons.size():
		var kind := String(MATERIALS[i]["kind"])
		var installed := is_material_installed(kind)
		_pick_buttons[i].disabled = not at_rack or installed
		_pick_buttons[i].modulate = Color("#86f9da") if held_material == kind else Color.WHITE
	if _place_button != null:
		var st := nearest_station()
		var can_place := not busy and not door_open and held_material != "" and st != 0
		_place_button.disabled = not can_place
		if st == 2 and can_place:
			_place_button.text = "افرش العازل" if OS.has_feature("mobile") else "افرش هنا  E"
		else:
			_place_button.text = "ضع القطعة" if OS.has_feature("mobile") else "ضع القطعة  E"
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
	panel.offset_left = -360.0
	panel.offset_top = -92.0
	panel.offset_right = 360.0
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

	# 4 material pick buttons (bottom-left) + Place button (bottom-right).
	for i in MATERIALS.size():
		var m := MATERIALS[i]
		var kind := String(m["kind"])
		var label := String(m["label"])
		var btn := _make_button(layer, label, Vector2(18.0 + i * 94.0, -168.0), 86.0, func() -> void: pick_material(kind), false)
		_pick_buttons.append(btn)
	_place_button = _make_button(layer, "ضع القطعة", Vector2(-188.0, -168.0), 170.0, func() -> void: place_at_nearest(), true)


func _make_button(layer: CanvasLayer, text: String, offset: Vector2, width: float, action: Callable, right: bool) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(width, 50)
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT)
	btn.offset_left = offset.x
	btn.offset_top = offset.y
	btn.offset_right = offset.x + width
	btn.offset_bottom = offset.y + 50.0
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_stylebox_override("normal", _panel_style(Color(0.14, 0.36, 0.28, 0.90), Color(1, 1, 1, 0.3)))
	btn.add_theme_stylebox_override("pressed", _panel_style(Color(0.20, 0.48, 0.38, 0.95), Color("#fef08a")))
	btn.add_theme_stylebox_override("disabled", _panel_style(Color("#202e38cc"), Color("#67767b")))
	btn.add_theme_color_override("font_disabled_color", Color("#b6c0c2"))
	btn.pressed.connect(action)
	layer.add_child(btn)
	return btn


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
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
	elif _dialogue_timer <= 0.0 and _mentor._state == _mentor.State.EXITING:
		# Mentor was just dismissed; start the new line right away instead of dropping it.
		_next_dialogue_line()


func _memory_started(_title: String) -> void:
	_dialogue_panel.hide()
	_dialogue_timer = 0.0
	_salim.speaking = false
	current_speaker = "الجد حكيم"
	if not _dialogue_queue.is_empty() and _dialogue_queue.front()[0] == "الجد حكيم" and _dialogue_queue.front()[2] == _mentor._current_voice:
		_dialogue_queue.pop_front()
	current_voice = _mentor._current_voice


func _memory_finished() -> void:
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


# --- Drawing: Dynamic painted sprites, glowing current pulses, electric arcs, sparks ---
const LIVE := Color("#ffe18b")
const ARC_CYAN := Color("#63f2ff")


func _draw_pulses(pts: PackedVector2Array, color: Color = LIVE) -> void:
	draw_polyline(pts, Color(color, 0.28), 8.0, true)
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i + 1].distance_to(pts[i])
	if total <= 1.0:
		return
	for k in 4:
		var d := fposmod(_time * 240.0 + total * float(k) / 4.0, total)
		var walked := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			if walked + seg >= d:
				var p := pts[i].lerp(pts[i + 1], (d - walked) / maxf(seg, 0.001))
				draw_circle(p, 7.0, Color(color, 0.35))
				draw_circle(p, 3.5, Color.WHITE)
				break
			walked += seg


func _draw_bar(center: Vector2, width: float, kind: String, height: float = 0.0) -> void:
	var info := _mat_info(kind)
	if info.is_empty():
		return
	var tex := info["tex"] as Texture2D
	var h := height if height > 0.0 else width * (tex.get_height() / maxf(tex.get_width(), 1.0))
	var r := Rect2(center - Vector2(width, h) * 0.5, Vector2(width, h))
	draw_texture_rect(tex, r, false)


func _draw_rack_items() -> void:
	if _near_x(RACK_X, 98.0) and not busy and not door_open:
		draw_rect(Rect2(RACK_X - 66, 336, 132, 122), Color(LIVE, 0.55), false, 2.5)
	for m in MATERIALS:
		var sy := float(m["rack_y"])
		var kind := String(m["kind"])
		if not is_material_installed(kind) and held_material != kind:
			_draw_bar(Vector2(RACK_X, sy), 96.0, kind, 16.0)
			draw_string(ThemeDB.fallback_font, Vector2(RACK_X - 42, sy + 5), String(m["label"]), HORIZONTAL_ALIGNMENT_CENTER, 84, 13, Color(1, 0.96, 0.85, 0.95), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
		elif held_material == kind:
			draw_string(ThemeDB.fallback_font, Vector2(RACK_X - 42, sy + 4), "في يدك", HORIZONTAL_ALIGNMENT_CENTER, 84, 12, LIVE, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
		else:
			draw_string(ThemeDB.fallback_font, Vector2(RACK_X - 42, sy + 4), "✓ راكبة", HORIZONTAL_ALIGNMENT_CENTER, 84, 12, Color("#6bff9e"), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)


func _draw_station1() -> void:
	if station1_material != "":
		_draw_bar(Vector2(STATION1_X, STATION1_Y), 76.0, station1_material, 14.0)
	else:
		var p := 0.5 + 0.5 * sin(_time * 12.0)
		draw_circle(Vector2(STATION1_X - 18, STATION1_Y), 5.0 + 3.0 * p, Color(LIVE, 0.55))
		draw_line(Vector2(STATION1_X - 18, STATION1_Y), Vector2(STATION1_X - 4, STATION1_Y - 2 + 4 * p), LIVE, 2.5, true)
	if held_material != "" and station1_material == "" and _near_x(STATION1_X, 82.0):
		draw_arc(Vector2(STATION1_X, STATION1_Y), 44.0, 0, TAU, 36, LIVE, 3.0, true)


func _draw_station2_grate() -> void:
	var gr := Rect2(GRATE_X - GRATE_HALF_W, GRATE_Y - 22.0, GRATE_HALF_W * 2.0, 44.0)
	if is_grate_live():
		draw_rect(gr.grow(-10), Color(0.25, 0.88, 1.0, 0.20), true)
		for k in 3:
			var pts := PackedVector2Array()
			var segs := 8
			for s in segs + 1:
				var t := float(s) / float(segs)
				var px := lerpf(GRATE_X - 88.0, GRATE_X + 88.0, t)
				var jitter := 0.0 if (s == 0 or s == segs) else (sin(_time * (26.0 + k * 7.0) + s * 2.9 + k * 1.7) * 14.0 - 8.0 * sin(t * PI) - k * 4.0)
				pts.append(Vector2(px, GRATE_Y + 2.0 + jitter))
			draw_polyline(pts, ARC_CYAN if k % 2 == 0 else LIVE, 3.0 if k == 0 else 2.2, true)
	elif station2_material != "":
		_draw_bar(Vector2(GRATE_X, GRATE_Y + 4.0), GRATE_HALF_W * 1.9, station2_material, 24.0)
		draw_line(Vector2(GRATE_X - 80, GRATE_Y - 12), Vector2(GRATE_X + 80, GRATE_Y - 12), Color("#35e065", 0.55), 2.5, true)
	if held_material != "" and station2_material == "" and _near_grate_edge():
		draw_rect(gr.grow(6), Color("#ffaa44") if is_grate_live() else LIVE, false, 3.0)


func _draw_station3() -> void:
	if station3_material != "":
		draw_set_transform(TERMINAL3_POS, PI * 0.5)
		_draw_bar(Vector2.ZERO, 52.0, station3_material, 13.0)
		draw_set_transform(Vector2.ZERO)
	elif station1_material != "":
		var p := 0.5 + 0.5 * sin(_time * 10.0)
		draw_circle(TERMINAL3_POS, 9.0 + 3.0 * p, Color(ARC_CYAN, 0.45))
	if held_material != "" and station3_material == "" and _near_x(STATION3_X, 95.0):
		draw_arc(TERMINAL3_POS, 42.0, 0, TAU, 36, LIVE, 3.0, true)
	if powered:
		var motor := Vector2(1176, 168)
		draw_circle(motor, 34.0 + 4.0 * sin(_time * 6.0), Color(LIVE, 0.25))


func _draw_held_on_ali() -> void:
	if held_material == "" or _player == null:
		return
	var facing := -1.0 if (_player.get_node("AnimatedSprite2D") as AnimatedSprite2D).flip_h else 1.0
	var hand_pos := _player.position + Vector2(facing * 24.0, -18.0)
	_draw_bar(hand_pos, 64.0, held_material, 12.0)
	var label := String(_mat_info(held_material).get("label", ""))
	draw_string(ThemeDB.fallback_font, _player.position + Vector2(-34, -84), label, HORIZONTAL_ALIGNMENT_CENTER, 68, 15, LIVE, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)


func _draw() -> void:
	# Glowing current pulses along the painted copper cable.
	_draw_pulses(PackedVector2Array([Vector2(142, 492), Vector2(215, 524), Vector2(390, 514), Vector2(414, 444), Vector2(444, 434)]), LIVE)
	if station1_material != "":
		_draw_pulses(PackedVector2Array([Vector2(508, 434), Vector2(544, 446), Vector2(564, 512), Vector2(685, 512), Vector2(920, 512), Vector2(1078, 500), Vector2(1092, 422)]), ARC_CYAN if is_grate_live() else LIVE)
	if powered:
		_draw_pulses(PackedVector2Array([Vector2(1092, 370), Vector2(1112, 265), Vector2(1148, 172)]), LIVE)

	_draw_rack_items()
	_draw_station1()
	_draw_station2_grate()
	_draw_station3()
	_draw_held_on_ali()

	if _reject_timer > 0.0:
		var c := _reject_pos + Vector2(0, sin(_time * 4.0) * 3.0)
		draw_circle(c, 20.0, Color(0.10, 0.12, 0.16, 0.6))
		draw_arc(c, 20.0, 0.0, TAU, 36, Color("#f0524a"), 3.5, true)
		draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), Color("#f0524a"), 4.5, true)
		draw_line(c + Vector2(9, -9), c + Vector2(-9, 9), Color("#f0524a"), 4.5, true)

	for sp in _sparks:
		draw_circle(sp["pos"], 3.2, Color(1.0, 0.85, 0.35, clampf(float(sp["life"]) * 1.6, 0.0, 1.0)))
