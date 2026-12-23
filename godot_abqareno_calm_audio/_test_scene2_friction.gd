extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var level := preload("res://scenes/level_2.tscn").instantiate()
	var ramp := level.get_node("SmoothRamp") as StaticBody2D
	var ok := true
	for id in ["SteelBall", "WoodenChock", "WoodenChock2"]:
		var body := level.get_node(id).duplicate() as RigidBody2D
		var lane := Node2D.new()
		root.add_child(lane)
		lane.add_child(ramp.duplicate())
		lane.add_child(body)
		var ball: bool = id == "SteelBall"
		body.rotation = ramp.rotation
		body.position = ramp.transform * Vector2(-130, -39 if ball else -23)
		var downhill := ramp.transform.x
		for frame in 46:
			await physics_frame
			if frame in [15, 30, 45]:
				print(id, " frame ", frame, " downhill px/s ", body.linear_velocity.dot(downhill))
		var speed := body.linear_velocity.dot(downhill)
		ok = ok and (speed > 100 if ball else absf(speed) < 5)
		lane.queue_free()
		await process_frame
	level.free()
	quit(0 if ok else 1)
