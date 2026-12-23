extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var level = load("res://scenes/level_3.tscn").instantiate()
	level.auto_explain_law = false
	root.add_child(level)
	var crossing = level.get_node("LogCrossing")
	var player = level.get_node("Player")
	var raft = crossing.get_node("Raft")
	var line = crossing.line
	raft.position = Vector2(720,480)
	player.position = crossing.position + Vector2(720,430)
	for i in 50: await physics_frame
	var start: float = raft.position.x
	var ok: bool = absf(start-720) < 1 and not line.show_grip
	player.touch_down = true
	var hands := {}
	for i in 48:
		await physics_frame
		if line.show_grip:
			hands[int(line.pose_cycle)] = true
			ok = ok and line.points[0] == line.left and line.points[-1] == line.right
	var speed: float = raft.linear_velocity.x
	ok = ok and hands.size() == 2 and speed > 0 and raft.position.x > start+20
	player.touch_down = false
	for i in 12: await physics_frame
	ok = ok and not line.show_grip and raft.linear_velocity.x > 0 and raft.linear_velocity.x < speed
	print("RESULT handline ",ok," hands=",hands," pulling=",speed," coasting=",raft.linear_velocity.x)
	level.queue_free()
	await process_frame
	quit(0 if ok else 1)
