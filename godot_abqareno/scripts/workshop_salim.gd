extends AnimatedSprite2D

# Frame 6 already includes a lifted leg and extra clearance below his boots.
const CHEER_SOLES := [292, 263, 205, 263, 292, 300]
const GRAVITY := AbqarenoPlayer.GRAVITY
@onready var ali: Node2D = $"../Player"
@onready var stance := scale
@onready var feet := position + Vector2.DOWN * 300 * scale.y
var clock := 0.0
var lean := 0.0
var reacting := 0.0
var watching := 0.0
var speaking := false
var stepped := false
var won := false
var jump_time := -1.0
var jump_length := 0.0
var jump_distance := 0.0
var origin_x := 0.0
var height := 0.0

func watch_wheel() -> void:
	watching = 1.15
	if not stepped:
		stepped = true
		_jump(0.38, 62.0)

func watch_drop() -> void:
	watching = 0.65

func react() -> void:
	reacting = 0.65

func celebrate() -> void:
	won = true
	flip_h = false
	play(&"cheer")
	_jump(0.375, 0.0)

func _jump(duration: float, distance: float) -> void:
	jump_time = 0.0
	jump_length = duration
	jump_distance = distance
	origin_x = feet.x

func _process(delta: float) -> void:
	clock += delta
	watching = maxf(0,watching-delta)
	reacting = maxf(0,reacting-delta)
	var goal := 0.022 * sin(clock * 2.0)
	var stretch := 1.0 + 0.016 * sin(clock * 3.1)
	if not won:
		if absf(ali.position.x - feet.x) > 38:
			flip_h = ali.position.x < feet.x and watching <= 0
		if speaking:
			play(&"talk")
			goal = 0.045 * sin(clock * 10)
		elif reacting > 0:
			play(&"surprise")
		elif watching > 0:
			play(&"watch")
			goal = 0.096
		else:
			play(&"idle")
		goal -= 0.15 * sin(PI * reacting / 0.65)
	if jump_time >= 0:
		jump_time += delta
		var t := clampf((jump_time - 0.125) / jump_length, 0, 1)
		feet.x = origin_x + jump_distance * t
		height = 0.5 * GRAVITY * jump_length * jump_length * t * (1.0 - t)
		if jump_time < 0.125:
			stretch -= 0.09 * sin(PI * jump_time / 0.125)
		elif t >= 1.0:
			var landing := (jump_time - 0.125 - jump_length) / 0.125
			stretch -= 0.09 * sin(PI * minf(1,landing))
			if landing >= 1:
				jump_time = -1
	lean = lerpf(lean,goal,1.0-exp(-delta*12))
	rotation = -lean if flip_h else lean
	scale = stance * Vector2(1.0/sqrt(stretch),stretch)
	var sole: float = CHEER_SOLES[frame] if won else 300.0
	position = feet - Vector2(0, height) - Vector2(0,sole*scale.y).rotated(rotation)
	queue_redraw()

func _draw() -> void:
	var width := 33.0 - height * 0.45
	draw_set_transform_matrix(transform.affine_inverse() * Transform2D(0.0,Vector2(width,5),0.0,feet))
	draw_circle(Vector2.ZERO,1.0,Color(0.09,0.05,0.03,0.28))
