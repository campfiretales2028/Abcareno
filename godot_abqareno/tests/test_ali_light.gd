extends SceneTree
# Render an identical pose with and without Ali's workshop pass.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/series_switches.tscn").instantiate()
	root.size = Vector2i(1280,720)
	root.add_child(scene)
	var ali: AbqarenoPlayer = scene.get_node("Player")
	var sprite: AnimatedSprite2D = ali.get_node("AnimatedSprite2D")
	var ok := true
	for pose in ["idle","walk","pad"]:
		ali.swipe = Vector2i.RIGHT if pose == "walk" else Vector2i.ZERO
		if pose == "pad":
			ali.position.x = 853
			ali.velocity = Vector2.ZERO
		for i in 20:
			await physics_frame
		paused = true
		var material := ali.pose_material
		ok = ok and sprite.material == material
		if pose == "pad":
			ok = ok and float(material.get_shader_parameter("bounce")) > 0
		if DisplayServer.get_name() != "headless":
			var area := Rect2i(Vector2i(ali.position) - Vector2i(53,110), Vector2i(106,140))
			await RenderingServer.frame_post_draw
			var lit := root.get_texture().get_image().get_region(area)
			var original := ShaderMaterial.new()
			original.shader = preload("res://scripts/kid_idle.gdshader")
			original.set_shader_parameter("idle_seconds", ali._idle_seconds)
			sprite.material = null if pose == "walk" else original
			await RenderingServer.frame_post_draw
			var base := root.get_texture().get_image().get_region(area)
			sprite.material = material
			var changed := 0
			for y in area.size.y:
				for x in area.size.x:
					var difference := lit.get_pixel(x,y) - base.get_pixel(x,y)
					if absf(difference.r) + absf(difference.g) + absf(difference.b) > 0.09:
						changed += 1
			print(pose, " changed pixels ",changed)
			ok = ok and changed > 300
			if "--capture" in OS.get_cmdline_user_args():
				base.save_png("res://.godot/ali-base-" + pose + ".png")
				lit.save_png("res://.godot/ali-lit-" + pose + ".png")
		paused = false
	scene.free()
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	print("ALI_LIGHT_OK=",ok)
	quit(0 if ok else 1)
