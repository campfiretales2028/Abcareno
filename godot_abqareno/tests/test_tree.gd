extends SceneTree

var ok := true

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		ok = false
		push_error(label)

func click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	var hub = load("res://scenes/tree_of_knowledge.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	var status: Dictionary = hub.get_leaf_statuses()
	check(status.size() == 6 and status[hub.ELECTRIC] != "locked" and status[hub.SERIES] != "locked" and status[hub.MAGNET] != "locked","Six playable nodes, electricity independent")
	check(not hub._details.visible, "No overlapping titles before selection")
	for i in hub.LEVEL_ORDER.size():
		var level = load(hub.LEVEL_ORDER[i]).instantiate()
		check(level.next_level_scene == hub.LEVELS[i+1].scene,"Wrong next scene after " + level.scene_file_path)
		level.free()
	check(hub._ali_rect.name == "AliReading", "Reader missing")
	var breeze: AudioStreamPlayer = hub.get_node("Breeze")
	check(breeze.playing and breeze.stream.loop_end > 0 and breeze.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Breeze loop missing")
	var reader = hub._ali_rect
	reader.elapsed = reader.RUSTLE_AT - 0.02
	reader._process(0.01)
	check(not reader._page_sound.playing, "Early page rustle")
	reader._process(0.02)
	check(reader._page_sound.playing, "Missing page rustle")
	reader._page_sound.stop()
	reader._process(0.02)
	check(not reader._page_sound.playing, "Repeated page rustle")
	hub.get_node("BirdTimer").start(0.01)
	await create_timer(0.08).timeout
	check(hub.get_node("Birds").playing and hub.get_node("BirdTimer").time_left > 6, "Bird call or reschedule failed")
	for resolution in [Vector2i(1280,720),Vector2i(2400,1080),Vector2i(1024,768),Vector2i(1920,1200),Vector2i(800,480)]:
		root.size = resolution
		for f in 5:
			await process_frame
		var bounds := Rect2(Vector2.ZERO,hub.size)
		var bg := hub.get_node("Background").get_global_rect() as Rect2
		var ali: Rect2 = hub._ali_rect.get_global_rect()
		check(bounds.encloses(ali), "Ali clipped")
		var targets: Array[Rect2] = []
		for i in hub._leaf_nodes.size():
			var target: Rect2 = hub._leaf_nodes[i].node.get_global_rect()
			var point: Vector2 = bg.position + hub.LEVELS[i].point * bg.size / Vector2(2048,1152)
			check(target.get_center().distance_to(point) < 2 and bounds.encloses(target),"Lantern misaligned")
			for other in targets:
				check(not target.intersects(other),"Overlapping lanterns")
			targets.append(target)
			click(point)
			await process_frame
			await process_frame
			check(hub._selection == i and hub._details.visible and hub._title.text == hub.LEVELS[i].title,"Wrong selection %d" % i)
			check(hub._play.disabled == (status[hub.LEVELS[i].scene] == "locked"),"Incorrect lock")
			check(not target.intersects(ali) and not hub._details.get_global_rect().intersects(ali),"Ali obscured")
			check(not hub._details.get_global_rect().intersects(target),"Panel obscures lantern")
		print("TREE ",resolution," viewport=",hub.size," ok=",ok)
		if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
			hub._ali_rect.elapsed = 1.65 if resolution.x == 1280 else 0.0
			hub._ali_rect.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/map-%d.png" % resolution.x)
	# The audio thread releases stopped voices on its own clock, even at fixed FPS.
	var wind_ref: WeakRef = weakref(breeze.stream)
	hub.free()
	var deadline := Time.get_ticks_msec() + 1000
	while wind_ref.get_ref() != null and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await process_frame
	check(wind_ref.get_ref() == null, "Breeze stream retained after leaving the tree")
	print("ALL_OK=",ok)
	quit(0 if ok else 1)
