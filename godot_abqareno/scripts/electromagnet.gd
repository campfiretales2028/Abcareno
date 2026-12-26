extends Node2D
## «قوة المغناطيس» — Discovery-First Open-System Electromagnet Workshop.
## No linear phase-locking or auto-selected answers:
## 1. Free Crane (Q/F or buttons + ON/OFF): ignores wood, lifts iron when close, drops in chasm -> respawns,
##    drops on orange latch -> opens Bridge 1.
## 2. Strength Dial (0 / 1x / 2x): 1x rattles heavy iron block; 2x lifts it; 0/1x lowers it back down.
## 3. Real Magnetic Poles (N Red / S Blue): Cart has a visible N (Red) pole on its left face.
##    Player must explicitly choose S (Blue) to attract it, then N (Red) while riding to repel across Chasm 2.
## 4. Transfer Check (Final Door Lock): Visible S (Blue) magnetic bolt on the right platform —
##    player chooses N (Red) to attract & unlock Bridge 2 with no upfront spoiler hint.

const FLOOR_Y := 472.0
const PAD1_POS := Vector2(256, 468)
const WOOD_X := 165.0
const IRON_SIZE := Vector2(72, 76)
const IRON_START_POS := Vector2(305.0, FLOOR_Y - IRON_SIZE.y * 0.5 + 4.0)
const LATCH1_POS := Vector2(452, 468)
const BOOSTER_POS := Vector2(545, 425)
const HEAVY_X := 640.0
const HEAVY_REST_Y := 352.0
const HEAVY_LIFT_Y := 232.0
const POLARITY_POS := Vector2(720, 442)
const COIL_H_POS := Vector2(815, 456)
const CART_LEFT_X := 896.0
const CART_RIGHT_X := 972.0
const LEVER_POS := Vector2(1222, 448)
const CRANE_Y := 164.0
const CRANE_MIN_X := 155.0
const CRANE_MAX_X := 468.0

const LIVE := Color("#69ffec")
const GOLD := Color("#ffcf70")
const POLE_N := Color("#e84238")  # Red = North (N)
const POLE_S := Color("#2b8be8")  # Blue = South (S)
const INK := Color("#17232c")

const TEX_CRANE := preload("res://assets/conductors/magnet_crane.png")
const TEX_IRON_CRATE := preload("res://assets/conductors/magnet_crate_iron.png")
const TEX_HEAVY := preload("res://assets/conductors/magnet_heavy_block.png")
const TEX_CART := preload("res://assets/conductors/magnet_cart.png")

const V_OK := preload("res://assets/conductors/voice/salim_ok.wav")
const V_WOOD := preload("res://assets/conductors/voice/salim_magnet_wood.wav")
const V_LATCH := preload("res://assets/conductors/voice/ali_magnet_latch.wav")
const V_WEAK := preload("res://assets/conductors/voice/salim_magnet_weak.wav")
const V_BOOST := preload("res://assets/conductors/voice/ali_magnet_boost.wav")
const V_POLE_SAME := preload("res://assets/conductors/voice/salim_pole_same.wav")
const V_TRANSFER_WIN := preload("res://assets/conductors/voice/ali_transfer_win.wav")
const V_STRANDED := preload("res://assets/conductors/voice/salim_stranded.wav")
const V_GRANDPA_BOOST := preload("res://assets/conductors/voice/grandpa_magnet_boost.wav")

@onready var ali: AbqarenoPlayer = $"../Player"
@onready var salim = $"../Salim"
@onready var heavy_block: AnimatableBody2D = $"../HeavyBlock"
@onready var chasm1_barrier: CollisionShape2D = $"../Chasm1Barrier/CollisionShape2D"
@onready var chasm2_barrier: CollisionShape2D = $"../Chasm2Barrier/CollisionShape2D"
@onready var bridge1_shape: CollisionShape2D = $"../Bridge1/CollisionShape2D"
@onready var bridge2_shape: CollisionShape2D = $"../Bridge2/CollisionShape2D"
@onready var rail_cart: AnimatableBody2D = $"../RailCart"
@onready var mentor: FlashbackMentor = $"../FlashbackMentor"
@onready var portal: Area2D = $"../ExitPortal"
@onready var spawn := ali.position

var sfx: SfxManager

# Independent open-system physical states (no scripted phase locks)
var selected := false
var pad1_down := false
var crane_x := 305.0
var crane_target_x := 305.0
var crane_on := false
var crate_pos := IRON_START_POS
var crate_vel_y := 0.0
var crate_held := false
var latch1_hit := false
var bridge1_ext := 0.0

