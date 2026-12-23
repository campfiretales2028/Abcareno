extends SceneTree

func _initialize():
	run.call_deferred()

func touch(index: int, down: bool, pos := Vector2(500,360)):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = pos
	root.push_input(event,true)

func drag(index: int, offset: Vector2):
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = Vector2(500,360)+offset
	event.relative = offset
	root.push_input(event,true)

func run():
	var level = load("res://scenes/level_3.tscn").instantiate()
	level.auto_explain_law = false
	root.add_child(level)
	var p = level.player
	var hud = level.hud.get_child(0)
	var ok: bool = hud.button_zones.size() == 1 and level._move_tip == null
	for res in [Vector2i(1280,720),Vector2i(2400,1080),Vector2i(1024,768),Vector2i(1920,1200),Vector2i(800,480)]:
		root.size = res
		for i in 5: await process_frame
		var rect = hud.get_global_rect()
		var header = hud.get_child(0).get_global_rect()
		print("LAYOUT ",res," ",rect," panel ",header)
		for zone in hud.button_zones:
			ok = ok and rect.encloses(zone.get_global_rect()) and not header.intersects(zone.get_global_rect())
	for i in 35: await physics_frame
	touch(0,true)
	ok = ok and hud.arrows.visible and hud._arrow_direction(0) == Vector2.UP
	drag(0,Vector2(-80,0))
	for i in 2: await physics_frame
	touch(0,false)
	for i in 5: await physics_frame
	ok = ok and p.swipe == Vector2i.ZERO and is_zero_approx(p.velocity.x)
	ok = ok and not hud.arrows.visible
	var start = p.position.x
	touch(0,true)
	drag(0,Vector2(80,5))
	for i in 8: await physics_frame
	ok = ok and p.position.x > start
	touch(1,true)
	drag(1,Vector2(0,-90))
	for i in 3: await physics_frame
	print("JUMP ",p.swipe,p.velocity)
	ok = ok and p.swipe == Vector2i(1,-1) and p.velocity.y < 0
	touch(1,false)
	ok = ok and p.swipe == Vector2i.RIGHT
	drag(0,Vector2(-45,0))
	for i in 5: await physics_frame
	ok = ok and p.swipe == Vector2i.RIGHT
	ok = ok and hud.arrows.visible and hud._arrow_direction(0) == Vector2.RIGHT
	drag(0,Vector2(-70,0))
	for i in 4: await physics_frame
	ok = ok and p.swipe == Vector2i.LEFT
	touch(0,false)
	ok = ok and p.swipe == Vector2i.ZERO
	for i in 80: await physics_frame
	touch(2,true)
	drag(2,Vector2(3,90))
	for i in 10: await physics_frame
	print("CROUCH ",p.swipe,p.is_crouching)
	ok = ok and p.is_crouching
	touch(2,false)
	for i in 6: await physics_frame
	ok = ok and not p.is_crouching
	level.queue_free()
	await process_frame
	level = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(level)
	for i in 35: await physics_frame
	var tip: PanelContainer = level._move_tip
	ok = ok and tip.is_visible_in_tree() and tip.get_global_rect().has_area()
	ok = ok and tip.get_parent().get_global_rect().encloses(tip.get_global_rect())
	ok = ok and not tip.get_global_rect().intersects(tip.get_parent().get_child(0).get_global_rect())
	var origin: Vector2 = level.player.position
	# Brief wrong-way diagonal, then a steady right jump.
	touch(0,true)
	drag(0,Vector2(-80,-90))
	for i in 2: await physics_frame
	ok = ok and level.player.swipe == Vector2i.UP and level.player.velocity.y < 0
	ok = ok and level.player.position.x >= origin.x - 0.1
	drag(0,Vector2(85,-90))
	for i in 5: await physics_frame
	ok = ok and level.player.swipe == Vector2i(1,-1)
	drag(0,Vector2(-52,-90))
	for i in 5: await physics_frame
	ok = ok and level.player.swipe == Vector2i(1,-1)
	# At the same horizontal offset, only the diagonal outside the ring turns Ali.
	drag(0,Vector2(-50,-50))
	for i in 2: await physics_frame
	drag(0,Vector2(-50,-35))
	for i in 5: await physics_frame
	ok = ok and level.player.swipe == Vector2i(1,-1)
	drag(0,Vector2(-50,-50))
	for i in 4: await physics_frame
	ok = ok and level.player.swipe == Vector2i(-1,-1)
	ok = ok and level.hud.get_child(0)._arrow_direction(0).is_equal_approx(Vector2(-1,-1).normalized())
	print("STABILIZATION ",ok)
	touch(0,false)
	for i in 75: await physics_frame
	level.player.position = origin
	level.player.velocity = Vector2.ZERO
	for i in 10: await physics_frame
	var walk_text: String = tip.instruction.text
	touch(0,true)
	drag(0,Vector2(90,0))
	for i in 30: await physics_frame
	touch(0,false)
	ok = ok and tip.visible and tip.instruction.text != walk_text
	touch(0,true)
	drag(0,Vector2(0,-90))
	for i in 30: await physics_frame
	touch(0,false)
	for side in [1, -1]:
		for i in 60: await physics_frame
		ok = ok and tip.visible and tip.step == (2 if side == 1 else 3)
		# Start both trials on the same ground, away from the moving crate.
		level.player.position = origin
		level.player.velocity = Vector2.ZERO
		for i in 10: await physics_frame
		touch(0,true)
		drag(0,Vector2(90 * side,-90))
		for i in 4: await physics_frame
		touch(0,false)
		for i in 26: await physics_frame
		var short_distance: float = (level.player.position.x - origin.x) * side
		ok = ok and tip.visible and tip.step == (2 if side == 1 else 3)
		for i in 35: await physics_frame
		level.player.position = origin
		level.player.velocity = Vector2.ZERO
		for i in 10: await physics_frame
		touch(0,true)
		drag(0,Vector2(90 * side,-90))
		for i in 30: await physics_frame
		touch(0,false)
		var held_distance: float = (level.player.position.x - origin.x) * side
		print("DIAGONAL ",side," short ",short_distance," held ",held_distance," step ",tip.step)
		ok = ok and held_distance > short_distance and short_distance > 0
	ok = ok and not tip.visible
	print("MOBILE_OK ",ok)
	level.queue_free()
	await process_frame
	quit(0 if ok else 1)
