extends SceneTree
## Logic test for redesigned «الطريق المقطوع» (3-station conductors & insulators):
## 1. Station 1 (Open Wire Gap): wood & rubber fail (with Salim + Grandpa memories); iron conducts.
## 2. Station 2 (Electrified Floor Grate): walking on live grate zaps Ali back; copper rejected; rubber insulates.
## 3. Station 3 (Door Motor Gap): carry copper across the insulated grate to power the motor and open the exit.
## Run: Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script _test_conductors.gd

var _failures: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		_failures.append(label)
		print("FAIL: ", label)


func _wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _walk(player: CharacterBody2D, x: float) -> void:
	var dir := signf(x - player.position.x)
	player.swipe = Vector2i(int(dir), 0)
	for i in 260:
		if (x - player.position.x) * dir <= 14.0 or paused:
			break
		await physics_frame
	player.swipe = Vector2i.ZERO
	await _wait_frames(14)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _init() -> void:
	if FileAccess.file_exists(SaveGame.SAVE_PATH):
		push_error("Run this campaign test with an empty, isolated user directory")
		quit(1)
		return
	for i in 3:
		SaveGame.mark_level_completed(TreeOfKnowledge.LEVEL_ORDER[i])
	var scene: PackedScene = load("res://scenes/conductors_1.tscn")
	_check(scene != null, "conductors_1.tscn loads")
	var level = scene.instantiate()
	root.add_child(level)
	current_scene = level
	await _wait_frames(40)
	var guide = level.get_node("ConductorsGuide")
	var salim: AnimatedSprite2D = level.get_node("Salim")
	var mentor: FlashbackMentor = level.get_node("FlashbackMentor")
	var door: Node2D = level.get_node("ElectricDoor")
	var player: CharacterBody2D = level.get_node("Player")

	_check(salim.is_playing() and mentor.is_showing(), "Salim starts in workshop and Grandpa auto-plays opening lesson")
	mentor.dismiss()
	await _wait_frames(30)
	_check(not guide.door_open and not guide.powered and not guide.is_grate_live(), "door closed and grate safe before Station 1")
	_check(SaveGame.load_progress().get("scene_path") == scene.resource_path, "campaign enters level 4")

	# Place button touch reserved from MobileHUD swipes.
	var btn: Button = guide._place_button
	var touch := InputEventScreenTouch.new()
	touch.position = btn.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch, true)
	_check(level.get_node("HUD/MobileHUD").origins.is_empty(), "place button touch reserved from swipes")
	touch.pressed = false
	touch.canceled = true
	root.push_input(touch, true)

	# Station 1: wood fails -> Salim + Ali + Grandpa memory.
	await _walk(player, guide.RACK_X)
	touch.position = guide.get_canvas_transform() * Vector2(guide.RACK_X, guide.MATERIALS[0].rack_y)
	touch.canceled = false
	touch.pressed = true
	root.push_input(touch, true)
	touch.pressed = false
	root.push_input(touch, true)
	_check(guide.held_material == "wood", "tapping the rack picks wood")
	await _walk(player, guide.STATION1_X)
	_key(KEY_E)
	await _wait_frames(15)
	_check(guide.station1_material == "", "Station 1 rejects wood (insulator)")
	_check(guide.current_speaker == "سليم" and salim.animation == &"talk", "wood fail triggers Salim dialogue")
	_check(level.sfx.is_voice_playing(), "Salim voice is actually playing on wood fail")
	for i in 720:
		if mentor.is_showing():
			break
		await physics_frame
	_check(mentor.is_showing() and guide.current_voice == mentor.opening_voice, "wood fail leads to Grandpa memory")
	mentor.dismiss()
	await _wait_frames(20)

	# Station 1: rubber fails -> rubber memory.
	await _walk(player, guide.RACK_X)
	_key(KEY_2)
	_check(guide.held_material == "rubber", "KEY_2 picks rubber at rack")
	await _walk(player, guide.STATION1_X)
	_key(KEY_E)
	await _wait_frames(25)
	_check(guide.station1_material == "" and mentor.is_showing(), "Station 1 rejects rubber with Grandpa rubber memory")
	mentor.dismiss()
	await _wait_frames(20)

	# Station 1: iron conducts -> powers floor cable -> Station 2 grate turns LIVE!
	await _walk(player, guide.RACK_X)
	_key(KEY_3)
	_check(guide.held_material == "iron", "KEY_3 picks iron at rack")
	await _walk(player, guide.STATION1_X)
	_key(KEY_E)
	await _wait_frames(15)
	_check(guide.station1_material == "iron" and guide.held_material == "", "Station 1 accepts iron")
	_check(guide.is_grate_live(), "Station 2 floor grate turns live after Station 1 conducts")
	_check(level.sfx.is_voice_playing(), "Salim voice plays when Station 1 conducts")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/conductor-preview.png")

	# Station 2: trying to walk across uninsulated live grate zaps Ali back safely!
	await _walk(player, guide.GRATE_X)
	await _wait_frames(25)
	_check(player.position.x < guide.GRATE_X - guide.GRATE_HALF_W + 10.0, "live grate zaps Ali back safely (x=%.1f)" % player.position.x)

	# Station 2: copper (metal) rejected on live grate.
	await _walk(player, guide.RACK_X)
	_key(KEY_4)
	_check(guide.held_material == "copper", "KEY_4 picks copper at rack")
	await _walk(player, guide.GRATE_X - guide.GRATE_HALF_W - 24.0)
	_key(KEY_E)
	await _wait_frames(10)
	_check(guide.station2_material == "" and guide.is_grate_live(), "Station 2 rejects copper (metal still conducts)")

	# Station 2: rubber insulates the live grate!
	await _walk(player, guide.RACK_X)
	_key(KEY_2)
	_check(guide.held_material == "rubber", "picks rubber for Station 2")
	await _walk(player, guide.GRATE_X - guide.GRATE_HALF_W - 24.0)
	_key(KEY_E)
	await _wait_frames(10)
	_check(guide.station2_material == "rubber" and not guide.is_grate_live(), "Station 2 insulated with rubber")

	# Station 3: carry copper safely across the insulated grate and place in Door Motor gap!
	await _walk(player, guide.RACK_X)
	_key(KEY_4)
	_check(guide.held_material == "copper", "picks second metal (copper) for Station 3")
	var door_y_before := door.global_position.y
	await _walk(player, guide.STATION3_X)
	_check(absf(player.position.x - guide.STATION3_X) <= 30.0, "Ali walks safely across insulated grate to Station 3")
	_key(KEY_E)
	await _wait_frames(10)
	_check(guide.powered and not guide.door_open and not level.portal.monitoring, "motor starts before exit unlock")
	await _wait_frames(100)
	_check(guide.station3_material == "copper" and guide.door_open, "Station 3 copper opens the door")
	_check(door.global_position.y < door_y_before - 120.0, "door slid open (y %.0f -> %.0f)" % [door_y_before, door.global_position.y])
	_check(salim.animation == &"cheer", "Salim cheers on victory")

	# Walk through exit portal and verify progression.
	await _walk(player, 1165)
	await _wait_frames(40)
	_check(bool(level.get("_level_won")), "entering open door completes level")
	_check(not guide._layer.visible, "HUD hidden on victory")
	_check(SaveGame.is_level_completed(scene.resource_path) and SaveGame.is_level_unlocked(TreeOfKnowledge.SERIES, TreeOfKnowledge.LEVEL_ORDER), "victory unlocks level 5")
	await _wait_frames(85)
	_check(level._win_panel.visible, "next level available")
	var original_id := level.get_instance_id()
	level._next_button.pressed.emit()
	# Threaded scene loading needs wall time even under --fixed-fps.
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await process_frame
		if current_scene != null and current_scene.get_instance_id() != original_id and not paused:
			break
	_check(current_scene != null and current_scene.get_instance_id() != original_id and current_scene.scene_file_path == TreeOfKnowledge.SERIES, "next button loads level 5")
	SaveGame.clear_save()
	paused = false
	if current_scene:
		current_scene.queue_free()
	for i in 25:
		OS.delay_msec(5)
		await process_frame

	if _failures.is_empty():
		print("ALL CONDUCTORS TESTS PASSED")
		quit(0)
	else:
		print("FAILURES: ", _failures)
		quit(1)
