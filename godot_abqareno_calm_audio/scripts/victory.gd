extends Node2D

# Play on the sprite only. The collision body stays at the exit.
var burst := 0.0
var sprite: AnimatedSprite2D
var rest: Vector2

func play(target: AnimatedSprite2D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sprite = target
	sprite.z_index = 6
	z_index = 7
	sprite.material = null
	sprite.rotation = 0
	sprite.scale = Vector2.ONE * 0.31
	sprite.flip_h = false
	sprite.pause()
	rest = Vector2(0,-9)
	# A portal can trigger a little before Ali lands.
	var feet := global_position + Vector2.DOWN * 27
	var ray := PhysicsRayQueryParameters2D.create(global_position,feet + Vector2.DOWN*200,1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		rest.y += hit.position.y - feet.y
	var tween := create_tween()
	tween.tween_method(_settle.bind(sprite.position),0.0,1.0,0.16)
	tween.tween_method(_hop.bind(54.0),0.0,1.0,0.61)
	tween.tween_interval(0.10)
	tween.tween_method(_hop.bind(32.0),0.0,1.0,0.46)
	await tween.finished
	sprite.position = rest
	sprite.animation = &"idle"
	sprite.rotation = 0
	var breathe := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breathe.tween_property(sprite,"position:y",rest.y+1.0,0.75)
	breathe.tween_property(sprite,"position:y",rest.y,0.75)

func _settle(t: float, start: Vector2) -> void:
	sprite.position = start.lerp(rest,t*t)
	sprite.animation = &"fall" if t < 0.65 else &"land"

func _hop(t: float, height: float) -> void:
	var arc := 4.0*t*(1.0-t)
	sprite.position = rest + Vector2.UP * height * arc
	sprite.rotation = -0.095 * sin(t*TAU)
	if t < 0.13:
		sprite.animation = &"jump_takeoff"
	elif t < 0.82:
		sprite.animation = &"jump_air"
	else:
		sprite.animation = &"land"
	burst = t
	queue_redraw()

func _draw() -> void:
	if burst <= 0 or burst >= 1:
		return
	for i in 11:
		var angle := -PI + PI*i/10.0
		var center := rest + Vector2(0,-35) + Vector2.from_angle(angle)*(28+burst*(54+i%3*12))
		var star := PackedVector2Array()
		for j in 8:
			var radius := (6.0 if j%2==0 else 2.1)*sin(PI*burst)
			star.append(center+Vector2.from_angle(j*PI/4+burst*2)*radius)
		draw_colored_polygon(star,Color("#ffcf52") if i%2 else Color("#fff7c3"))
