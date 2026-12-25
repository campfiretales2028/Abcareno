extends SceneTree

var failed := false
var guide
var level

func check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error(description)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = guide.get_canvas_transform() * point
	event.pressed = down
	root.push_input(event, true)

func tap(point: Vector2) -> void:
	touch(point, true)
	touch(point, false)

func walk(x: float) -> void:
	var direction := signf(x - guide.ali.position.x)
	var origin := Vector2(600, 325)
	touch(origin, true)
	var drag := InputEventScreenDrag.new()
	drag.position = guide.get_canvas_transform() * (origin + Vector2(direction*100,0))
	root.push_input(drag, true)
	for i in 300:
		if (x - guide.ali.position.x)*direction <= 12 or paused:
			break
		await physics_frame
	touch(origin, false)
	await frames(14)

func _init() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/series-" + label + ".png")

func run() -> void:
	var previous := SaveGame.load_progress()
	var scene := preload("res://scenes/series_switches.tscn")
	for first in [0,1]:
		root.size = Vector2i(2400,1080) if first else Vector2i(1280,720)
		level = scene.instantiate()
		root.add_child(level)
		current_scene = level
		guide = level.get_node("SeriesGuide")
		await frames(15)
		await capture(str(first))
		check(not guide.latched and not guide.portal.monitoring, "Exit initially closed")
		touch(guide.salim.position, true)
		var drag := InputEventScreenDrag.new()
		drag.position = guide.get_canvas_transform() * (guide.salim.position + Vector2(80,0))
		root.push_input(drag, true)
		touch(guide.salim.position, false)
		check(not guide.selected, "Dragging must not select Salim")
		await walk(guide.PADS[first])
		check(guide.pressed[first] and not guide.latched, "First contact only")
		check(guide.salim.speaking and guide.sfx.is_voice_playing() and guide.sfx._voice_player.stream == guide.OFFER, "Salim offer missing")
		await walk(guide.PADS[1-first])
		check(not guide.pressed[first] and guide.pressed[1-first] and not guide.latched, "Solo crossing must release first switch")
		await frames(150)
		check(guide._reminded, "Missing mentor")
		check(guide.mentor.opening_voice != null and guide.sfx.is_voice_playing(), "Hakim's hint was silent")
		if first == 1:
			guide.mentor.toggle_or_replay()
			await frames(60)
			check(not guide.sfx.is_voice_playing(), "Hint audio continued after dismiss")
			guide.mentor.toggle_or_replay()
			await frames(5)
			check(guide.sfx.is_voice_playing(), "Manual hint did not replay Hakim's voice")
		if first == 0:
			await walk(1165)
			check(guide.ali.position.x < 1105 and not level._level_won, "Closed gate bypassed")
			await walk(guide.PADS[1-first])
		tap(guide.salim.position)
		check(guide.selected, "Salim tap")
		check(not guide.sfx.is_voice_playing(), "Salim selection should dismiss the memory")
		tap(Vector2(guide.PADS[1-first],545))
		check(guide.sfx.is_voice_playing() and guide.sfx._voice_player.stream == guide.ANSWER, "Missing command acknowledgement")
		await frames(140)
		check(not guide.latched and guide.destination == 1-first, "Sharing one switch cannot open door")
		tap(guide.salim.position)
		tap(Vector2(guide.PADS[first],545))
		check(not guide.latched, "Command should not instantly close switch")
		await frames(45)
		check(guide.salim.animation == &"stride" and guide.salim.feet.y > 544, "Salim needs a grounded walk")
		await capture("walk%d" % first)
		await frames(113)
		check(guide.powered and guide.lifting and guide.sfx.get_loop_gain("series_coil") > 0.1, "Coil not energized")
		check(level.get_node("WorkshopLight").coil.energy > 0.1, "Missing coil light")
		check(guide.sfx.get_loop_gain("gate_grind") > 0.1, "Gate audio stopped during lift")
		await capture("live%d" % first)
		await frames(102)
		await capture("success%d" % first)
		check(guide.powered and guide.salim.won, "Salim released the pad during celebration")
		guide.sfx.set_muted(true)
		await frames(35)
		check(guide.sfx.get_loop_gain("series_coil") < 0.01, "Muted coil still audible")
		guide.sfx.set_muted(false)
		await frames(18)
		check(guide.salim.speaking and guide.sfx.is_voice_playing() and guide.sfx._voice_player.stream == guide.EVEN, "Missing Salim closing line after unmute")
		check(guide.latched and guide.door.position.y < 210, "Door should rise")
		check(absf(guide.salim.feet.x - guide.PADS[first]) < 1, "Salim missed the center of the switch")
		await walk(600)
		check(not guide.pressed[1-first] and guide.latched, "Latch must hold")
		check(not guide.powered and guide.sfx.get_loop_gain("series_coil") < 0.01, "Current persisted with an open switch")
		await frames(300)
		check(guide.portal.monitoring and guide.door.position.y < 210, "Exit accessible")
		check(previous == SaveGame.load_progress(), "Campaign checkpoint changed")
		await walk(1165)
		check(level._level_won, "Cannot finish")
		check(guide.ali.get_node("AnimatedSprite2D").material == guide.ali.pose_material, "Ali lost the workshop lighting during victory")
		paused = false
		level.free()
		await frames(5)
		print("Series route ", first, " OK=", not failed)
	# Allow the audio mixer to release the last scene's voices at fixed FPS.
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	quit(1 if failed else 0)
