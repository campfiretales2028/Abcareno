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


func _init() -> void:
	var scene: PackedScene = load("res://scenes/conductors_1.tscn")
	_check(scene != null, "conductors_1.tscn loads")
	var level = scene.instantiate()
	root.add_child(level)
	await _wait_frames(30)
	var guide = level.get_node("ConductorsGuide")
	var salim: AnimatedSprite2D = level.get_node("Salim")
	var grandpa: AnimatedSprite2D = level.get_node("Grandpa")
	var door: Node2D = level.get_node("ElectricDoor")
	var player: CharacterBody2D = level.get_node("Player")

	_check(salim.is_playing() and grandpa.is_playing(), "Salim and Grandpa animations playing")
	_check(guide.selected_material() == "wood", "wood starts at bottom (got '%s')" % guide.selected_material())
	_check(not guide.door_open and not guide.powered, "door closed, no current at start")

	guide.pull_switch()
	await _wait_frames(80)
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
	_check(guide.current_material == "", "winch returned wood piece to its cradle")
	_check(guide.selected_material() == "wood", "wood back at bottom after return")

	guide.rotate_wheel(1)
	await _wait_until_idle(guide)
	_check(guide.selected_material() == "rubber", "rotate +120 selects rubber (got '%s')" % guide.selected_material())
	guide.pull_switch()
	await _wait_frames(80)
	_check(guide.current_material == "rubber" and not guide.door_open, "rubber insulates: door closed")
	await _wait_until_idle(guide)
	_check(guide.current_material == "", "winch returned rubber piece")

	guide.rotate_wheel(1)
	await _wait_until_idle(guide)
	_check(guide.selected_material() == "iron", "rotate +120 selects iron (got '%s')" % guide.selected_material())
	var door_y_before := door.global_position.y
	guide.pull_switch()
	await _wait_frames(160)
	_check(guide.current_material == "iron", "iron landed in socket")
	_check(guide.powered and guide.door_open, "iron conducts: powered + door_open")
	_check(door.global_position.y < door_y_before - 120.0,
		"door slid open (y %.0f -> %.0f)" % [door_y_before, door.global_position.y])
	_check(salim.animation == &"cheer", "success: Salim cheer animation (anim='%s')" % salim.animation)
	_check(guide.current_speaker == "سليم" and guide.current_voice != null,
		"success: Salim cheer voice queued")

	player.global_position = Vector2(1165, 518)
	player.velocity = Vector2.ZERO
	await _wait_frames(40)
	_check(bool(level.get("_level_won")), "entering open door completes level via existing flow")
	paused = false

	if _failures.is_empty():
		print("ALL CONDUCTORS TESTS PASSED")
		quit(0)
	else:
		print("FAILURES: ", _failures)
		quit(1)
