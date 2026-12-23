extends "_test_mobile.gd"

func run():
	var passed := true
	for wait_frames in [12, 45, 180]:
		var result: bool = await cross(wait_frames)
		passed = passed and result
	print("FIRST_CROSSING ", passed)
	quit(0 if passed else 1)

func jump_right(p: AbqarenoPlayer):
	touch(0,true)
	drag(0,Vector2(90,-90))
	for i in 65:
		await physics_frame
		if i > 5 and p.is_on_floor(): break
	touch(0,false)

func cross(wait_frames: int) -> bool:
	var level = load("res://scenes/level_3.tscn").instantiate()
	level.auto_explain_law = false
	root.add_child(level)
	var p: AbqarenoPlayer = level.player
	var raft = level.get_node("CedarWoodRaft")
	var gate = level.get_node("UnderwaterSwitchAndGate")
	for i in 40: await physics_frame
	touch(0,true)
	drag(0,Vector2(90,0))
	for i in 340:
		await physics_frame
		if p.position.x >= 400: break
	touch(0,false)
	for i in wait_frames: await physics_frame
	var start: float = raft.position.x
	await jump_right(p)
	var boarded: bool = p._floor_body == raft
	touch(0,true)
	drag(0,Vector2(0,90))
	for i in 170: await physics_frame
	touch(0,false)
	var pulled: bool = p._floor_body == raft and raft.position.x > 745 and raft.position.x < 770
	for i in 12: await physics_frame
	await jump_right(p)
	for i in 12: await physics_frame
	var crossed: bool = gate.is_pressed and p.is_on_floor() and p.position.x > 820 and not p.is_dead
	print("WAIT ",wait_frames," raft ",start," boarded ",boarded," pulled ",pulled," exit ",p.position)
	level.queue_free()
	await process_frame
	return start < 580 and boarded and pulled and crossed
