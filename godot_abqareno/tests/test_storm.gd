extends SceneTree
## Headless playthrough: flashback mentor memories, Ali walks/picks/uses tools.

func wait_phase(level, phase: String, wave := -1) -> void:
	for i in 600:
		if level._phase == phase and (wave < 0 or level._wave == wave):
			return
		await create_timer(0.05).timeout
	assert(false, "timeout waiting %s wave %d (now %s/%d)" % [phase, wave, level._phase, level._wave])

func _init() -> void:
	var level = load("res://scenes/storm_1.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level._mentor.muted_read_sec = 0.4
	level._mentor.hold_after_voice_sec = 0.05
	assert(level._phase == "memory", "starts in flashback memory")
	for wave in 3:
		await wait_phase(level, "play", wave)
		var tools: Array = level.WAVES[wave].tools
		var wrong: Dictionary = tools.filter(func(c): return not c.ok)[0]
		var right: Dictionary = tools.filter(func(c): return c.ok)[0]
		level._ali.position.x = float(wrong.x)
		level.interact()
		assert(not level._carrying.is_empty(), "picked wrong tool")
		level._ali.position.x = float(level.WAVES[wave].station_x)
		level.interact()
		await wait_phase(level, "play", wave)
		for i in 200:
			if not level._busy:
				break
			await create_timer(0.05).timeout
		assert(level._carrying.is_empty(), "wrong tool rejected")
		level._ali.position.x = float(right.x)
		level.interact()
		level._ali.position.x = float(level.WAVES[wave].station_x)
		level.interact()
		if wave < 2:
			await wait_phase(level, "memory", wave + 1)
	await wait_phase(level, "timing", 2)
	level._meter = 0.1
	level._on_push_gate()
	await create_timer(2.1).timeout
	assert(level._phase == "timing", "early push rejected")
	level._meter = 0.55
	level._on_push_gate()
	assert(level._phase == "done" and level._lamps_on == 3, "gate opened, lamps lit")
	print("STORM_TEST_ALL_OK")
	quit()
