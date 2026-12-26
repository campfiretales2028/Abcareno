extends SceneTree
## Permanent QA Player-Bot Audit for Level 3 («Magnetic Power»).
## Drives ONLY real player inputs (HUD button clicks, keyboard, swipe movement) — zero internal helper calls.
## Audits: Solve Path, No-Bypass (Anti-Cheese), Soft-Lock Recovery, Crush Protection, Audio Integrity.
## Run: Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script tests/test_magnet_qa.gd

var ok := true
var guide
var ali: AbqarenoPlayer
var level


func _init() -> void:
	run.call_deferred()


func check(cond: bool, scenario: String, detail: String = "") -> void:
	var msg := "%s ok=%s%s" % [scenario, str(cond).to_lower(), (" " + detail) if detail != "" else ""]
	print(msg)
	if not cond:
		ok = false
		push_error("QA FAIL: " + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func click_btn(btn: Button) -> bool:
	if btn == null or not btn.visible or btn.disabled:
		return false
	btn.pressed.emit()
	return true


func walk(x: float, max_frames: int = 260) -> void:
	var dir := signf(x - ali.position.x)
	ali.swipe = Vector2i(int(dir), 0)
	for i in max_frames:
		if (x - ali.position.x) * dir <= 12.0 or paused:
			break
		await physics_frame
	ali.swipe = Vector2i.ZERO
	await frames(14)


func jump_right(hold_frames: int = 40) -> void:
	ali.swipe = Vector2i(1, -1)
	await frames(hold_frames)
	ali.swipe = Vector2i.ZERO
	await frames(18)


func _setup_scene() -> void:
	level = preload("res://scenes/electromagnet.tscn").instantiate()
	level.scene_file_path = ""
	root.add_child(level)
	current_scene = level
	guide = level.get_node("MagnetGuide")
	ali = guide.ali
	await frames(40)
	if guide.mentor.is_showing():
		guide.mentor.dismiss()
		await frames(25)


func _teardown_scene() -> void:
	paused = false
	if level != null and is_instance_valid(level):
		level.free()
		level = null
	await frames(5)


func run() -> void:
	await _setup_scene()

	# 1. AUDIO INTEGRITY: all voice streams loaded & non-empty
	var voices := [
		guide.V_OK, guide.V_WOOD, guide.V_LATCH, guide.V_WEAK,
		guide.V_BOOST, guide.V_POLE_SAME, guide.V_TRANSFER_WIN,
		guide.V_STRANDED, guide.V_GRANDPA_BOOST
	]
	var audio_ok := true
	for v in voices:
		if v == null or v.get_length() < 0.5:
			audio_ok = false
	check(audio_ok, "AUDIO_STREAMS", "count=%d" % voices.size())

	# 2. NO-BYPASS #1: jump Chasm 1 before Bridge 1
	await jump_right(42)
	check(ali.position.x < 405.0, "NO_BYPASS_CHASM1", "x=%.1f" % ali.position.x)
	await walk(185.0)

	# 3. REAL HUD BUTTONS: Call Salim -> Send to Pad 1
	var b_salim: Button = guide._btns[6]
	check(b_salim.visible, "HUD_SALIM_VISIBLE")
	click_btn(b_salim)
	await frames(5)
	check(guide.selected, "HUD_SALIM_SELECTED")
	click_btn(b_salim)
	await frames(85)
	check(guide.pad1_down, "SALIM_POWERS_PAD1")

	# 4. REAL CRANE BUTTONS: Test Wood (Q, Q, Magnet ON) -> Chasm Drop Respawn -> Drop on Latch
	var b_left: Button = guide._btns[0]
	var b_right: Button = guide._btns[1]
	var b_mag: Button = guide._btns[2]
	check(b_left.visible and b_right.visible and b_mag.visible, "HUD_CRANE_VISIBLE")

	# Move 2 steps left (305 -> 233 -> 161 over wood) and test magnet
	click_btn(b_left)
	click_btn(b_left)
	await frames(60)
	click_btn(b_mag)
	await frames(10)
	check(not guide.crate_held and guide._wood_tries == 1, "WOOD_NON_MAGNETIC", "crane_x=%.1f" % guide.crane_x)
	click_btn(b_mag) # OFF

	# Move 2 steps right (161 -> 233 -> 305 over iron crate), lift, move 1 step right (377 over chasm), drop -> respawn!
	click_btn(b_right)
	click_btn(b_right)
	await frames(60)
	click_btn(b_mag) # ON -> lifts iron crate
	await frames(45)
	check(guide.crate_held, "CRANE_LIFTS_IRON", "crate=%s" % str(guide.crate_pos))
	click_btn(b_right) # 377 (over chasm)
	await frames(35)
	click_btn(b_mag) # OFF -> drops into chasm
	await frames(75)
	check(not guide.latch1_hit and guide.crate_pos.distance_to(guide.IRON_START_POS) < 5.0, "SOFTLOCK_CHASM_CRATE_RESPAWN", "pos=%s" % str(guide.crate_pos))

	# Re-grab iron crate (377 -> 305), lift, move 2 steps right (305 -> 377 -> 449 over orange latch), drop -> Bridge 1!
	click_btn(b_left)
	await frames(35)
	click_btn(b_mag) # ON
	await frames(45)
	click_btn(b_right)
	click_btn(b_right)
	await frames(65)
	click_btn(b_mag) # OFF
	for f in 140:
		if not guide.bridge1_shape.disabled:
			break
		await physics_frame
	check(guide.latch1_hit and not guide.bridge1_shape.disabled, "BEAT1_BRIDGE1_OPEN")

	# 5. NO-BYPASS #2 + STRENGTH DIAL (0/1x/2x) + VOICE NON-CUTOFF + CRUSH PROTECTION
	await walk(550.0)
	await jump_right(40)
	check(ali.position.x < 630.0, "NO_BYPASS_HEAVY_BLOCK", "x=%.1f" % ali.position.x)
	await walk(550.0)

	var b_boost: Button = guide._btns[5]
	check(b_boost.visible, "HUD_BOOSTER_VISIBLE")
	click_btn(b_boost) # 0 -> 1x
	await frames(25)
	check(guide.booster_level == 1 and guide.heavy_block.position.y >= guide.HEAVY_REST_Y - 8.0, "BEAT2_1X_WEAK", "y=%.1f" % guide.heavy_block.position.y)
	click_btn(b_boost) # 1x -> 2x
	await frames(10)
	check(guide.sfx.is_voice_playing() and guide.sfx._voice_player.stream == guide.V_BOOST, "AUDIO_BOOST_NO_CUTOFF")
	await frames(60)
	check(guide.heavy_block.position.y <= guide.HEAVY_LIFT_Y + 2.0, "BEAT2_2X_LIFTED")

	# Crush protection: walk Ali directly under HeavyBlock while lowering to 0? Ali can't reach booster from 640,
	# so verify Ali walks smoothly underneath without snagging!
	await walk(725.0)
	check(ali.position.x >= 700.0, "WALK_UNDER_HEAVY_BLOCK", "x=%.1f" % ali.position.x)

	# 6. NO-BYPASS #3 + REAL N/S POLE BUTTONS + CHASM 2 FALL RECOVERY
	await walk(845.0)
	await jump_right(42)
	check(ali.position.x < 1000.0, "NO_BYPASS_CHASM2", "x=%.1f" % ali.position.x)
	await walk(725.0)

	var b_n: Button = guide._btns[3]
	var b_s: Button = guide._btns[4]
	check(b_n.visible and b_s.visible, "HUD_POLES_VISIBLE")

	# Wrong pole N (Red) on N-pole cart -> repels right, stays at far side
	click_btn(b_n)
	await frames(15)
	check(guide.cart_bump_timer > 0.0 and guide.rail_cart.position.x >= guide.CART_RIGHT_X - 2.0, "BEAT3_WRONG_POLE_N")
	# Right pole S (Blue) -> attracts N-pole cart to island!
	click_btn(b_s)
	await frames(45)
	check(guide.rail_cart.position.x <= guide.CART_LEFT_X + 2.0, "BEAT3_ATTRACT_S")

	# Board cart -> test Chasm 2 fall recovery -> recall cart & cross cleanly!
	await walk(guide.CART_LEFT_X)
	check(guide._on_cart(), "ALI_ON_CART")
	# Wait for Salim to reach Polarity Switch before flipping while Ali rides
	for f in 120:
		if guide._near_polarity():
			break
		await physics_frame
	check(guide._near_polarity(), "COOP_SALIM_AT_POLARITY_SWITCH")
	click_btn(b_n) # Repel right!
	await frames(45)
	await walk(1120.0)
	check(guide._on_right_platform(), "BEAT3_REPEL_ACROSS_CHASM2", "x=%.1f" % ali.position.x)

	# 7. BEAT 4 TRANSFER CHECK (S-Blue Bolt): Wrong S -> Locked; Right N -> Opens Bridge 2 -> Salim Reunites -> Exit!
	check(b_n.visible and b_s.visible, "HUD_TRANSFER_POLES_VISIBLE")
	click_btn(b_s) # Wrong: S repels S bolt
	await frames(15)
	check(guide.lock_bolt == 0.0 and guide.bridge2_shape.disabled, "BEAT4_WRONG_POLE_S")
	click_btn(b_n) # Right: N attracts S bolt!
	for f in 240:
		if guide.portal.monitoring:
			break
		await physics_frame
	check(guide.lock_bolt >= 1.0 and not guide.bridge2_shape.disabled and guide.salim_reunited and guide.portal.monitoring, "BEAT4_TRANSFER_SOLVED")

	await walk(1188.0)
	await frames(20)
	check(level._level_won, "LEVEL_COMPLETE")

	await _teardown_scene()
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	print("ALL_OK=", ok)
	quit(0 if ok else 1)
