extends Node2D

const PADS := [347.0, 853.0]
const HALF_WIDTH := 64.0
const FLOOR_Y := 545.0
const GOLD := Color("#ffcf70")
const LIVE := Color("#63ffe0")
const OFFER := preload("res://assets/conductors/voice/salim_offer.wav")
const TREASURE := preload("res://assets/conductors/voice/salim_treasure.wav")
const ANSWER := preload("res://assets/conductors/voice/salim_ok.wav")

@onready var ali: CharacterBody2D = $"../Player"
@onready var salim = $"../Salim"
@onready var mentor: FlashbackMentor = $"../FlashbackMentor"
@onready var door: AnimatableBody2D = $"../ElectricDoor"
@onready var portal: Area2D = $"../ExitPortal"
var sfx: SfxManager
var pressed := [false, false]
var selected := false
var destination := -1
var latched := false
var powered := false
var lifting := false
var circuit := preload("res://scripts/series_circuit.gd").new()
var _taps := {}
var _tried := false
var _reminded := false
var _offer_left := 0.0
var _clock := 0.0

func _ready() -> void:
	add_child(circuit)
	z_index = 5
	circuit.z_as_relative = false
	# Distance to the exit isn't progress here, and this bar obscures the return lead.
	get_parent().ready.connect(func(): get_parent()._progress_bar.hide(), CONNECT_ONE_SHOT)
	mentor.flashback_started.connect(func(_title):
		_reminded = true
		salim.speaking = false
	)

func _hint(text: String) -> void:
	get_parent()._hint_label.text = text

# Listen alongside MobileHUD. A drag, including a drag starting on Salim,
# remains a movement gesture for Ali.
func _input(event: InputEvent) -> void:
	if latched:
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
				_tap(get_canvas_transform().affine_inverse() * event.position)

func _tap(point: Vector2) -> void:
	if selected and absf(point.y - FLOOR_Y) <= 56:
		for i in PADS.size():
			if absf(point.x - PADS[i]) <= HALF_WIDTH + 12:
				destination = i
				mentor.dismiss()
				sfx.play_voice(ANSWER)
				salim.command(PADS[i])
				selected = false
				salim.speaking = false
				_offer_left = 0.0
				_hint("خلّي علي يقف على الزر التاني.")
				return
	if Rect2(salim.position - Vector2(53, 76), Vector2(106, 141)).has_point(point):
		if salim.speaking:
			sfx.stop_voice()
		selected = not selected
		salim.listening = selected
		mentor.dismiss()
		_offer_left = 0.0
		salim.speaking = false
		sfx.play("climb_grab", -15.0, 1.15)
		_hint("المس الزر اللي عايز سليم يقف عليه." if selected else "المس سليم وبعدين المس زر من الاتنين.")

func _physics_process(delta: float) -> void:
	_clock += delta
	for i in PADS.size():
		var by_ali := ali.is_on_floor() and absf(ali.position.x - PADS[i]) <= HALF_WIDTH
		var by_salim: bool = absf(salim.feet.x - PADS[i]) <= HALF_WIDTH
		var down := by_ali or by_salim
		if down != pressed[i]:
			pressed[i] = down
			sfx.play("switch_lock", -10.0, 1.05 if down else 0.82)
	powered = circuit.advance(delta)
	if powered:
		sfx.set_loop_target("series_coil", 0.38 if salim.won else 0.90)
	if lifting:
		sfx.set_loop_target("gate_grind", 0.45, 0.9)
	if not latched:
		if powered:
			_unlock()
		elif destination < 0 and not selected:
			_teach(delta)
	queue_redraw()

func _teach(delta: float) -> void:
	if not _tried and pressed.has(true) and not mentor.is_showing():
		_tried = true
		salim.speaking = true
		_offer_left = OFFER.get_length() + 0.25
		sfx.play_voice(OFFER)
		_hint("سليم • طب ما أنا واقف بتفرج عليك ليه؟ قولّي أعمل إيه!")
	if _offer_left > 0:
		_offer_left -= delta
		if _offer_left <= 0:
			salim.speaking = false
			_hint("المس سليم، وبعدين المس الزر اللي عايزه يقف عليه.")
			if not _reminded:
				mentor.replay_current()

func _unlock() -> void:
	latched = true
	selected = false
	_taps.clear()
	mentor.dismiss()
	salim.speaking = false
	salim.listening = false
	_hint("علي • شوفت يا سليم؟ لولاك مكنتش هعرف أعدّي!")
	var lift := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	lift.tween_interval(0.26)
	lift.tween_callback(func():
		sfx.play("iron_hit", -13.0, 1.14)
		lifting = true
	)
	lift.tween_property(door, "position:y", door.position.y - 235.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	lift.tween_callback(func():
		lifting = false
		sfx.play("dull_thud", -10.0, 0.85)
		salim.celebrate()
	)
	lift.tween_interval(0.94)
	lift.tween_callback(func():
		mentor.dismiss()
		salim.speaking = true
		sfx.play_voice(TREASURE)
		_hint("سليم • افتكر الكلام ده لما نيجي نقسم الكنز!")
	)
	lift.tween_interval(TREASURE.get_length() + 0.15)
	lift.tween_callback(func():
		salim.speaking = false
		_hint("الباب اتثبّت مفتوح. عدّي من البوابة يا علي!")
		portal.set_deferred("monitoring", true)
	)

func _draw() -> void:
	if not latched and (selected or (_tried and destination < 0)):
		var center: Vector2 = salim.position + Vector2(0, -82 + 4*sin(_clock*4))
		draw_colored_polygon(PackedVector2Array([center + Vector2(-13,-10), center + Vector2(13,-10), center + Vector2(0,6)]), LIVE if selected else GOLD)
		if selected:
			draw_arc(salim.position, 69, 0, TAU, 64, LIVE, 3, true)
