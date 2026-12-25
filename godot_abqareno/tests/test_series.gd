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

func run() -> void:
	var previous := SaveGame.load_progress()
	var scene := preload("res://scenes/series_switches.tscn")
	level = scene.instantiate()
	level.scene_file_path = ""
	root.add_child(level)
	current_scene = level
	guide = level.get_node("SeriesGuide")

	# Grandpa auto-plays at start.
	await frames(40)
	check(guide.mentor.is_showing(), "Grandpa auto-plays opening lesson in Series")
	guide.mentor.dismiss()
	await frames(30)
	check(not guide.latched and not guide.portal.monitoring, "Exit initially closed")
	check(absf(guide.crate.position.x - 180.0) < 25.0, "Crate starts near Pad 1")

	# Push Crate onto Pad 1 (256) as Ali walks right from x=95.
	await walk(218.0)
	check(guide.pressed[0] and absf(guide.crate.position.x - guide.PADS[0]) <= guide.HALF_WIDTH, "Crate holds Pad 1 (x=%.1f)" % guide.crate.position.x)

	# Command Salim onto Pad 2 (542) -> Gate 1 rises!
	tap(guide.salim.position)
	check(guide.selected, "Salim selected")
	tap(Vector2(guide.PADS[2], 545))
	check(guide.selected, "Salim cannot target Pad 3 while Gate 1 is closed")
	tap(Vector2(guide.PADS[1], 545))
	await frames(130)
	check(guide.gate1_powered and guide.first_gate.position.y <= 210.0, "Gate 1 opened with Crate on 1 + Salim on 2 (y=%.1f)" % guide.first_gate.position.y)

	# Move Salim off Pad 2 -> electricity stops -> Gate 1 drops slowly!
	var open_y: float = guide.first_gate.position.y
	tap(guide.salim.position)
	tap(Vector2(guide.PADS[0], 545))
	await frames(90)
	check(not guide.gate1_powered and guide.first_gate.position.y > open_y + 20.0 and guide.first_gate.position.y < 430.0,
		"Gate 1 drops slowly when power stops (y=%.1f)" % guide.first_gate.position.y)

	# Put Salim back on Pad 2 -> Gate 1 rises again and stays open!
	tap(guide.salim.position)
	tap(Vector2(guide.PADS[1], 545))
	await frames(140)
	check(guide.gate1_powered and guide.first_gate.position.y <= 210.0, "Gate 1 reopened with Crate + Salim")

	# Ali hops right over the crate on Pad 1 (leaving it holding Pad 1) and walks past open Gate 1 onto Pad 3 (925)!
	var origin := Vector2(600, 325)
	touch(origin, true)
	var jump_right := InputEventScreenDrag.new()
	jump_right.position = guide.get_canvas_transform() * (origin + Vector2(100, -100))
	root.push_input(jump_right, true)
	await frames(45)
	touch(origin, false)
	await frames(14)
	await walk(guide.PADS[2])
	for f in 180:
		if guide.salim_escaping:
			break
		await physics_frame
	check(guide.salim_escaping and guide.door.position.y <= 235.0 and guide.portal.monitoring, "Salim runs when both Gate 1 and Gate 2 are open")

	# Verify the last door actually starts dropping slowly once Salim leaves Pad 2, while Ali & Salim race to the exit!
	for f in 60:
		if not guide.gate2_powered:
			break
		await physics_frame
	var door_top_y: float = guide.door.position.y
	await frames(45)
	check(not guide.gate2_powered and guide.door.position.y > door_top_y + 15.0 and guide.door.position.y < 330.0,
		"Last door drops slowly when power stops (y %.1f -> %.1f)" % [door_top_y, guide.door.position.y])
	check(guide.salim.feet.x > 800.0, "Salim is sprinting toward the exit behind Ali (x=%.1f)" % guide.salim.feet.x)
	check(previous == SaveGame.load_progress(), "Campaign checkpoint unchanged")

	await walk(1165)
	check(level._level_won, "Ali exits before the last door closes")
	paused = false
	level.free()
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	print("Series continuous+crate+run OK=", not failed)
	quit(1 if failed else 0)
