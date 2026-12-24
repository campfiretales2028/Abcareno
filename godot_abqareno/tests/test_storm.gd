extends SceneTree
## Headless playthrough of «ليلة العاصفة»: memory -> wrong -> right x3 -> timing gate.

func _init() -> void:
	var scene: PackedScene = load("res://scenes/storm_1.tscn")
	assert(scene != null, "storm scene loads")
	var level = scene.instantiate()
	root.add_child(level)
	await process_frame
	await process_frame
	assert(level._phase == "memory", "starts in memory")
	for wave in 3:
		level._on_continue()
		assert(level._phase == "choice", "wave %d choice" % wave)
		var choices: Array = level.WAVES[wave].choices
		var wrong: Dictionary = choices.filter(func(c): return not c.ok)[0]
		var right: Dictionary = choices.filter(func(c): return c.ok)[0]
		level._on_choice(wrong)
		await create_timer(2.4).timeout
		assert(level._phase == "choice", "wave %d wrong keeps choice" % wave)
		level._on_choice(right)
		if wave < 2:
			await create_timer(2.6).timeout
			assert(level._wave == wave + 1 and level._phase == "memory",
				"advanced to wave %d" % (wave + 1))
	assert(level._phase == "timing", "gate timing phase")
	level._meter = 0.1
	level._on_push_gate()
	await create_timer(2.0).timeout
	assert(level._phase == "timing", "early push rejected")
	level._meter = 0.55
	level._on_push_gate()
	assert(level._phase == "done", "gate opened")
	assert(level._lamps_on == 3, "all lamps lit")
	print("STORM_TEST_ALL_OK")
	quit()
