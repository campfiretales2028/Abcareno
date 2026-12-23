extends SceneTree

func _initialize() -> void:
	var scene := preload("res://scenes/level_2.tscn").instantiate()
	var wall := scene.get_node("ReinforcedBarricade") as ReinforcedBarricade
	var ball := scene.get_node("SteelBall") as RigidBody2D
	var ok := true
	var limit := wall.required_momentum / ball.mass
	for velocity in [Vector2(0, 800), Vector2(limit - 1, 800), Vector2(-100, 0), Vector2(limit, 0)]:
		ball.linear_velocity = velocity
		wall._on_impact_entered(ball)
		print(velocity, " broken=", wall._broken)
		ok = ok and wall._broken == (velocity.x == limit)
	scene.free()
	quit(0 if ok else 1)
