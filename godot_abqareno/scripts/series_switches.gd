extends Node2D

const PADS := [256.0, 542.0, 925.0]
const HALF_WIDTH := 64.0
const FLOOR_Y := 545.0
const GOLD := Color("#ffcf70")
const LIVE := Color("#63ffe0")
const OFFER := preload("res://assets/conductors/voice/salim_offer.wav")
const EVEN := preload("res://assets/conductors/voice/salim_even.wav")
const ANSWER := preload("res://assets/conductors/voice/salim_ok.wav")
const DOOR_HALF := preload("res://assets/conductors/voice/salim_door_half.wav")
const USE_CRATE := preload("res://assets/conductors/voice/ali_use_crate.wav")

@onready var ali: CharacterBody2D = $"../Player"
@onready var salim = $"../Salim"
@onready var mentor: FlashbackMentor = $"../FlashbackMentor"
@onready var door: AnimatableBody2D = $"../ElectricDoor"
@onready var portal: Area2D = $"../ExitPortal"
var sfx: SfxManager
const GATE_CLOSED_Y := 430.0
const GATE_OPEN_Y := 195.0
const GATE_RISE_SPEED := 175.0
const GATE_DROP_SPEED := 44.0
const EXIT_DROP_SPEED := 36.0

@onready var first_gate: AnimatableBody2D = $"../FirstGate"
@onready var crate: RigidBody2D = get_node_or_null("../Crate")
var stage := 0
var pressed := [false, false, false]
var idle_time := 0.0
var _prompted := false
var _hinted_stage := -1
var selected := false
var destination := -1
var latched := false
var salim_escaping := false
var gate1_powered := false
var gate2_powered := false
var powered := false
var lifting := false
var _gate1_hinted := false
var _gate1_dropped_hinted := false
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
	get_parent()._hint_label.text = LocaleManager.tr_text(text)

# Listen alongside MobileHUD. A drag, including a drag starting on Salim,
# remains a movement gesture for Ali.
func _input(event: InputEvent) -> void:
	if latched or salim_escaping:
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
	if selected and absf(point.y - FLOOR_Y) <= 67:
		for i in PADS.size():
			if absf(point.x - PADS[i]) <= HALF_WIDTH + 12:
				if i == 2 and first_gate.position.y > 260.0:
					_hint("الباب مقفول. اختار زر قبل الباب.")
					return
				idle_time = 0
				destination = i
				mentor.dismiss()
				sfx.play_voice(ANSWER)
				salim.command(PADS[i])
				selected = false
				salim.speaking = false
				_offer_left = 0.0
				if i == 1:
					_hint("ممتاز! زُقّ الصندوق على الزر ١ عشان الباب الأول يفضل مفتوح، وبعدين امشِ للزر ٣.")
				else:
					_hint("خلّي الصندوق أو علي يضغط الزر التاني عشان التيار يعدّي.")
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
		_hint("المس الزر اللي عايز سليم يقف عليه." if selected else "المس سليم وبعدين المس زر في الدايرة.")

