extends Node2D

const PADS := [256.0, 542.0, 925.0]
const HALF_WIDTH := 64.0
const FLOOR_Y := 545.0
const GOLD := Color("#ffcf70")
const LIVE := Color("#63ffe0")
const OFFER: AudioStream = null
const EVEN: AudioStream = null
const ANSWER: AudioStream = null
const DOOR_HALF: AudioStream = null
const USE_CRATE: AudioStream = null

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
	get_parent()._hint_label.text = text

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
					_hint("The gate is closed. Pick a switch on this side.")
					return
				idle_time = 0
				destination = i
				mentor.dismiss()
				if ANSWER != null:
					sfx.play_voice(ANSWER)
				salim.command(PADS[i])
				selected = false
				salim.speaking = false
				_offer_left = 0.0
				if i == 1:
					_hint("Great! Push the crate onto switch 1 to hold the first gate open, then walk to switch 3.")
				else:
					_hint("Use the crate or Ali to press the other switch so current flows.")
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
		_hint("Tap the switch you want Salim to stand on." if selected else "Tap Salim, then tap a switch in the circuit.")

func _physics_process(delta: float) -> void:
	_clock += delta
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
		_hint("First gate open! It lowers slowly without power... leave the crate on 1 and walk to 3.")
	if _gate1_hinted and not _gate1_dropped_hinted and not gate1_powered and first_gate.position.y > GATE_OPEN_Y + 35.0 and not salim_escaping and not latched:
		_gate1_dropped_hinted = true
		_hint("Power lost, so the first gate is lowering! Put the crate on 1 and Salim on 2.")

	# When BOTH Gate 1 and Gate 2 are open, Salim sprints right behind Ali toward the exit before the last door closes!
	if not salim_escaping and not latched and first_gate.position.y <= GATE_OPEN_Y + 35.0 and door.position.y <= GATE_OPEN_Y + 35.0:
		salim_escaping = true
		selected = false
		_taps.clear()
		mentor.dismiss()
		portal.monitoring = true
		salim.run_to(1150.0)
		if EVEN != null:
			sfx.play_voice(EVEN)
		_hint("Ali • Both gates are open! Run after me, Salim, before the last gate closes!")

	if salim_escaping:
		# Salim keeps following Ali toward the gate while the door is still passable.
		var target_x := clampf(maxf(ali.position.x - 28.0, 1145.0), 960.0, 1155.0)
		salim.target = target_x
		if door.position.y >= 340.0 and ali.position.x < 1100.0:
			# Missed the closing window: reset cleanly so player can reopen without soft-lock.
			salim_escaping = false
			portal.monitoring = false
			_hint("The last gate closed too soon! Open them again and run together before it shuts.")
		elif salim.feet.x >= 1120.0:
			latched = true
			salim.celebrate()

	if not latched and not salim_escaping:
		idle_time += delta
		if not _gate1_hinted and destination < 0 and not selected:
			_teach(delta)
		if idle_time >= 30 and not selected and stage != _hinted_stage:
			_hinted_stage = stage
			_hint("Push the wooden crate onto switch 1, put Salim on switch 2, and walk to switch 3 so both gates open!")
			idle_time = 0
			if not mentor.is_showing() and not _reminded:
				mentor.replay_current()
	queue_redraw()


func _finish_celebration() -> void:
	_hint("Ali • See, Salim? Without you and that crate I never would have made it!")
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_interval(1.2)
	t.tween_callback(func():
		mentor.dismiss()
		salim.celebrate()
		salim.speaking = true
		if EVEN != null:
			sfx.play_voice(EVEN)
		_hint("Salim • Now we're even! Let's head out the door, Ali!")
	)
	t.tween_interval((EVEN.get_length() + 0.35 if EVEN != null else 2.4))
	t.tween_callback(func():
		salim.speaking = false
		portal.monitoring = true
	)

func _teach(delta: float) -> void:
	if not _tried and pressed.has(true) and not mentor.is_showing():
		_tried = true
		salim.speaking = true
		_offer_left = (OFFER.get_length() + 0.25 if OFFER != null else 2.4)
		if OFFER != null:
			sfx.play_voice(OFFER)
		_hint("Salim • Why am I just standing here watching? Tell me how to help!")
	if _offer_left > 0:
		_offer_left -= delta
		if _offer_left <= 0:
			salim.speaking = false
			_hint("Tap Salim, then tap the switch you want him to stand on.")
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
		_hint("The first gate is locked open. Watch the wires under your feet.")
	elif stage == 1:
		salim.speaking = true
		if DOOR_HALF != null:
			sfx.play_voice(DOOR_HALF)
		_hint("Salim • What?! The gate stopped halfway... the last lock is wired to all 3 switches together!")
	else:
		_hint("Ali • You're the most important part of this circuit, Salim!")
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
			_hint("The second gate has its own circuit. Which two switches connect to it?")
		else:
			stage = 2
			idle_time = 0
			salim.speaking = false
			if USE_CRATE != null:
				sfx.play_voice(USE_CRATE)
			_hint("Ali • Three switches and only two of us? Push the crate onto one, put Salim on another, and stand on the third!")
	)
	if not latched:
		return
	lift.tween_callback(func():
		_hint("Ali • See, Salim? Without you and that crate I never would have made it!")
	)
	lift.tween_interval(2.9)
	lift.tween_callback(func():
		mentor.dismiss()
		salim.celebrate()
		salim.speaking = true
		if EVEN != null:
			sfx.play_voice(EVEN)
		_hint("Salim • Now we're even, genius! One hand can't clap alone!")
	)
	lift.tween_interval((EVEN.get_length() + 0.15 if EVEN != null else 2.2))
	lift.tween_callback(func():
		salim.speaking = false
		_hint("The gate is locked open. Walk through, Ali!")
		portal.set_deferred("monitoring", true)
	)

func _draw() -> void:
	if not latched and (selected or (_tried and destination < 0) or (stage == 1 and destination == 0)):
		var center: Vector2 = salim.position + Vector2(0, -82 + 4*sin(_clock*4))
		draw_colored_polygon(PackedVector2Array([center + Vector2(-13,-10), center + Vector2(13,-10), center + Vector2(0,6)]), LIVE if selected else GOLD)
		if selected:
			draw_arc(salim.position, 69, 0, TAU, 64, LIVE, 3, true)