var booster_level := 0  # 0 = OFF, 1 = 1x (weak), 2 = 2x (strong)
var _heavy_base_y := HEAVY_REST_Y
var coil_pole := 0      # 0 = OFF, 1 = N (Red), -1 = S (Blue)
var cart_pulled := false
var cart_launched := false
var cart_bump_timer := 0.0

var lock_pole := 0      # 0 = OFF, 1 = N (Red), -1 = S (Blue) — Transfer Check on right platform
var lock_bolt := 0.0    # 0.0 = locked, 1.0 = unlocked (attracted by N pole)
var lock_bump_timer := 0.0
var bridge2_ext := 0.0
var salim_reunited := false

# Discovery-first hint & misconception tracking
var _clock := 0.0
var _idle := 0.0
var _nudge_stage := -1
var _wood_tries := 0
var _weak_tries := 0
var _wrong_pole_tries := 0
var _wrong_lock_tries := 0
var _boost_explained := false
var _stranded_spoken := false
var _transfer_spoken := false
var _taps: Dictionary = {}
var _hud_layer: CanvasLayer
var _btns: Array[Button] = []


func _ready() -> void:
	z_index = 4
	if sfx == null:
		sfx = get_parent().get_node_or_null("SfxManager")
	get_parent().ready.connect(_on_parent_ready, CONNECT_ONE_SHOT)
	_build_hud()


func _on_parent_ready() -> void:
	get_parent()._progress_bar.hide()
	var hud = get_node("../HUD/MobileHUD")
	for b in _btns:
		hud.button_zones.append(b)
	portal.player_reached.connect(func(): _hud_layer.hide())
	_hint("استكشف أدوات الورشة المغناطيسية مع سليم.")


func _hint(line: String) -> void:
	get_parent()._hint_label.text = LocaleManager.tr_text(line)


func _play_voice(stream: AudioStream) -> void:
	if sfx != null and stream != null:
		sfx.play_voice(stream)


func _on_left_platform() -> bool:
	return ali.is_on_floor() and ali.position.x <= 345.0


func _on_island() -> bool:
	return ali.is_on_floor() and ali.position.x >= 408.0 and ali.position.x <= 860.0


func _on_right_platform() -> bool:
	return ali.is_on_floor() and ali.position.x >= 1004.0


func _on_cart() -> bool:
	return ali.is_on_floor() and absf(ali.position.x - rail_cart.position.x) <= 52.0 and absf(ali.position.y - (rail_cart.position.y - 36.0)) <= 24.0


func _near_booster() -> bool:
	return _on_island() and absf(ali.position.x - BOOSTER_POS.x) <= 105.0


func _near_polarity() -> bool:
	var salim_at_switch: bool = absf(salim.feet.x - POLARITY_POS.x) <= 75.0
	return (_on_island() and absf(ali.position.x - POLARITY_POS.x) <= 105.0) or (_on_cart() and salim_at_switch)


func _near_lock() -> bool:
	return _on_right_platform() and absf(ali.position.x - LEVER_POS.x) <= 130.0


# --- Player Actions (All open & non-spoiling) ---

func move_crane(dir: int) -> void:
	if not pad1_down:
		_hint("الونش محتاج كهرباء من المفتاح الأرضي.")
		return
	_idle = 0.0
	crane_target_x = clampf(crane_target_x + dir * 72.0, CRANE_MIN_X, CRANE_MAX_X)
	if sfx != null:
		sfx.play("dull_thud", -13.0, 0.92)


func set_crane_x(x: float) -> void:
	if not pad1_down:
		return
	_idle = 0.0
	crane_target_x = clampf(x, CRANE_MIN_X, CRANE_MAX_X)


func toggle_crane_magnet() -> void:
	if not pad1_down:
		_hint("شغّل المفتاح الأرضي الأول لتوصيل الكهرباء للونش.")
		return
	_idle = 0.0
	crane_on = not crane_on
	if sfx != null:
		sfx.play("switch_lock", -7.0, 1.15 if crane_on else 0.85)
	if crane_on:
		if absf(crane_x - WOOD_X) <= 44.0 and not crate_held:
			_wood_tries += 1
			if _wood_tries == 1:
				_play_voice(V_WOOD)
				_hint("الخشب مش بيتحرك! المغناطيس بيجذب الحديد بس.")
		elif not latch1_hit and absf(crane_x - crate_pos.x) <= 44.0:
			crate_held = true
			crate_vel_y = 0.0
	else:
		crate_held = false