func _physics_process(delta: float) -> void:
	_clock += delta
	if sfx != null and sfx.is_voice_playing():
		salim.speaking = sfx.speaking_as("salim")
	elif _offer_left <= 0.0 and not lifting:
		salim.speaking = false
	for i in PADS.size():
		var by_ali := ali.is_on_floor() and absf(ali.position.x - PADS[i]) <= HALF_WIDTH
		var by_salim: bool = absf(salim.feet.x - PADS[i]) <= HALF_WIDTH
		var by_crate: bool = crate != null and absf(crate.position.x - PADS[i]) <= HALF_WIDTH and crate.position.y >= FLOOR_Y - 42.0
		var down := by_ali or by_salim or by_crate
		if down != pressed[i]:
			pressed[i] = down
			sfx.play("switch_lock", -10.0, 1.05 if down else 0.82)
	powered = circuit.advance(delta)
	gate1_powered = pressed[0] and pressed[1]
	gate2_powered = pressed[1] and pressed[2]
	stage = 2 if (gate1_powered and gate2_powered) else (1 if (first_gate.position.y < 320.0 or ali.position.x > first_gate.position.x) else 0)

	# Continuous physics: powered gates rise; unpowered gates drop slowly!
	var g1_prev := first_gate.position.y
	if gate1_powered:
		first_gate.position.y = move_toward(first_gate.position.y, GATE_OPEN_Y, GATE_RISE_SPEED * delta)
	else:
		# Don't crush a character standing directly under the gate.
		var under_g1 := absf(ali.position.x - first_gate.position.x) < 74.0 or absf(salim.feet.x - first_gate.position.x) < 74.0
		if not under_g1:
			first_gate.position.y = move_toward(first_gate.position.y, GATE_CLOSED_Y, GATE_DROP_SPEED * delta)

	var g2_prev := door.position.y
	if gate2_powered:
		door.position.y = move_toward(door.position.y, GATE_OPEN_Y, GATE_RISE_SPEED * delta)
	else:
		# Last door ALSO drops slowly when electricity stops (no magic hold).
		var under_g2 := absf(ali.position.x - door.position.x) < 74.0 or absf(salim.feet.x - door.position.x) < 74.0
		if not under_g2:
			var drop_spd := EXIT_DROP_SPEED if salim_escaping else GATE_DROP_SPEED
			door.position.y = move_toward(door.position.y, GATE_CLOSED_Y, drop_spd * delta)

	lifting = first_gate.position.y < g1_prev or door.position.y < g2_prev
	if powered:
		sfx.set_loop_target("series_coil", 0.38 if salim.won else 0.90)
	if lifting or first_gate.position.y > g1_prev or door.position.y > g2_prev:
		sfx.set_loop_target("gate_grind", 0.45 if lifting else 0.25, 0.9 if lifting else 0.72)

	if not _gate1_hinted and first_gate.position.y <= GATE_OPEN_Y + 25.0:
		_gate1_hinted = true
		_hint("الباب الأول اتفتح! لو الكهرباء فصلت هينزل ببطء… سيب الصندوق على الزر ١ وامشِ للزر ٣.")
	if _gate1_hinted and not _gate1_dropped_hinted and not gate1_powered and first_gate.position.y > GATE_OPEN_Y + 35.0 and not salim_escaping and not latched:
		_gate1_dropped_hinted = true
		_hint("الكهرباء فصلت فالباب الأول بينزل ببطء! زُقّ الصندوق على الزر ١ وخلّي سليم على الزر ٢.")

	# When BOTH Gate 1 and Gate 2 are open, Salim sprints right behind Ali toward the exit before the last door closes!
	if not salim_escaping and not latched and first_gate.position.y <= GATE_OPEN_Y + 35.0 and door.position.y <= GATE_OPEN_Y + 35.0:
		salim_escaping = true
		selected = false
		_taps.clear()
		mentor.dismiss()
		portal.monitoring = true
		salim.run_to(1150.0)
		# Never substitute Selim's victory line for Ali's instruction.
		sfx.play_voice(LocaleManager.dialogue_cue("ali_run"))
		_hint("علي • البابين مفتوحين! اجري ورايا يا سليم قبل ما الباب الأخير يقفل!")

	if salim_escaping:
		# Salim keeps following Ali toward the gate while the door is still passable.
		var target_x := clampf(maxf(ali.position.x - 28.0, 1145.0), 960.0, 1155.0)
		salim.target = target_x
		if door.position.y >= 340.0 and ali.position.x < 1100.0:
			# Missed the closing window: reset cleanly so player can reopen without soft-lock.
			salim_escaping = false
			portal.monitoring = false
			_hint("الباب الأخير قفل قبل ما نلحق! نرجع نفتحهم تاني ونجري سوا قبل ما يقفل.")
		elif salim.feet.x >= 1120.0:
			latched = true
			salim.celebrate()

	if not latched and not salim_escaping:
		idle_time += delta
		if not _gate1_hinted and destination < 0 and not selected:
			_teach(delta)
		if idle_time >= 30 and not selected and stage != _hinted_stage:
			_hinted_stage = stage
			_hint("زُقّ الصندوق الخشب على الزر ١، وخلّي سليم على الزر ٢، وامشِ للزر ٣ عشان البابين يفتحوا وسليم يجري!")
			idle_time = 0
			if not mentor.is_showing() and not _reminded:
				mentor.replay_current()
	queue_redraw()


