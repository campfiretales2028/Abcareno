extends SceneTree

var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	for chapter in range(1, 4):
		change_scene_to_file("res://scenes/level_%d.tscn" % chapter)
		await scene_changed
		var level = current_scene
		var mentor = level.mentor
		await create_timer(1.0).timeout
		check(not paused and not mentor.is_showing(), "Unexpected opening window")
		level.player.global_position.x += 70
		await physics_frame
		await physics_frame
		check(mentor.is_showing() and not paused, "Missing live lesson")
		check(mentor._current_voice == mentor.opening_voice and mentor._current_voice != null, "Wrong recording")
		mentor.dismiss()
		await create_timer(0.8).timeout
		check(not mentor.is_showing(), "Repeated lesson")
		match chapter:
			1: level.get_node("Checkpoint1").is_active = true
			2: level.get_node("ReinforcedBarricade")._broken = true
			3: level.get_node("UnderwaterSwitchAndGate").is_pressed = true
		level._physics_process(0.016)
		check(not paused, "Checkpoint interrupted gameplay")
		mentor.toggle_or_replay()
		check(mentor.is_showing(), "Replay unavailable")
		level._on_level_complete()
		check(level._level_won and level._win_panel.visible and not paused, "Quiz blocked exit")
	print("Lesson failures ", failures)
	quit(failures)
