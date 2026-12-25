extends SceneTree

var failed := false
var guide
var ali: AbqarenoPlayer

func _init() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error("%s at %s" % [label, ali.position])
	else:
		print("PASS: ", label)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev, true)

func walk(x: float) -> void:
	var dir := signf(x - ali.position.x)
	ali.swipe = Vector2i(int(dir), 0)
	for i in 260:
		if (x - ali.position.x) * dir <= 12.0 or paused:
			break
		await physics_frame
	ali.swipe = Vector2i.ZERO
	await frames(14)

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/magnet-" + label + ".png")

func run() -> void:
	var level = preload("res://scenes/electromagnet.tscn").instantiate()
	level.scene_file_path = ""
	root.add_child(level)
	current_scene = level
	guide = level.get_node("MagnetGuide")
	ali = guide.ali

	# Opening Grandpa lesson
	await frames(40)
	check(guide.mentor.is_showing(), "Grandpa auto-plays opening lesson")
	guide.mentor.dismiss()
	await frames(25)
	check(not guide.pad1_down and not guide.portal.monitoring, "Initial lock")

	# Anti-cheese check 1: jumping across Chasm 1 before Latch 1 is blocked!
	ali.swipe = Vector2i(1, -1)
	await frames(45)
	ali.swipe = Vector2i.ZERO
	await frames(35)
	check(ali.position.x < 395.0, "Cannot jump-bypass Chasm 1 before Bridge 1 opens (x=%.1f)" % ali.position.x)
	await walk(185.0)

	# Beat 1: Salim powers Pad 1 -> Wood ignored -> Chasm drop respawns safely -> Drop on Latch opens Bridge 1
	key(KEY_E)
	check(guide.selected, "Salim selected")
	key(KEY_E)
	await frames(85)
	check(guide.pad1_down, "Salim powers Pad 1")

	# Try wooden crate (non-magnetic)
	guide.set_crane_x(guide.WOOD_X)
	await frames(45)
	guide.toggle_crane_magnet()
	await frames(10)
	check(not guide.crate_held and guide._wood_tries == 1, "Crane ignores wooden crate")
	guide.toggle_crane_magnet()

	# Lift iron crate, drop into Chasm 1 -> verify safe respawn!
	guide.set_crane_x(guide.IRON_START_POS.x)
	await frames(45)
	guide.toggle_crane_magnet()
	await frames(45)
	check(guide.crate_held, "Crane lifts iron crate")
	guide.set_crane_x(374.0)
	await frames(35)
	guide.toggle_crane_magnet()
	await frames(70)
	check(not guide.latch1_hit and guide.crate_pos.distance_to(guide.IRON_START_POS) < 5.0, "Iron crate dropped in chasm respawns safely")

	# Lift iron crate and drop onto orange Latch 1 -> opens Bridge 1!
	guide.set_crane_x(guide.IRON_START_POS.x)
	await frames(35)
	guide.toggle_crane_magnet()
	await frames(45)
	guide.set_crane_x(guide.LATCH1_POS.x)
	await frames(50)
	guide.toggle_crane_magnet()
	for f in 140:
		if not guide.bridge1_shape.disabled:
			break
		await physics_frame
	check(guide.latch1_hit and not guide.bridge1_shape.disabled, "Iron crate on latch opens Bridge 1")

	# Beat 2: Strength Dial (0 / 1x / 2x) -> Cannot jump over HeavyBlock at 0 -> 1x rattles only; 2x lifts; 0 lowers!
	await walk(575.0)
	ali.swipe = Vector2i(1, -1)
	await frames(45)
	ali.swipe = Vector2i.ZERO
	await frames(20)
	check(ali.position.x < 610.0, "Cannot jump over HeavyBlock while unlifted (x=%.1f)" % ali.position.x)
	await walk(550.0)
	key(KEY_1)
	await frames(30)
	check(guide.booster_level == 1 and guide.heavy_block.position.y > 340.0, "1x power only rattles heavy block")
	key(KEY_2)
	await frames(95)
	check(guide.booster_level == 2 and guide.heavy_block.position.y <= guide.HEAVY_LIFT_Y + 2.0, "2x power lifts heavy block")
	key(KEY_0)
	await frames(75)
	check(guide.booster_level == 0 and guide.heavy_block.position.y > 320.0, "0 power lowers heavy block back down")
	key(KEY_2)
	await frames(65)
	check(guide.heavy_block.position.y <= guide.HEAVY_LIFT_Y + 2.0, "2x re-lifts heavy block")

	# Anti-cheese check 3: cannot jump across Chasm 2 before pulling & repelling the rail cart!
	await walk(840.0)
	ali.swipe = Vector2i(1, -1)
	await frames(45)
	ali.swipe = Vector2i.ZERO
	await frames(35)
	check(ali.position.x < 925.0, "Cannot jump-bypass Chasm 2 before using rail cart (x=%.1f)" % ali.position.x)

	# Beat 3: Real N (Red) / S (Blue) Pole Deduction on N-Pole Rail Cart!
	await walk(725.0)
	# Wrong pole: N (Red) repels N (Red) cart -> stays on right!
	key(KEY_1)
	await frames(15)
	check(guide.coil_pole == 1 and guide.cart_bump_timer > 0.0 and guide.rail_cart.position.x >= guide.CART_RIGHT_X - 2.0, "Wrong pole N repels N cart (does not pull)")
	# Right pole: S (Blue) attracts N (Red) cart -> pulls to island!
	key(KEY_2)
	await frames(45)
	check(guide.rail_cart.position.x <= guide.CART_LEFT_X + 2.0, "Opposite pole S attracts N cart to island")
	await capture("v3-poles")

	# Ali boards cart -> flips to N (Red) -> repels across Chasm 2!
	await walk(guide.CART_LEFT_X)
	check(guide._on_cart(), "Ali boarded N-pole rail cart")
	key(KEY_1)
	await frames(45)
	await walk(1120.0)
	check(guide._on_right_platform(), "Like pole N repelled Ali across Chasm 2 to far platform")

	# Beat 4: Unassisted Transfer Check on S (Blue) Magnetic Bolt!
	# Wrong pole: S (Blue) repels S bolt -> stays locked!
	key(KEY_2)
	await frames(15)
	check(guide.lock_bolt == 0.0 and guide.lock_bump_timer > 0.0 and guide.bridge2_shape.disabled, "Transfer check: S (Blue) repels S bolt (stays locked)")
	# Right pole: N (Red) attracts S bolt -> unlocks Bridge 2 -> Salim runs across -> Exit!
	key(KEY_1)
	for f in 240:
		if guide.portal.monitoring:
			break
		await physics_frame
	check(guide.lock_bolt >= 1.0 and not guide.bridge2_shape.disabled and guide.salim_reunited and guide.portal.monitoring, "Transfer check: N (Red) attracts S bolt, opens Bridge 2, reunites Salim")
	await walk(1188.0)
	await frames(20)
	check(level._level_won, "Ali exits Level 3")

	paused = false
	level.free()
	for i in 25:
		OS.delay_msec(5)
		await process_frame
	print("MAGNET_OK=", not failed)
	quit(1 if failed else 0)