func _finish_celebration() -> void:
	_hint("علي • شوفت يا سليم؟ لولاك ولولا الصندوق مكنتش هعرف أعدّي!")
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_interval(1.2)
	t.tween_callback(func():
		mentor.dismiss()
		salim.celebrate()
		salim.speaking = true
		sfx.play_voice(EVEN)
		_hint("سليم • كده بقينا خالصين! يلا نطلع من الباب يا علي!")
	)
	t.tween_interval(LocaleManager.voice_duration(EVEN) + 0.35)
	t.tween_callback(func():
		salim.speaking = false
		portal.monitoring = true
	)

func _teach(delta: float) -> void:
	if not _tried and pressed.has(true) and not mentor.is_showing():
		_tried = true
		salim.speaking = true
		_offer_left = LocaleManager.voice_duration(OFFER) + 0.25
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
	latched = stage == 2
	lifting = true
	var gate := first_gate if stage == 0 else door
	var lift_dist := 235.0 if stage == 0 else (55.0 if stage == 1 else 180.0)
	var lift_time := 1.4 if stage == 0 else (0.75 if stage == 1 else 1.25)
	selected = false
	_taps.clear()
	mentor.dismiss()
	salim.speaking = false
	salim.listening = false
	if stage == 0:
		_hint("الباب الأول اتفتح واتثبّت. راقب الأسلاك تحت رجليك.")
	elif stage == 1:
		salim.speaking = true
		sfx.play_voice(DOOR_HALF)
		_hint("سليم • إيه ده! الباب اترفع حتة ووقف… القفل الأخير متوصّل بالـ ٣ زراير مع بعض!")
	else:
		_hint("علي • إنت أهم جزء في الدايرة يا سليم!")
	var lift := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	lift.tween_interval(0.26)
	lift.tween_callback(func():
		sfx.play("iron_hit", -13.0, 1.14)
	)
	lift.tween_property(gate, "position:y", gate.position.y - lift_dist, lift_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	lift.tween_callback(func():
		lifting = false
		sfx.play("dull_thud", -10.0, 0.85)
		if latched:
			salim.command(1050)
		elif stage == 0:
			stage = 1
			idle_time = 0
			_hint("الباب التاني له دايرة تانية. إيه الزرّين اللي متوصلين بيه؟")
		else:
			stage = 2
			idle_time = 0
			salim.speaking = false
			sfx.play_voice(USE_CRATE)
			_hint("علي • ٣ زراير وإحنا اتنين بس؟ زُقّ الصندوق الخشب على زر، وسليم على زر، وإنت على التالت!")
	)
	if not latched:
		return
	lift.tween_callback(func():
		_hint("علي • شوفت يا سليم؟ لولاك ولولا الصندوق مكنتش هعرف أعدّي!")
	)
	lift.tween_interval(2.9)
	lift.tween_callback(func():
		mentor.dismiss()
		salim.celebrate()
		salim.speaking = true
		sfx.play_voice(EVEN)
		_hint("سليم • كده بقينا خالصين يا عبقري! إيد لوحدها متسقفش!")
	)
	lift.tween_interval(LocaleManager.voice_duration(EVEN) + 0.15)
	lift.tween_callback(func():
		salim.speaking = false
		_hint("الباب اتثبّت مفتوح. عدّي من البوابة يا علي!")
		portal.set_deferred("monitoring", true)
	)

func _draw() -> void:
	if not latched and (selected or (_tried and destination < 0) or (stage == 1 and destination == 0)):
		var center: Vector2 = salim.position + Vector2(0, -82 + 4*sin(_clock*4))
		draw_colored_polygon(PackedVector2Array([center + Vector2(-13,-10), center + Vector2(13,-10), center + Vector2(0,6)]), LIVE if selected else GOLD)
		if selected:
			draw_arc(salim.position, 69, 0, TAU, 64, LIVE, 3, true)