func set_booster(level: int) -> void:
	if not _near_booster():
		return
	_idle = 0.0
	booster_level = clampi(level, 0, 2)
	if sfx != null:
		sfx.play("switch_lock", -6.0, 0.9 + booster_level * 0.18)
	if booster_level == 1:
		_weak_tries += 1
		if _weak_tries == 1:
			_play_voice(V_WEAK)
			_hint("1x: الصندوق التقيل بيتهز بس! جرّب تزوّد شدة التيار.")
	elif booster_level == 2 and not _boost_explained:
		_boost_explained = true
		if sfx != null:
			sfx.play("checkpoint_ignite", -6.0, 1.1)
		_play_voice(V_BOOST)
		# Wait for Ali's line to finish before Grandpa's flashback starts (no voice cutoff).
		get_tree().create_timer(LocaleManager.voice_duration(V_BOOST) + 0.25).timeout.connect(func():
			if is_instance_valid(self) and is_instance_valid(mentor) and not mentor.is_showing():
				mentor.show_flashback(
					"شدة المغناطيس والأقطاب", "",
					"كل ما تزوّد التيار الكهربائي، قوة المغناطيس بتزيد… ولما تعكس الأقطاب، التجاذب بيتحول لتنافر يا علي!",
					V_GRANDPA_BOOST
				)
		)


func set_coil_pole(pole: int) -> void:
	if not _near_polarity():
		return
	_idle = 0.0
	coil_pole = clampi(pole, -1, 1)
	if _on_cart():
		# Salim flips the switch on the island for Ali while Ali rides the cart.
		salim.attention = 0.22
	if sfx != null:
		sfx.play("switch_lock", -6.0, 1.15 if coil_pole != 0 else 0.85)
	# Detect wrong pole misconception (trying N Red to pull an N Red cart already on far right,
	# or keeping S Blue while trying to leave from left edge).
	if coil_pole == 1 and rail_cart.position.x >= CART_RIGHT_X - 4.0 and not _on_cart():
		cart_bump_timer = 0.45
		_wrong_pole_tries += 1
		if _wrong_pole_tries >= 2:
			_play_voice(V_POLE_SAME)
			_hint("القطبين أحمر (N) زي بعض فبيتنافروا! إيه القطب اللي بيجذب الأحمر؟")
	elif coil_pole == -1 and rail_cart.position.x <= CART_LEFT_X + 4.0 and _on_cart():
		cart_bump_timer = 0.45
		_wrong_pole_tries += 1
		if _wrong_pole_tries >= 2:
			_play_voice(LocaleManager.dialogue_cue("salim_pole_opposite"))
			_hint("الأزرق (S) بيجذب الأحمر (N) فالعربية ثابتة مكانها! ازاي تزُقّها؟")


func set_lock_pole(pole: int) -> void:
	if not _near_lock() or lock_bolt >= 1.0:
		return
	_idle = 0.0
	lock_pole = clampi(pole, -1, 1)
	if sfx != null:
		sfx.play("switch_lock", -6.0, 1.15 if lock_pole != 0 else 0.85)
	# Lock bolt has a visible S (Blue) magnet -> N (Red) attracts & unlocks; S (Blue) repels & clanks!
	if lock_pole == -1:
		lock_bump_timer = 0.45
		_wrong_lock_tries += 1
		if sfx != null:
			sfx.play("iron_hit", -11.0, 0.8)
		if _wrong_lock_tries >= 2:
			_play_voice(V_POLE_SAME)
			_hint("القفل لونه أزرق (S)… لما تشغّل أزرق (S) بيتنافر ويقفل أكتر!")


func _input(event: InputEvent) -> void:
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
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_Q:
				move_crane(-1)
			KEY_F:
				move_crane(1)
			KEY_E:
				if _on_left_platform() and not pad1_down:
					_tap(PAD1_POS if selected else salim.position)
				elif _on_left_platform() and pad1_down and not latch1_hit:
					toggle_crane_magnet()
				elif _near_booster():
					set_booster((booster_level + 1) % 3)
			KEY_1:
				if _near_booster():
					set_booster(1)
				elif _near_polarity():
					set_coil_pole(1)  # N (Red)
				elif _near_lock():
					set_lock_pole(1)  # N (Red)
			KEY_2:
				if _near_booster():
					set_booster(2)
				elif _near_polarity():
					set_coil_pole(-1)  # S (Blue)
				elif _near_lock():
					set_lock_pole(-1)  # S (Blue)
			KEY_0:
				if _near_booster():
					set_booster(0)
				elif _near_polarity():
					set_coil_pole(0)


