extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var cases := []
	for scene in ["level_1", "level_2", "level_3", "level_4", "chem_1", "chem_2", "chem_3", "chem_volcano", "conductors_1"]:
		var level = load("res://scenes/%s.tscn" % scene).instantiate()
		var ali = level.get_node("Player")
		level.remove_child(ali)
		level.free()
		ali.position = Vector2(cases.size() * 300, 0)
		root.add_child(ali)
		var sprite: AnimatedSprite2D = ali.get_node("AnimatedSprite2D")
		cases.append({"scene":scene,"ali":ali,"sprite":sprite,"rest":sprite.position,"ok":true,"peak":0.0})
	await physics_frame
	await physics_frame
	for test in cases:
		var ali = test.ali
		ali.set_physics_process(false)
		test.size = test.sprite.scale
		# Simulate an exit reached during a jump squash/stretch.
		test.sprite.scale *= Vector2(0.86,1.15)
		test.sprite.position.y += 5
		var celebration = preload("res://scripts/victory.gd").new()
		ali.add_child(celebration)
		celebration.play(ali.prepare_victory_sprite())
	for frame in 125:
		await process_frame
		for test in cases:
			test.ok = test.ok and test.sprite.scale.is_equal_approx(test.size)
			test.peak = maxf(test.peak, test.rest.y - test.sprite.position.y)
	var ok := true
	for test in cases:
		test.ok = test.ok and test.sprite.animation == &"idle" and test.sprite.position.distance_to(test.rest) < 2
		test.ok = test.ok and absf(test.peak / test.size.y - cases[0].peak / cases[0].size.y) < 1 and test.peak > 0
		print("VICTORY ",test.scene," ok=",test.ok," scale=",test.size," peak=",test.peak," rest=",test.rest)
		ok = ok and test.ok
		test.ali.free()
	print("ALL_OK=",ok)
	quit(0 if ok else 1)
