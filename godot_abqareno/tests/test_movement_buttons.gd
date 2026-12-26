extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ok := true
	for path in [TreeOfKnowledge.ELECTRIC, TreeOfKnowledge.MAGNET]:
		var scene: Node = load(path).instantiate()
		scene.scene_file_path = ""
		root.add_child(scene)
		var hud = scene.get_node("HUD/MobileHUD")
		if hud._pad_left == null:
			hud._build_touch_buttons()
		for resolution in [Vector2i(844,390), Vector2i(800,480), Vector2i(1024,768)]:
			root.size = resolution
			for frame in 5:
				await process_frame
			var targets: Array[Rect2] = []
			for pad in [hud._pad_left, hud._pad_right]:
				for button in pad.get_children():
					var rect: Rect2 = button.get_global_rect()
					ok = ok and rect.size == Vector2(104,104) and hud.get_global_rect().encloses(rect)
					for other in targets:
						ok = ok and not rect.intersects(other)
					for zone in hud.button_zones:
						if zone != pad:
							ok = ok and not rect.intersects(zone.get_global_rect())
					targets.append(rect)
			ok = ok and targets.size() == 4
			print(path, " ", resolution, " movement buttons OK=", ok)
		scene.free()
		# Allow the audio thread to release the scene’s sounds.
		for frame in 25:
			OS.delay_msec(5)
			await process_frame
	quit(0 if ok else 1)