func _tap(point: Vector2) -> void:
	# Salim & Pad 1 selection (works whenever Salim is on left platform)
	if not latch1_hit:
		if selected and point.distance_to(PAD1_POS) < 80.0:
			selected = false
			mentor.dismiss()
			salim.command(PAD1_POS.x)
			_play_voice(V_OK)
			return
		elif Rect2(salim.position - Vector2(52, 72), Vector2(104, 144)).has_point(point):
			selected = not selected
			salim.listening = selected
			mentor.dismiss()
			if sfx != null:
				sfx.play("climb_grab", -14.0)
			return
		# Tap anywhere along the crane rail to slide the crane there
		if pad1_down and point.y < 310.0 and point.x >= CRANE_MIN_X - 30.0 and point.x <= CRANE_MAX_X + 30.0:
			set_crane_x(point.x)
			return
		if pad1_down and (absf(point.x - WOOD_X) < 42.0 or absf(point.x - crate_pos.x) < 48.0 or absf(point.x - LATCH1_POS.x) < 48.0) and point.y > 380.0:
			# Only toggle the magnet if the crane is already positioned above the tapped target;
			# otherwise slide the crane there first so it never drops the crate prematurely.
			if absf(crane_x - point.x) <= 36.0:
				toggle_crane_magnet()
			else:
				set_crane_x(point.x)
			return
	# Booster box tap cycles 0 -> 1x -> 2x -> 0
	if _near_booster() and point.distance_to(BOOSTER_POS) < 75.0:
		set_booster((booster_level + 1) % 3)
		return
	# Polarity switch tap: left side = N (Red), right side = S (Blue)
	if _near_polarity() and point.distance_to(POLARITY_POS) < 75.0:
		set_coil_pole(1 if point.x < POLARITY_POS.x else -1)
		return
	# Transfer check lock tap: left = N (Red), right = S (Blue)
	if _near_lock() and point.distance_to(LEVER_POS) < 85.0:
		set_lock_pole(1 if point.x < LEVER_POS.x else -1)


