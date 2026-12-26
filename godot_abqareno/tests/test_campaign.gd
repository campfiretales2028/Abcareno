extends SceneTree

var _scene: Node = null
var _player: CharacterBody2D = null


func _reset_inputs() -> void:
	_player.set("touch_left", false)
	_player.set("touch_right", false)
	_player.set("touch_up", false)
	_player.set("touch_down", false)
	_player.set("touch_crouch", false)
	_player.set("touch_jump_held", false)


func _step(seconds: float) -> void:
	var frames := int(ceil(seconds * 60.0))
	for i in frames:
		await physics_frame


func _load_level(path: String) -> void:
	if _scene != null and is_instance_valid(_scene):
		_scene.queue_free()
		await process_frame
		await process_frame
	var packed := load(path) as PackedScene
	_scene = packed.instantiate()
	_scene.scene_file_path = "" # Keep simulated play out of the player's save.
	_scene.set("auto_explain_law", false) # Exercise uninterrupted physics separately from automatic narration.
	root.add_child(_scene)
	await _step(0.6)
	_player = _scene.get_node("Player") as CharacterBody2D
	_reset_inputs()


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var all_ok := true

	# =========================================================================
	# L1 Beat 1A: Without WoodenCrate, TreeTrunk tips down at right end; cliff unreachable
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	_player.global_position = Vector2(275.0, 494.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	var min_y_no_crate := 9999.0
	for i in range(180):
		await physics_frame
		if _player.global_position.x > 640.0 and i % 42 == 0:
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		elif i % 42 == 18:
			_player.set("touch_jump_held", false)
		if _player.global_position.y < min_y_no_crate and _player.global_position.x > 730.0:
			min_y_no_crate = _player.global_position.y
	var fail_gate_ok := _player.global_position.x < 795.0 or _player.global_position.y > 372.0
	print("L1_BEAT1A_NO_CRATE ok=%s pos=%s min_y_at_cliff=%.1f" % [fail_gate_ok, _player.global_position, min_y_no_crate])
	if not fail_gate_ok:
		all_ok = false

	# =========================================================================
	# L1 Beat 1B: Push WoodenCrate onto TreeTrunk left end -> cross & jump to upper ridge
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	var crate1 := _scene.get_node("WoodenCrate") as RigidBody2D
	var trunk1 := _scene.get_node("TreeTrunk") as RigidBody2D
	_player.set("touch_right", true)
	# Push WoodenCrate right until it lands solidly onto TreeTrunk's left arm (~x=355..390)
	for i in range(210):
		await physics_frame
		if crate1.global_position.x >= 365.0:
			break
	_reset_inputs()
	await _step(0.35)
	var crate_on_trunk := crate1.global_position.x >= 325.0 and crate1.global_position.y < 525.0
	# Climb over crate & cross trunk to right tip and jump up to y=392 ridge
	_player.set("touch_right", true)
	for i in range(190):
		await physics_frame
		var px := _player.global_position.x
		# Jump over WoodenCrate, and jump off the elevated trunk right tip (~x=645..700)
		if absf(px - crate1.global_position.x) < crate1.get_box_size().x * 0.5 + 16.0 and _player.is_on_floor():
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		elif px >= 640.0 and px <= 730.0 and _player.is_on_floor():
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		if _player.global_position.x > 800.0 and _player.global_position.y < 370.0:
			break
	var beat1b_ok := crate_on_trunk and _player.global_position.x > 800.0 and _player.global_position.y < 370.0
	print("L1_BEAT1B_LEVER ok=%s crate_pos=%s trunk_rot=%.3f player_pos=%s" % [beat1b_ok, crate1.global_position, trunk1.rotation, _player.global_position])
	if not beat1b_ok:
		all_ok = false

	# =========================================================================
	# L1 Beat 2: LowRootArch blocks upright walk; crouch passes to Checkpoint1
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	_player.global_position = Vector2(1420.0, 480.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	await _step(1.2)
	var blocked_upright := _player.global_position.x < 1495.0
	_player.set("touch_crouch", true)
	await _step(3.2)
	_player.set("touch_crouch", false)
	await _step(0.9)
	var cp1 := _scene.get_node("Checkpoint1")
	var passed_crouch := _player.global_position.x > 1760.0 and bool(cp1.get("is_active"))
	print("L1_BEAT2_CROUCH ok=%s blocked_upright=%s passed_crouch=%s pos=%s cp1_active=%s" % [
		blocked_upright and passed_crouch, blocked_upright, passed_crouch, _player.global_position, cp1.get("is_active")
	])
	if not (blocked_upright and passed_crouch):
		all_ok = false

	# =========================================================================
	# L1 Beat 3: Bare cliff impassable; StepCrate + CliffVines reach y=240 & Checkpoint2
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	_player.global_position = Vector2(2235.0, 482.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	for i in range(75):
		await physics_frame
		if i == 10 or i == 40:
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
	var bare_blocked := _player.global_position.y > 365.0

	# Now push StepCrate to cliff base, jump onto it, then jump+mantle onto y=352 shelf
	await _load_level("res://scenes/level_1.tscn")
	var step_crate := _scene.get_node("StepCrate") as RigidBody2D
	_player.global_position = Vector2(2040.0, 482.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	for i in range(180):
		await physics_frame
		if step_crate.global_position.x >= 2248.0:
			break
	await _step(0.25)
	# Jump onto StepCrate, then jump onto y=352 cliff
	_player.call("request_jump")
	_player.set("touch_jump_held", true)
	for i in range(130):
		await physics_frame
		if _player.is_on_floor() and _player.global_position.y < 445.0 and _player.global_position.y > 360.0:
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		if _player.global_position.x > 2345.0 and _player.global_position.y < 340.0:
			break
	var reached_mid := _player.global_position.x > 2345.0 and _player.global_position.y < 340.0
	# Walk to CliffVines and climb up to y=240 plateau + Checkpoint2
	_player.set("touch_jump_held", false)
	for i in range(140):
		await physics_frame
		if _player.global_position.x >= 2435.0:
			_player.set("touch_up", true)
		if _player.global_position.x > 2580.0 and _player.global_position.y < 230.0:
			break
	_player.set("touch_up", false)
	await _step(1.3)
	var cp2 := _scene.get_node("Checkpoint2")
	var reached_top := _player.global_position.x > 2780.0 and _player.global_position.y < 230.0 and bool(cp2.get("is_active"))
	print("L1_BEAT3_CLIMB ok=%s bare_blocked=%s reached_mid=%s reached_top=%s pos=%s crate_pos=%s cp2=%s" % [
		bare_blocked and reached_mid and reached_top, bare_blocked, reached_mid, reached_top, _player.global_position, step_crate.global_position, cp2.get("is_active")
	])
	if not (bare_blocked and reached_mid and reached_top):
		all_ok = false

	# =========================================================================
	# L1 Beat 4: TimberChock holds HillsideBoulder; pushing chock shatters ForestBarricade
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	var hb := _scene.get_node("HillsideBoulder") as RigidBody2D
	var chock1 := _scene.get_node("TimberChock") as RigidBody2D
	var dam := _scene.get_node("ForestBarricade")
	await _step(1.2)
	var held_by_chock := hb.global_position.x < 3165.0 and not bool(dam.get("_broken"))
	# Push chock forward from just left of chock / boulder crest
	_player.global_position = Vector2(3045.0, 210.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	for i in range(230):
		await physics_frame
		if i > 160 and _player.is_on_floor():
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		if chock1.global_position.x > 3570.0:
			break
	_reset_inputs()
	await _step(3.2)
	var dam_shattered := bool(dam.get("_broken"))
	print("L1_BEAT4_CHOCK ok=%s held=%s shattered=%s boulder_pos=%s chock_pos=%s" % [
		held_by_chock and dam_shattered, held_by_chock, dam_shattered, hb.global_position, chock1.global_position
	])
	if not (held_by_chock and dam_shattered):
		all_ok = false

	# =========================================================================
	# L1 Beat 5: RavineCrate on RavineTrunk -> ExitPortal
	# =========================================================================
	await _load_level("res://scenes/level_1.tscn")
	var r_crate := _scene.get_node("RavineCrate") as RigidBody2D
	var r_trunk := _scene.get_node("RavineTrunk") as RigidBody2D
	_player.global_position = Vector2(3790.0, 505.0)
	_player.velocity = Vector2.ZERO
	await _step(0.25)
	_player.set("touch_right", true)
	for i in range(210):
		await physics_frame
		if r_crate.global_position.x >= 4005.0:
			break
	_reset_inputs()
	await _step(0.35)
	_player.set("touch_right", true)
	for i in range(360):
		await physics_frame
		var px := _player.global_position.x
		if px > 4310.0:
			_player.set("touch_up", true)
		if (px < 3840.0 or (px < r_crate.position.x - 28 and absf(px - r_crate.global_position.x) < 78.0)) and _player.is_on_floor():
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		elif px >= 4205.0 and px <= 4315.0 and _player.is_on_floor():
			_player.call("request_jump")
			_player.set("touch_jump_held", true)
		if bool(_scene.get("_level_won")):
			break
	var beat5_ok := bool(_scene.get("_level_won"))
	print("L1_BEAT5_RAVINE ok=%s won=%s r_crate=%s r_trunk_rot=%.3f player=%s" % [
		beat5_ok, beat5_ok, r_crate.global_position, r_trunk.rotation, _player.global_position
	])
	if not beat5_ok:
		all_ok = false

	# =========================================================================
	# Level 2: Reject rock-first and short pushes, then solve using movement alone.
	for target in [0, 550, 816, 845]:
		await _load_level("res://scenes/level_2.tscn")
		var box := _scene.get_node("WoodenChock2") as RigidBody2D
		var wall := _scene.get_node("ReinforcedBarricade") as ReinforcedBarricade
		var moving_box: bool = target > 0
		var returning := false
		var jumped := false
		for frame in 1250:
			await physics_frame
			var x := _player.position.x
			_player.set("touch_right", not returning and not (moving_box and x > 242 and not _player.is_on_floor()))
			_player.set("touch_left", returning)
			if moving_box and x > 120 and not jumped:
				_player.call("request_jump")
				_player.set("touch_jump_held", true)
				jumped = true
			if moving_box and box.position.x > target:
				_player.set("touch_jump_held", false)
				moving_box = false
				returning = true
			if returning and x < 330 and x > 315:
				_player.call("request_jump")
				_player.set("touch_jump_held", true)
			if returning and x < 158:
				_player.set("touch_jump_held", false)
				returning = false
			if wall._broken and _player.is_on_floor() and x < 1000:
				_player.call("request_jump")
				_player.set("touch_jump_held", true)
			if x >= 1150.0:
				break
		_reset_inputs()
		var expected: bool = target >= 816
		var passed := wall._broken == expected and not bool(_scene.get("_level_won"))
		if expected and passed:
			passed = await _solve_quarry()
		print("RESULT L2 target=", target, " passed=", passed, " broken=", wall._broken)
		if not passed:
			all_ok = false

	# =========================================================================
	# Level 3: Iron sinks onto SwitchArea (opens gate); swim-push Raft to ExitLedge -> Portal
	# =========================================================================
	await _load_level("res://scenes/level_3.tscn")
	var raft := _scene.get_node("CedarWoodRaft") as RigidBody2D
	var iron := _scene.get_node("CastIronWeight") as RigidBody2D
	var sg := _scene.get_node("UnderwaterSwitchAndGate")
	var gate := sg.get_node("GateBody") as AnimatableBody2D
	# Push both objects, board from the dock and haul to the far knot.
	await _river_move(400, false, 340)
	await _step(2.5)
	var switch_ok := bool(sg.get("is_pressed")) and gate.position.y < 250.0
	await _river_move(535, true)
	await _river_pull(2.6)
	var reached_knot: bool = _player._floor_body == raft and raft.position.x > 745
	await _river_move(875, true)
	var l3_ok := switch_ok and reached_knot and await _solve_river()
	print("L3_BUOYANCY ok=%s switch_ok=%s gate_y=%.1f raft=%s iron=%s player=%s won=%s" % [
		l3_ok, switch_ok, gate.position.y, raft.global_position, iron.global_position, _player.global_position, bool(_scene.get("_level_won"))
	])
	if not l3_ok:
		all_ok = false

	if _scene != null and is_instance_valid(_scene):
		_scene.queue_free()
		await process_frame
		await process_frame
	# Give the audio thread time to release the last level's streams.
	for frame in 40:
		OS.delay_msec(5)
		await process_frame
	print("ALL_LEVELS_LOGICAL=%s" % all_ok)
	quit(0 if all_ok else 1)


var _quarry_origin: float


func _quarry_walk(goal: float, jump := false, cap := 220) -> void:
	var destination := _quarry_origin + goal
	var direction := signf(destination - _player.position.x)
	_player.set("touch_right", direction > 0)
	_player.set("touch_left", direction < 0)
	_player.set("touch_jump_held", jump)
	if jump:
		_player.call("request_jump")
	for i in cap:
		await physics_frame
		if (_player.position.x - destination) * direction >= 0:
			break
	_reset_inputs()
	for i in 16:
		await physics_frame


func _solve_quarry() -> bool:
	_quarry_origin = 1200.0
	await _quarry_walk(16)
	for area in ["Loading","Timber","Crossing","Escape"]:
		var a = _scene.get_node(area)
		_quarry_origin = a.position.x
		for i in 25: await physics_frame
		if area=="Loading" or area=="Crossing":
			await _quarry_walk(110,true)
		await _quarry_walk(194,true)
		if _player.position.x - _quarry_origin<182: await _quarry_walk(204,true)
		if area=="Loading":
			await _quarry_walk(399,true,200)
			await _quarry_walk(498,true)
			for i in 25: await physics_frame
			await _quarry_walk(678)
			await _quarry_walk(586)
			await _quarry_walk(432,true)
			await _quarry_walk(1020,false,500)
		else:
			await _quarry_walk(430,true)
			if area=="Timber":
				await _quarry_walk(812)
			if area=="Crossing":
				await _quarry_walk(605)
				await _quarry_walk(810,true)
				await _quarry_walk(844)
			if area=="Escape":
				await _quarry_walk(603)
				await _quarry_walk(884,true)
				await _quarry_walk(1015,true)
				await _quarry_walk(1154)
				await _quarry_walk(1050)
				await _quarry_walk(968,true)
				for i in 20: await physics_frame
				await _quarry_walk(805,true)
			await _quarry_walk(480)
			await _quarry_walk(204,true)
			await _quarry_walk(932 if area == "Timber" else 1190,false,560)
			if area == "Timber": await _step(1.0)
		print("RESULT ",area," ",a.result," ",a.entry_momentum)
		if not a.solved: return false
		if area=="Loading":
			await _quarry_walk(1170)
			await _quarry_walk(1280,true)
		if area=="Timber":
			await _quarry_walk(1120,true)
			await _quarry_walk(1416)
		if area=="Crossing":
			var block := a.get_node("BrakeB") as RigidBody2D
			if block.position.y > 0 or block.collision_layer == 0 or not block.visible:
				return false
			await _quarry_walk(1370)
			await _quarry_walk(1526,true)
		if area=="Escape":
			await _quarry_walk(1340,true)
			await _quarry_walk(1540)
	return bool(_scene.get("_level_won"))


func _river_move(goal: float, jump := false, cap := 220) -> void:
	var direction := signf(goal - _player.position.x)
	_player.set("touch_right", direction > 0)
	_player.set("touch_left", direction < 0)
	_player.set("touch_jump_held", jump)
	if jump:
		_player.call("request_jump")
	for i in cap:
		await physics_frame
		if (_player.position.x - goal) * direction >= 0 or _player.get("is_dead"):
			break
	_reset_inputs()
	await _step(0.2)


func _river_jump(edge: float, goal: float) -> void:
	_player.set("touch_right", true)
	for i in 60:
		await physics_frame
		if _player.position.x >= edge:
			break
	await _river_move(goal, true, 110)


func _river_pull(seconds: float) -> void:
	_player.set("touch_down",true)
	await _step(seconds)
	_reset_inputs()
	await _step(0.47)


func _solve_river() -> bool:
	await _river_move(1858, false, 510)
	await _step(4.2)
	await _river_move(1795)
	await _river_jump(1865,1985)
	await _river_pull(2)
	await _river_move(2165)
	await _river_pull(3)
	await _river_move(2300)
	await _river_jump(2380,2600)
	print("RESULT Log crossing ",_player.position)
	if not _scene.get_node("LogCrossing").solved:
		return false
	await _river_move(2941)
	await _river_pull(0.25)
	await _river_move(3078,false,350)
	await _step(2.25)
	await _river_move(2753)
	await _river_pull(0.25)
	await _river_move(3078,false,450)
	await _step(3.0)
	await _river_move(3000)
	await _river_jump(3084,3334)
	await _river_jump(3373,3715)
	var basin := _scene.get_node("MillLock")
	print("RESULT Mill lock ",_player.position," rise=",basin.lift)
	if not basin.solved or not basin.released:
		return false
	await _river_move(3919)
	await _river_pull(0.25)
	await _river_move(4302,false,400)
	await _step(7.5)
	await _river_move(4930,true)
	print("RESULT Ferry ",_player.position)
	if not _scene.get_node("CableFerry").solved:
		return false
	await _river_move(5045)
	await _river_pull(0.25)
	await _river_move(5427,false,450)
	_player.set("touch_down", true)
	await _step(9.0)
	_reset_inputs()
	await _step(0.2)
	var arch := _scene.get_node("LowArch")
	print("RESULT Arch ",_player.position," load=",arch.get_node("Ballast").position)
	if not arch.arrived or _player.get("is_dead"):
		return false
	var push_left: bool = arch.get_node("Ballast").global_position.x < _player.position.x
	await _river_move(6015 if push_left else 6245)
	await _step(1.8)
	if arch.opening < 1.0:
		return false
	await _river_move(6200)
	await _river_move(6740,true,240)
	await _river_move(6810)
	return bool(_scene.get("_level_won"))
