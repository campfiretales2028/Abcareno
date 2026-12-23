extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var level := preload("res://scenes/level_3.tscn").instantiate()
	level.set("auto_explain_law", false)
	root.add_child(level)
	var player := level.get_node("Player") as AbqarenoPlayer
	var ok := true
	for id in ["LogCrossing","MillLock","CableFerry","LowArch"]:
		var reach := level.get_node(id) as Node2D
		player.position = reach.position + Vector2(42,417)
		for i in 50:
			await physics_frame
		if id=="MillLock":
			for id_block in ["BlockB","Iron"]:
				var cargo := reach.get_node(id_block)
				reach.chosen.append(cargo)
				cargo.position = Vector2(442 if id_block=="BlockB" else 544,575)
			for i in 120:
				await physics_frame
			ok = ok and not reach.get("released") and reach.get("lift") > 15
			var water := reach.get_node("River") as WaterZone
			ok = ok and is_equal_approx(water.position.y+water.get_zone_size().y/2,710)
		if id=="CableFerry":
			var stone := reach.get_node("Stone")
			reach.chosen.append(stone)
			stone.position = Vector2(518,540)
			for i in 90:
				await physics_frame
			ok = ok and reach.latched and not reach.released and reach.cable_travel == 0
		if id=="LowArch":
			ok = ok and not reach.get("released") and reach.get("opening") == 0
		var river := reach.get_node("River") as Area2D
		player.position = reach.position + river.position + Vector2(0,40)
		for i in 12:
			await physics_frame
		var sank := player.drowned
		for i in 165:
			await physics_frame
		var fresh := level.get_node(id) as Node2D
		var restored := not is_instance_valid(reach) and not player.drowned and not player.is_dead and player.is_on_floor() and player.modulate.a == 1.0 and player.position.distance_to(fresh.position+Vector2(42,421)) < 3.0
		level.call("_restart_scene")
		for i in 25:
			await physics_frame
		var manual := not is_instance_valid(fresh)
		print("RESULT ",id," sank=",sank," restored=",restored," manual=",manual)
		ok = ok and sank and restored and manual
	level.queue_free()
	await process_frame
	quit(0 if ok else 1)