func _physics_process(delta: float) -> void:
	_clock += delta
	salim.speaking = sfx != null and sfx.speaking_as("salim")
	_idle += delta
	cart_bump_timer = maxf(0.0, cart_bump_timer - delta)
	lock_bump_timer = maxf(0.0, lock_bump_timer - delta)

	# Fall recovery
	if ali.position.y > 560.0:
		ali.position = spawn
		ali.velocity = Vector2.ZERO
		if sfx != null:
			sfx.play("dull_thud", -13.0)

	# Update spawn checkpoints cleanly
	if _on_island() and spawn.x < 420.0:
		spawn = Vector2(490.0, 445.0)
	if _on_right_platform():
		spawn = Vector2(1070.0, 445.0)
		if not _stranded_spoken:
			_stranded_spoken = true
			_idle = 0.0
			salim.speaking = true
			_play_voice(V_STRANDED)
			_hint("سليم على الجزيرة… بص على القفل المغناطيسي الأزرق (S) جنب الباب!")

	# Left pressure pad
	pad1_down = absf(salim.feet.x - PAD1_POS.x) < 55.0 or (ali.is_on_floor() and absf(ali.position.x - PAD1_POS.x) < 55.0)

	# 1. Crane motion & Iron Crate physics
	if pad1_down:
		crane_x = move_toward(crane_x, crane_target_x, 260.0 * delta)
		if crane_on and not crate_held and not latch1_hit and absf(crane_x - crate_pos.x) <= 40.0 and crate_pos.y > 390.0:
			crate_held = true
			crate_vel_y = 0.0
	else:
		if crate_held:
			crate_held = false
			crane_on = false

	if crate_held:
		crate_pos.x = move_toward(crate_pos.x, crane_x, 340.0 * delta)
		crate_pos.y = move_toward(crate_pos.y, CRANE_Y + 95.0, 260.0 * delta)
	elif not latch1_hit:
		var over_left := crate_pos.x <= 332.0
		var over_island := crate_pos.x >= 416.0
		var floor_limit := IRON_START_POS.y if (over_left or over_island) else 610.0
		if crate_pos.y < floor_limit:
			crate_vel_y += 980.0 * delta
			crate_pos.y = minf(floor_limit, crate_pos.y + crate_vel_y * delta)
			if crate_pos.y >= floor_limit:
				crate_vel_y = 0.0
				if floor_limit > 500.0:
					# Fell into Chasm 1 -> safe, instant respawn on left platform!
					crate_pos = IRON_START_POS
					if sfx != null:
						sfx.play("dull_thud", -12.0)
				else:
					if sfx != null:
						sfx.play("iron_hit", -8.0)
					if absf(crate_pos.x - LATCH1_POS.x) <= 44.0:
						latch1_hit = true
						crane_on = false
						_idle = 0.0
						_play_voice(V_LATCH)
						_hint("الصندوق الحديدي ضغط القفل البرتقالي وفتح الجسر الأول!")

	# Bridge 1 extends once latch1_hit
	if latch1_hit and bridge1_ext < 1.0:
		bridge1_ext = move_toward(bridge1_ext, 1.0, delta / 0.95)
		sfx.set_loop_target("gate_grind", 0.45)
		if bridge1_ext >= 1.0:
			bridge1_shape.disabled = false
			chasm1_barrier.disabled = true
			if sfx != null:
				sfx.play("iron_hit", -10.0)
			salim.command(486.0)

	# 2. Island Giant Coil & Heavy Block (0 = down, 1x = rattle, 2x = lift!)
	if booster_level == 2:
		_heavy_base_y = move_toward(_heavy_base_y, HEAVY_LIFT_Y, 170.0 * delta)
		heavy_block.position.y = _heavy_base_y
		var salim_pol_x := POLARITY_POS.x - 22.0
		if _heavy_base_y <= HEAVY_LIFT_Y + 12.0 and salim.feet.x < 680.0 and absf(salim.target - salim_pol_x) > 2.0 and not salim_reunited:
			salim.command(salim_pol_x)
	elif booster_level == 1:
		var under_heavy := absf(ali.position.x - HEAVY_X) < 58.0 or absf(salim.feet.x - HEAVY_X) < 58.0
		if not under_heavy:
			_heavy_base_y = move_toward(_heavy_base_y, HEAVY_REST_Y, 140.0 * delta)
		heavy_block.position.y = _heavy_base_y - (4.5 * absf(sin(_clock * 16.0)) if _heavy_base_y >= HEAVY_REST_Y - 2.0 else 0.0)
	else:
		var under_heavy := absf(ali.position.x - HEAVY_X) < 58.0 or absf(salim.feet.x - HEAVY_X) < 58.0
		if not under_heavy:
			_heavy_base_y = move_toward(_heavy_base_y, HEAVY_REST_Y, 220.0 * delta)
		heavy_block.position.y = _heavy_base_y

	# 3. Horizontal Wall Coil & Magnetized N-Pole Rail Cart (N=Red repels right, S=Blue attracts left)
	if coil_pole != 0:
		var prev_x := rail_cart.position.x
		var target_x := CART_RIGHT_X if coil_pole == 1 else CART_LEFT_X
		if coil_pole == 1 and cart_pulled and _on_cart():
			cart_launched = true
			chasm2_barrier.disabled = true
		rail_cart.position.x = move_toward(rail_cart.position.x, target_x, 185.0 * delta)
		if rail_cart.position.x <= CART_LEFT_X + 2.0:
			cart_pulled = true
		var dx := rail_cart.position.x - prev_x
		if _on_cart() and absf(dx) > 0.001:
			ali.position.x += dx

	# 4. Transfer Check: Right-side S (Blue) magnetic bolt -> N (Red) attracts & unlocks Bridge 2!
	if lock_pole == 1 and lock_bolt < 1.0:
		lock_bolt = move_toward(lock_bolt, 1.0, delta * 2.2)
		if lock_bolt >= 1.0 and not _transfer_spoken:
			_transfer_spoken = true
			if sfx != null:
				sfx.play("checkpoint_ignite", -6.0, 1.15)
			_play_voice(V_TRANSFER_WIN)
			_hint("فهمتها! القطبين المختلفين (N و S) بيتجاذبوا — الجسر التاني بيتمدّد!")

	if lock_bolt >= 1.0 and bridge2_ext < 1.0:
		bridge2_ext = move_toward(bridge2_ext, 1.0, delta / 1.0)
		sfx.set_loop_target("gate_grind", 0.5)
		if bridge2_ext >= 1.0:
			bridge2_shape.disabled = false
			if sfx != null:
				sfx.play("iron_hit", -10.0)
			salim.run_to(1115.0)

	if bridge2_ext >= 1.0 and not salim_reunited and salim.feet.x >= 1110.0:
		salim_reunited = true
		salim.celebrate()
		portal.monitoring = true
		_hint("سليم وصل! ادخل الباب يا علي!")

	# Coil audio hum when any electromagnet is energized
	if (pad1_down and crane_on) or booster_level > 0 or coil_pole != 0 or lock_pole != 0:
		sfx.set_loop_target("series_coil", 0.5)

	# Discovery-first delayed nudge (only after 25s of idle without progress — question, not answer!)
	if _idle >= 25.0:
		_idle = 0.0
		var stage_id := 0 if not latch1_hit else (1 if booster_level < 2 else (2 if not _on_right_platform() else 3))
		if stage_id != _nudge_stage:
			_nudge_stage = stage_id
			match stage_id:
				0:
					_hint("تلميح: أي صندوق بيتأثر بالمغناطيس؟ وفين القفل اللي بيفتح الجسر الأول؟")
				1:
					_hint("تلميح: الصندوق التقيل محتاج مغناطيس أقوى… بص على صندوق 0 / 1x / 2x.")
				2:
					_hint("تلميح: بص على لون القطب اللي على العربية (أحمر N)… الأقطاب المختلفة بتتجاذب والمتشابهة بتتنافر!")
				3:
					_hint("تلميح: القفل اللي جنب الباب لونه أزرق (S)… أي قطب يجذبه ويفتحه؟")

	_update_hud_buttons()
	queue_redraw()


