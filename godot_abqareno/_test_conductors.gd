extends SceneTree
## Logic test for «الطريق المقطوع»: wood/rubber insulate, metal conducts,
## and the pull mechanic can drag a wrong box back out of the gap.
## Run: godot --headless --fixed-fps 60 --script _test_conductors.gd

var _failures: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		_failures.append(label)
		print("FAIL: ", label)


func _wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _place(body: RigidBody2D, pos: Vector2) -> void:
	body.freeze = true
	body.global_position = pos
	body.linear_velocity = Vector2.ZERO
	body.freeze = false
	body.sleeping = false


func _init() -> void:
	var scene: PackedScene = load("res://scenes/conductors_1.tscn")
	_check(scene != null, "conductors_1.tscn loads")
	var level = scene.instantiate()
	root.add_child(level)
	await _wait_frames(90)
	var guide = level.get_node("ConductorsGuide")
	var wood: RigidBody2D = level.get_node("WoodBox")
	var metal: RigidBody2D = level.get_node("MetalBox")
	var rubber: RigidBody2D = level.get_node("RubberBox")
	var player: CharacterBody2D = level.get_node("Player")
	var door: Node2D = level.get_node("ElectricDoor")

	_check(guide.current_material == "wood", "wood starts in gap (got '%s')" % guide.current_material)
	_check(not guide.door_open and not guide.powered, "wood insulates: door closed, no current")

	# Rubber in the gap must also fail.
	_place(wood, Vector2(640, 516))
	_place(rubber, Vector2(830, 516))
	await _wait_frames(90)
	_check(guide.current_material == "rubber", "rubber registered in gap (got '%s')" % guide.current_material)
	_check(not guide.door_open and not guide.powered, "rubber insulates: door closed, no current")

	# Pull mechanic: stand left of the rubber box, hold grab, walk left.
	_place(wood, Vector2(300, 516))
	_place(metal, Vector2(420, 516))
	await _wait_frames(10)
	player.global_position = Vector2(760, 518)
	player.velocity = Vector2.ZERO
	await _wait_frames(5)
	Input.action_press("grab")
	for i in 70:
		player.global_position.x -= 3.2
		await physics_frame
	Input.action_release("grab")
	await _wait_frames(20)
	_check(rubber.global_position.x < 720.0, "pull drags wrong box out of gap (rubber x=%.0f)" % rubber.global_position.x)

	# Metal in the gap conducts: power on, door opens.
	var door_y_before := door.global_position.y
	_place(metal, Vector2(830, 516))
	await _wait_frames(150)
	_check(guide.current_material == "metal", "metal registered in gap (got '%s')" % guide.current_material)
	_check(guide.powered and guide.door_open, "metal conducts: powered + door_open")
	_check(door.global_position.y < door_y_before - 120.0, "door slid open (y %.0f -> %.0f)" % [door_y_before, door.global_position.y])

	# Completion flow: walk through the open door into the exit portal.
	player.global_position = Vector2(1165, 518)
	player.velocity = Vector2.ZERO
	await _wait_frames(40)
	_check(bool(level.get("_level_won")), "entering open door completes level via existing flow")
	paused = false

	if _failures.is_empty():
		print("ALL CONDUCTORS TESTS PASSED")
		quit(0)
	else:
		print("FAILURES: ", _failures)
		quit(1)
