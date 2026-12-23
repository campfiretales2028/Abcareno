extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ok := true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	for i in 350:
		OS.delay_msec(10)
		await process_frame
		if current_scene and current_scene.scene_file_path == "res://scenes/level_1.tscn" and not paused:
			break
	print("RESULT boot ",current_scene.scene_file_path)
	for n in [1,2,3]:
		var level = current_scene
		var ali = level.player
		level._lesson_pending = false
		ali.global_position = level.portal.global_position
		level.camera.snap_to_target()
		for i in 10: await process_frame
		var start = ali.position
		var jumped := false
		ok = ok and paused and level._level_won
		Input.action_press("move_right")
		Input.action_press("restart")
		Input.action_press("flashback_hint")
		Input.action_press("jump")
		for i in 100:
			await process_frame
			if ali.get_node("AnimatedSprite2D").animation == &"jump_air":
				jumped = true
		for action in ["move_right","restart","flashback_hint","jump"]:
			Input.action_release(action)
		print("RESULT ",n," paused=",paused," jump=",jumped," still=",ali.position==start," panel=", level._win_panel.is_visible_in_tree())
		ok = ok and jumped and ali.position == start and level._win_panel.is_visible_in_tree()
		level._next_button.pressed.emit()
		level._next_button.pressed.emit()
		var saw_bar := false
		for i in 250:
			OS.delay_msec(10)
			await process_frame
			for child in root.get_children():
				if child is CanvasLayer and "bar" in child and child.bar.value > 0:
					saw_bar = true
			if not paused: break
		var dest := "res://scenes/level_%d.tscn" % (n%3+1)
		print("RESULT bar=",saw_bar," next=",current_scene.scene_file_path," resumed=",not paused)
		ok = ok and saw_bar and current_scene.scene_file_path == dest and not paused
		if not ok: break
	print("RESULT completion=",ok)
	quit(0 if ok else 1)

