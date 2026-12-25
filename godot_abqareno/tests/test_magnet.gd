extends SceneTree

var failed := false
var guide
var ali: AbqarenoPlayer

func _init() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error("%s at %s phase %d" % [label,ali.position,guide.phase])

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func tap(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = guide.get_canvas_transform() * point
		event.pressed = down
		root.push_input(event, true)

func run_to(x: float) -> void:
	ali.touch_right = true
	for i in 130:
		if ali.position.x >= x or paused:
			return
		await physics_frame

func leap() -> void:
	ali.touch_jump_held = true
	ali.request_jump()
	await frames(46)
	ali.touch_jump_held = false

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/magnet-" + label + ".png")

func run() -> void:
	var level = preload("res://scenes/electromagnet.tscn").instantiate()
	# Keep the test victory out of the user's completed levels.
	level.scene_file_path = ""
	root.add_child(level)
	current_scene = level
	guide = level.get_node("MagnetGuide")
	ali = guide.ali
	await frames(15)
	await capture("start")
	check(not guide.powered and not guide.portal.monitoring, "Initial lock")
	tap(guide.lever.position)
	await run_to(380)
	await leap()
	ali.touch_right = false
	await frames(50)
	check(ali.position.x < 400 and ali.is_on_floor() and guide.bridge_shape.disabled, "Solo bypass or failed recovery")
	tap(guide.salim.position)
	check(guide.selected, "Salim selection")
	tap(guide.pad.position)
	await frames(125)
	check(guide.powered and guide.box.position.y == guide.upper_stop, "Lift")
	await run_to(376)
	await leap()
	ali.touch_right = false
	await frames(16)
	check(ali.is_on_floor() and absf(ali.position.y-416)<1, "First jump")
	check(is_equal_approx(guide.box.position.y + guide.rails.SHOE_Y,guide.rails.position.y), "Stop contact")
	await capture("box")
	await run_to(720)
	await leap()
	await run_to(965)
	ali.touch_right = false
	await frames(14)
	check(guide.salim.speaking and guide.bridge_shape.disabled, "Salim line")
	tap(guide.lever.position)
	await frames(310)
	check(guide.mentor.is_showing() and guide.powered and guide.bridge_shape.disabled, "Lesson and bridge interlock")
	await frames(155)
	check(not guide.powered and guide.box.position.y == guide.lower_stop and not guide.bridge_shape.disabled and not guide.portal.monitoring, "Release and fall")
	await capture("bridge")
	await frames(220)
	check(guide.salim.won and guide.portal.monitoring, "Reunion")
	await run_to(1180)
	check(level._level_won, "Exit")
	paused = false
	level.free()
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	print("MAGNET_OK=",not failed)
	quit(1 if failed else 0)