# --- HUD Controls (Explicit non-spoiling controls per tool) ---

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)
	var b_left := _make_btn("◀ ونش Q", Vector2(18, -194), 112.0, func(): move_crane(-1), false, Color(0.14, 0.36, 0.28, 0.90))
	var b_right := _make_btn("ونش F ▶", Vector2(138, -194), 112.0, func(): move_crane(1), false, Color(0.14, 0.36, 0.28, 0.90))
	var b_crane := _make_btn("مغناطيس E", Vector2(258, -194), 130.0, func(): toggle_crane_magnet(), false, Color(0.20, 0.34, 0.44, 0.92))
	var b_n := _make_btn("قطب N أحمر", Vector2(-330, -194), 146.0, func(): _press_pole(1), true, Color("#992622"))
	var b_s := _make_btn("قطب S أزرق", Vector2(-174, -194), 146.0, func(): _press_pole(-1), true, Color("#1c5b99"))
	var b_boost := _make_btn("شدة التيار: 0", Vector2(-210, -194), 190.0, func(): set_booster((booster_level + 1) % 3), true, Color(0.18, 0.36, 0.30, 0.92))
	var b_salim := _make_btn("نادي سليم", Vector2(18, -194), 160.0, func(): _tap(PAD1_POS if selected else salim.position), false, Color(0.18, 0.36, 0.30, 0.92))
	_btns = [b_left, b_right, b_crane, b_n, b_s, b_boost, b_salim]


func _press_pole(pole: int) -> void:
	if _near_lock():
		set_lock_pole(pole)
	elif _near_polarity():
		set_coil_pole(pole)


func _make_btn(text: String, offset: Vector2, width: float, action: Callable, right: bool, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(width, 48)
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT)
	btn.offset_left = offset.x
	btn.offset_top = offset.y
	btn.offset_right = offset.x + width
	btn.offset_bottom = offset.y + 48.0
	btn.add_theme_font_size_override("font_size", 17)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(1, 1, 1, 0.38)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	btn.add_theme_stylebox_override("normal", sb)
	btn.pressed.connect(action)
	_hud_layer.add_child(btn)
	return btn


func _update_hud_buttons() -> void:
	var show_crane := pad1_down and not latch1_hit and _on_left_platform()
	_btns[0].visible = show_crane
	_btns[1].visible = show_crane
	_btns[2].visible = show_crane
	_btns[2].text = "مغناطيس: شغال" if crane_on else "مغناطيس: مطفي"

	var show_poles := (_near_polarity() and heavy_block.position.y <= HEAVY_LIFT_Y + 25.0) or (_near_lock() and lock_bolt < 1.0)
	_btns[3].visible = show_poles
	_btns[4].visible = show_poles
	var active_pole := lock_pole if _near_lock() else coil_pole
	_btns[3].modulate = Color("#ffaaaa") if active_pole == 1 else Color.WHITE
	_btns[4].modulate = Color("#aaddff") if active_pole == -1 else Color.WHITE

	var show_boost := _near_booster() and not show_poles
	_btns[5].visible = show_boost
	var labels := ["شدة التيار: 0 (مقفول)", "شدة التيار: 1x (ضعيف)", "شدة التيار: 2x (قوي)"]
	_btns[5].text = labels[booster_level]

	var show_salim := not pad1_down and not latch1_hit and _on_left_platform()
	_btns[6].visible = show_salim
	_btns[6].text = "المفتاح الأرضي" if selected else "نادي سليم"


