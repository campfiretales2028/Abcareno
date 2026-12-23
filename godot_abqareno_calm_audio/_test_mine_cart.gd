extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var ok := true
	for load_count in [0, 2]:
		var area := preload("res://scenes/quarry_loading.tscn").instantiate()
		# Exercise nonzero world placement without running the puzzle controller.
		area.position = Vector2(1200,620)
		area.set_physics_process(false)
		area.get_node("Chock").free()
		root.add_child(area)
		area.set_physics_process(false)
		var cart := area.get_node("Cart") as RigidBody2D
		if load_count:
			cart.load_crate(area.get_node("OreA"))
			cart.load_crate(area.get_node("OreB"))
		ok = ok and is_equal_approx(cart.total_mass(), 8.0 + load_count * 6.0)
		cart.freeze = false
		var peak_error := 0.0
		var tilt := 0.0
		var spun := [false, false]
		for i in 320:
			await physics_frame
			if cart.position.x < 570.0 and cart.linear_velocity.x < 85.0:
				cart.apply_central_force(Vector2.RIGHT * cart.mass * 360.0)
			tilt = maxf(tilt, cart.rotation)
			for j in 2:
				var side: String = ["Rear", "Front"][j]
				var wheel := cart.get_node(side + "Wheel") as RigidBody2D
				var axle := cart.get_node(side + "Axle") as PinJoint2D
				peak_error = maxf(peak_error, wheel.global_position.distance_to(axle.global_position))
				if wheel.angular_velocity > 10.0:
					spun[j] = true
			if cart.position.x > 960.0:
				break
		print("RESULT cart kg=",cart.total_mass()," wheels=",spun," max offset=",peak_error," pitch=",tilt," x=",cart.position.x)
		ok = ok and spun.all(func(v): return v) and peak_error < 2.0 and tilt > 0.30 and cart.position.x > 960.0
		area.queue_free()
		await process_frame
	quit(0 if ok else 1)
