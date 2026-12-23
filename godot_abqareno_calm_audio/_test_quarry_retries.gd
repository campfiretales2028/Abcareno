extends SceneTree
# Isolate the release conditions. The main suite covers the continuous player route.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ok := true
	for trial in ["empty", "one", "obstructed", "fast", "slow", "unloaded", "manual"]:
		var level := preload("res://scenes/level_2.tscn").instantiate()
		level.set("auto_explain_law", false)
		root.add_child(level)
		var area_name: String = {
			"empty":"Loading", "one":"Loading", "obstructed":"Timber",
			"fast":"Crossing", "slow":"Crossing", "unloaded":"Escape", "manual":"Loading"
		}[trial]
		var area := level.get_node(area_name) as Node2D
		var player := level.get_node("Player") as AbqarenoPlayer
		var start := 250.0
		if area_name == "Loading":
			start = 430.0
			area.get_node("Chock").position.x = 705.0
			if trial == "one":
				area.get_node("OreB").position = Vector2(488,-192)
		if trial == "unloaded":
			area.get_node("Plug").position = Vector2(1185,21)
		if trial == "slow":
			area.get_node("BrakeA").position = Vector2(908,-17)
			area.get_node("BrakeB").position = Vector2(942,-17)
		player.position = area.position + Vector2(start,-149)
		for i in 660:
			await physics_frame
			if i == 30:
				if trial == "manual":
					level.call("_restart_scene")
					break
				player.touch_right = true
			if area.get("failed") or area.get("solved"):
				break
		player.touch_right = false
		var rejected: bool = not area.get("solved") and (area.get("failed") or trial == "manual")
		var reason: String = area.get("result")
		for i in 150:
			await physics_frame
		var replacement := level.get_node(area_name)
		var restored: bool = not is_instance_valid(area) and not replacement.get("solved") and not replacement.get("failed")
		if area_name == "Loading":
			restored = restored and replacement.has_node("OreB") and replacement.has_node("Chock") and replacement.get_node("Cart").total_mass() == 8.0
		print("RESULT ",trial," rejected=",rejected," restored=",restored," ",reason)
		ok = ok and rejected and restored
		level.queue_free()
		await process_frame
	quit(0 if ok else 1)
