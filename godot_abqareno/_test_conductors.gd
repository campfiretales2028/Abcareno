extends SceneTree
## Logic test for «الطريق المقطوع» (wheel redesign): rotate the wheel to
## select wood/rubber/iron at the bottom, pull the knife switch to drop the
## piece into the machine socket; insulators fail and the winch returns
## them, iron conducts and opens the door.
## Run: godot --headless --fixed-fps 60 --script _test_conductors.gd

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


func _wait_until_idle(guide: Node, max_frames: int = 900) -> void:
	var n := 0
	while guide.busy and n < max_frames:
		await physics_frame
		n += 1


func _walk(player: CharacterBody2D, x: float) -> void:
	var dir := signf(x - player.position.x)
	player.swipe = Vector2i(int(dir),0)
	for i in 200:
		if (x - player.position.x) * dir <= 14.0 or paused:
			break
		await physics_frame
	player.swipe = Vector2i.ZERO
	await _wait_frames(14)


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)


func _init() -> void:
	var previous := SaveGame.load_progress()
	var scene: PackedScene = load("res://scenes/conductors_1.tscn")
	_check(scene != null, "conductors_1.tscn loads")
	var level = scene.instantiate()
	root.add_child(level)
	current_scene = level
	await _wait_frames(30)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/conductor-preview.png")
	var guide = level.get_node("ConductorsGuide")
	var salim: AnimatedSprite2D = level.get_node("Salim")
	var mentor: FlashbackMentor = level.get_node("FlashbackMentor")
	var door: Node2D = level.get_node("ElectricDoor")
	var player: CharacterBody2D = level.get_node("Player")

	_check(salim.is_playing() and not level.has_node("Grandpa") and not mentor.is_showing(), "Salim starts alone in workshop with Ali")
	var start_scale := salim.scale
	await _wait_frames(10)
	_check(not salim.scale.is_equal_approx(start_scale), "breathing animation")
	_check(guide.selected_material() == "wood", "wood starts at bottom (got '%s')" % guide.selected_material())
	_check(not guide.door_open and not guide.powered, "door closed, no current at start")

	_check(SaveGame.load_progress() == previous, "practice leaves the current checkpoint intact")
	_key(KEY_E)
	_check(not guide.busy,"cannot pull lever at crank")
	var btn: Button = guide._buttons[0]
	var touch := InputEventScreenTouch.new()
	touch.position = btn.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch,true)
	_check(level.get_node("HUD/MobileHUD").origins.is_empty(), "crank touch reserved from swipes")
	touch.pressed = false
	touch.canceled = true
	root.push_input(touch,true)
	await _wait_until_idle(guide)
	if guide.wheel_step != 0:
		_key(KEY_F)
		await _wait_until_idle(guide)
	await _walk(player,1165)
	_check(player.position.x < 1105 and not level._level_won,"walking into closed door cannot win")
	await _walk(player,635)
	_key(KEY_F)
	_check(not guide.busy, "wheel locked away from crank")
	level.sfx.set_muted(true)
	_key(KEY_E)
	await _wait_frames(36)
	_check(guide.sample.velocity.y > 0 and guide.current_material == "", "falling before pad contact")
	await _wait_frames(44)
	_check(not level.sfx.is_voice_playing(), "muted dialogue remains silent")
	level.sfx.set_muted(false)
	_check(guide.current_material == "wood", "wood landed in socket (got '%s')" % guide.current_material)
	_check(not guide.door_open and not guide.powered, "wood insulates: door closed")
	_check(guide.current_speaker == "سليم" and salim.animation == &"talk",
		"wood fail: Salim speaks with talk animation (speaker='%s' anim='%s')" % [guide.current_speaker, salim.animation])
	_check(guide.current_voice != null and guide.current_voice.get_length() > 0.5,
		"wood fail: Salim voice stream loaded (%.2fs)" % (guide.current_voice.get_length() if guide.current_voice != null else 0.0))
	var step_before: int = guide.wheel_step
	guide.rotate_wheel(1)
	guide.pull_switch()
	_check(guide.wheel_step == step_before, "rotate/drop locked while busy")
	await _wait_until_idle(guide)
	_check(guide.current_speaker == "علي", "Ali remembers Grandpa after Salim speaks")
	for i in 250:
		if mentor.is_showing():
			break
		await physics_frame
	_check(mentor.is_showing() and not guide._dialogue_panel.visible and guide.current_voice == mentor.opening_voice, "wood lesson uses memory instead of workshop speech")
	await _wait_frames(34)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/conductor-memory.png")
	mentor.toggle_or_replay()
	await _wait_frames(32)
	_check(not mentor.is_showing(), "manual memory dismissal")
	mentor.toggle_or_replay()
	_check(mentor.is_showing(), "manual memory replay")
	guide._queue_dialogue(guide.RUBBER_DIALOGUE)
	_check(guide.current_voice == mentor.opening_voice, "queued rubber does not interrupt wood")
	mentor.dismiss()
	await _wait_frames(32)
	_check(mentor.is_showing() and guide.current_voice == guide.RUBBER_DIALOGUE[0][2], "second memory follows the first")
	mentor.dismiss()
	await _wait_frames(32)
	_check(guide.current_material == "", "winch returned wood piece to its cradle")
	_check(guide.selected_material() == "wood", "wood back at bottom after return")

	await _walk(player,470)
	_key(KEY_F)
	await _wait_frames(19)
	_check(salim.animation == &"watch" and salim.height > 0, "Salim hops toward the turning wheel")
	await _wait_until_idle(guide)
	await _walk(player,635)
	_check(guide.selected_material() == "rubber", "rotate +120 selects rubber (got '%s')" % guide.selected_material())
	guide.pull_switch()
	await _wait_frames(80)
	_check(mentor.is_showing() and guide.current_voice != mentor.opening_voice and not guide._dialogue_panel.visible, "rubber has its own memory")
	_check(guide.current_material == "rubber" and not guide.door_open, "rubber insulates: door closed")
	await _wait_until_idle(guide)
	_check(guide.current_material == "", "winch returned rubber piece")

	await _walk(player,470)
	_key(KEY_F)
	await _wait_until_idle(guide)
	await _walk(player,635)
	_check(guide.selected_material() == "iron", "rotate +120 selects iron (got '%s')" % guide.selected_material())
	var door_y_before := door.global_position.y
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = guide._buttons[2].get_global_rect().get_center()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse,true)
	_check(guide.busy, "lever HUD button releases iron")
	await _wait_frames(69)
	_check(salim.height > 0 and salim.animation == &"cheer", "Salim jumps for iron")
	await _wait_frames(6)
	_check(guide.powered and not guide.door_open and not level.portal.monitoring, "motor starts before exit unlock")
	_check(not door.get_node("CollisionShape2D").disabled, "moving door retains collision")
	await _wait_frames(85)
	_check(guide.current_material == "iron", "iron landed in socket")
	_check(guide.powered and guide.door_open, "iron conducts: powered + door_open")
	_check(door.global_position.y < door_y_before - 120.0,
		"door slid open (y %.0f -> %.0f)" % [door_y_before, door.global_position.y])
	_check(is_zero_approx(salim.height) and not mentor.is_showing(), "Salim lands and memory clears on success")
	_check(salim.animation == &"cheer", "success: Salim cheer animation (anim='%s')" % salim.animation)
	_check(guide.current_speaker == "سليم" and guide.current_voice != null,
		"success: Salim cheer voice queued")

	await _walk(player,1165)
	await _wait_frames(40)
	_check(bool(level.get("_level_won")), "entering open door completes level via existing flow")
	_check(not guide._layer.visible, "dialogue hidden on victory")
	_check(SaveGame.load_progress() == previous, "victory retains previous checkpoint")
	await _wait_frames(85)
	_check(level._win_panel.visible, "replay available")
	var original_id := level.get_instance_id()
	level._next_button.pressed.emit()
	for frame in 240:
		await process_frame
		if current_scene != null and current_scene.get_instance_id() != original_id and not paused:
			break
	_check(current_scene != null and current_scene.get_instance_id() != original_id and current_scene.scene_file_path == scene.resource_path, "replay loads the same level")
	_check(SaveGame.load_progress() == previous and SaveGame.is_level_completed(scene.resource_path), "replay preserves checkpoint and completion")
	_check(not TreeOfKnowledge.LEVEL_ORDER.has(scene.resource_path), "standalone practice excluded from unlock chain")
	paused = false
	# Stop the replay's ambience before tearing down the fixed-FPS test runner.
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