# --- Drawing: Sprites, Pole Badges (N Red / S Blue), Magnetic Field Lines, Bridges ---

func _draw_pole_badge(pos: Vector2, letter: String, color: Color, radius: float = 13.0) -> void:
	draw_circle(pos, radius + 2.0, INK)
	draw_circle(pos, radius, color)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-12, 6), letter, HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Color.WHITE)


func _draw() -> void:
	# 1. Overhead Crane + Iron Crate
	draw_texture_rect(TEX_CRANE, Rect2(crane_x - 36.0, CRANE_Y - 38.0, 72.0, 126.0), false)
	if crane_on and pad1_down:
		draw_circle(Vector2(crane_x, CRANE_Y + 86.0), 16.0 + 3.0 * sin(_clock * 14.0), Color(GOLD, 0.34))
		if crate_held:
			for side in [-1, 1]:
				draw_line(Vector2(crane_x + side * 14.0, CRANE_Y + 86.0), Vector2(crate_pos.x + side * 20.0, crate_pos.y - IRON_SIZE.y * 0.5 + 6.0), Color(LIVE, 0.75), 2.2, true)
		else:
			# Visible downward field lines (passes harmlessly through wood!)
			for side in [-1, 0, 1]:
				draw_line(Vector2(crane_x + side * 12.0, CRANE_Y + 88.0), Vector2(crane_x + side * 18.0, CRANE_Y + 135.0), Color(GOLD, 0.45), 2.0, true)

	draw_texture_rect(TEX_IRON_CRATE, Rect2(crate_pos - IRON_SIZE * 0.5, IRON_SIZE), false)

	# Bridge 1 deck + live power line from orange latch into the island Power Booster
	if bridge1_ext > 0.01:
		var bw := 98.0 * bridge1_ext
		draw_rect(Rect2(328.0, FLOOR_Y, bw, 14.0), Color("#47392e"), true)
		draw_rect(Rect2(328.0, FLOOR_Y, bw, 5.0), Color("#b48349"), true)
	if latch1_hit:
		draw_line(LATCH1_POS, Vector2(BOOSTER_POS.x - 24, FLOOR_Y - 4), Color(LIVE, 0.55), 3.0, true)
	# Subtle discoverability pointer on Salim / Pad 1 before crane is powered
	if not pad1_down and not latch1_hit:
		var ptr: Vector2 = (PAD1_POS + Vector2(0, -34)) if selected else (salim.position + Vector2(0, -76))
		ptr.y += 4.5 * sin(_clock * 4.5)
		draw_colored_polygon(PackedVector2Array([ptr + Vector2(-10, -12), ptr + Vector2(10, -12), ptr]), LIVE if selected else GOLD)

	# Visual energy/iron security gates blocking jump-cheese across Chasm 1 & Chasm 2
	if not chasm1_barrier.disabled:
		draw_line(Vector2(396, 175), Vector2(396, FLOOR_Y), Color(GOLD, 0.35 + 0.15 * sin(_clock * 8.0)), 6.0, true)
		draw_line(Vector2(396, 175), Vector2(396, FLOOR_Y), Color("#ffe9a6", 0.8), 2.0, true)
	if not chasm2_barrier.disabled:
		draw_line(Vector2(932, 175), Vector2(932, FLOOR_Y), Color(POLE_N, 0.32 + 0.15 * sin(_clock * 8.0)), 6.0, true)
		draw_line(Vector2(932, 175), Vector2(932, FLOOR_Y), Color("#ffb0a8", 0.8), 2.0, true)

	# 2. Power Booster indicator badge (0 / 1x / 2x) + Heavy Iron Block (visual sits at bottom of tall collider)
	var b_text: String = ["0", "1x", "2x"][booster_level]
	var b_col: Color = Color("#9aa5b1") if booster_level == 0 else (GOLD if booster_level == 1 else LIVE)
	draw_rect(Rect2(BOOSTER_POS.x - 24, BOOSTER_POS.y - 54, 48, 22), Color(INK, 0.9), true)
	draw_rect(Rect2(BOOSTER_POS.x - 24, BOOSTER_POS.y - 54, 48, 22), b_col, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(BOOSTER_POS.x - 24, BOOSTER_POS.y - 38), tr(b_text), HORIZONTAL_ALIGNMENT_CENTER, 48, 15, b_col)

	var heavy_visual_y := heavy_block.position.y + 60.0
	draw_line(Vector2(HEAVY_X, 232.0), Vector2(HEAVY_X, heavy_visual_y - 38.0), Color("#3b444f"), 8.0, true)
	draw_texture_rect(TEX_HEAVY, Rect2(Vector2(HEAVY_X, heavy_visual_y) - Vector2(38, 46), Vector2(76, 92)), false)
	if booster_level > 0:
		var glow_y := 228.0
		var col := LIVE if booster_level == 2 else GOLD
		draw_circle(Vector2(HEAVY_X, glow_y), (34.0 if booster_level == 2 else 18.0) + 4.0 * sin(_clock * 12.0), Color(col, 0.28))
		for side in [-1, 1]:
			draw_line(Vector2(HEAVY_X + side * 24.0, glow_y), Vector2(HEAVY_X + side * 24.0, heavy_visual_y - 36.0), Color(col, 0.78 if booster_level == 2 else 0.35), 2.5 if booster_level == 2 else 1.5, true)

	# 3. Horizontal Wall Coil pole badge (N Red / S Blue) + Magnetized Cart with permanent N (Red) pole
	var cart_jitter := (sin(_clock * 45.0) * 4.0) if cart_bump_timer > 0.0 else 0.0
	var cart_draw_pos := rail_cart.position + Vector2(cart_jitter, 0.0)
	draw_texture_rect(TEX_CART, Rect2(cart_draw_pos - Vector2(46, 36), Vector2(92, 68)), false)
	# Permanent N (Red) pole mounted on the left face of the cart
	_draw_pole_badge(cart_draw_pos + Vector2(-42, -6), "N", POLE_N, 12.0)

	if coil_pole != 0:
		var p_col := POLE_N if coil_pole == 1 else POLE_S
		_draw_pole_badge(COIL_H_POS + Vector2(12, -22), "N" if coil_pole == 1 else "S", p_col, 12.0)
		for j in 3:
			var prog := fmod(_clock * 1.5 + j / 3.0, 1.0)
			if coil_pole == -1:
				prog = 1.0 - prog
			var r := 16.0 + prog * 36.0
			draw_arc(COIL_H_POS + Vector2(18.0, 0), r, -0.75, 0.75, 16, Color(p_col, 0.85 * (1.0 - prog * 0.55)), 3.0, true)

	# 4. Transfer Check: Visible S (Blue) Magnetic Bolt beside Exit Door!
	var bolt_jitter := (sin(_clock * 45.0) * 3.0) if lock_bump_timer > 0.0 else 0.0
	var bolt_pos := Vector2(1130.0 + lock_bolt * 38.0 + bolt_jitter, 456.0)
	draw_rect(Rect2(1110, 446, 84, 20), Color(INK, 0.85), true)
	draw_rect(Rect2(bolt_pos.x - 18, bolt_pos.y - 8, 36, 16), Color("#5c6b78"), true)
	_draw_pole_badge(bolt_pos, "S", POLE_S, 11.0)
	if lock_pole != 0:
		var l_col := POLE_N if lock_pole == 1 else POLE_S
		_draw_pole_badge(LEVER_POS + Vector2(0, -34), "N" if lock_pole == 1 else "S", l_col, 12.0)

	# Bridge 2 deck
	if bridge2_ext > 0.01:
		var bw2 := 164.0 * bridge2_ext
		draw_rect(Rect2(1014.0 - bw2, FLOOR_Y, bw2, 14.0), Color("#47392e"), true)
		draw_rect(Rect2(1014.0 - bw2, FLOOR_Y, bw2, 5.0), Color("#b48349"), true)

	# Exit lamp glow when open
	if salim_reunited:
		draw_circle(Vector2(1188, 224), 18.0 + 3.0 * sin(_clock * 6.0), Color(0.35, 1.0, 0.45, 0.35))
		draw_circle(Vector2(1188, 224), 8.0, Color("#5cff6b"))
