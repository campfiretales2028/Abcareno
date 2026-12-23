extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var level = load("res://scenes/level_3.tscn").instantiate()
	level.auto_explain_law = false
	root.add_child(level)
	var p = level.get_node("Player")
	var a = level.get_node("LowArch")
	var sp = p.get_node("AnimatedSprite2D")
	p.position = a.position + Vector2(105,417)
	for i in 35: await physics_frame
	p.touch_down = true
	for i in 35: await physics_frame
	p.touch_down = false
	var ok := true
	var base_scale = p._base_sprite_scale
	var box = a.get_node("Lead")
	p.touch_right = true
	for phase in ["moving","blocked","released"]:
		if phase == "blocked":
			box.freeze = true
			box.collision_layer = 8
		if phase == "released": p.touch_right = false
		var frames = {}
		for i in (80 if phase=="moving" else 130):
			await physics_frame
			if i < 15: continue
			match phase:
				"moving":
					ok = ok and sp.animation == &"push"
				"blocked":
					ok = ok and sp.animation == &"push" and sp.frame == 2 and p.is_straining
					ok = ok and is_equal_approx(sp.scale.x, base_scale.x) and sp.scale.y >= base_scale.y * 0.969 and is_zero_approx(sp.rotation)
				"released":
					ok = ok and sp.animation == &"idle" and sp.scale.is_equal_approx(base_scale)
			var key = str(sp.animation,sp.frame," ",p.is_straining)
			frames[key] = frames.get(key,0)+1
		if phase == "moving":
			ok = ok and frames.size() >= 3 and box.position.x > 200
		print("RESULT ",ok,base_scale,phase," ",frames," ",box.position," ",sp.scale," ",sp.rotation)
	level.queue_free()
	await process_frame
	quit(0 if ok else 1)
