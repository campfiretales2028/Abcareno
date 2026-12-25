extends AnimatedSprite2D

# The workshop expressions use 380 x 600 cells. The side-view gait has its
# own baseline and stride, so switching sheets keeps the boots planted.
const WALK_SHEET := preload("res://assets/conductors/salim_walk.png")
const STEP := 48.0
const SPEED := 216.0
const ACCEL := 1150.0
const BOOT_Y := [424, 425, 426, 427, 425, 425, 425, 425]
@onready var feet := position + Vector2.DOWN * 300 * scale.y
@onready var stance := scale
@onready var ali: CharacterBody2D = $"../Player"
@onready var target: float = feet.x
var sfx: SfxManager
var speaking := false
var listening := false
var won := false
var speed := 0.0
var move_speed := SPEED
var distance := 0.0
var clock := 0.0
var settle := 0.0
var attention := 0.0

func _ready() -> void:
	sprite_frames = sprite_frames.duplicate()
	sprite_frames.add_animation(&"stride")
	for i in 8:
		var cell := AtlasTexture.new()
		cell.atlas = WALK_SHEET
		cell.region = Rect2(roundf((i % 4 + 0.5) * 443.5) - 160, 444 if i >= 4 else 0, 320, 440)
		sprite_frames.add_frame(&"stride", cell)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func command(x: float) -> void:
	target = x
	move_speed = SPEED
	listening = false
	speaking = false
	attention = 0.14

func run_to(x: float) -> void:
	target = x
	move_speed = 340.0
	listening = false
	speaking = false
	attention = 0.0

func celebrate() -> void:
	won = true
	clock = 0
	speaking = false
	listening = false

func _physics_process(delta: float) -> void:
	clock += delta
	attention = maxf(0, attention - delta)
	settle = maxf(0, settle - delta)
	var gap := target - feet.x
	if absf(gap) > 0.01 and attention <= 0:
		var desired := signf(gap) * minf(move_speed, sqrt(2.0 * ACCEL * absf(gap)))
		speed = move_toward(speed, desired, ACCEL * delta)
		var before := feet.x
		feet.x = move_toward(feet.x, target, absf(speed) * delta) if speed * gap >= 0 else feet.x + speed * delta
		var last_step := floori(distance / STEP)
		distance += absf(feet.x - before)
		if floori(distance / STEP) != last_step:
			sfx.play("step", -13, 0.91)
		if feet.x == target:
			settle = 0.23
			speed = 0
		else:
			_stride()
			return
	_stand()

func _stride() -> void:
	flip_h = speed < 0
	animation = &"stride"
	pause()
	frame = floori(distance * 4.0 / STEP) % 8
	var bob := 2.4 * pow(sin(PI * distance / STEP), 2)
	scale = Vector2(0.267, 0.262)
	rotation = signf(speed) * 0.035
	position = feet - Vector2(0, (BOOT_Y[frame] - 220) * scale.y + bob).rotated(rotation)
	queue_redraw()

func _stand() -> void:
	var stretch := 1.0 + 0.012 * sin(clock * 3.2) - 0.07 * sin(PI * settle / 0.23)
	var lean := 0.018 * sin(clock * 2.4)
	if absf(ali.position.x - feet.x) > 32:
		flip_h = ali.position.x < feet.x
	if attention > 0:
		flip_h = target < feet.x
		play(&"surprise")
		lean = -0.08
	elif speaking:
		play(&"talk")
		lean = 0.046 * sin(clock * 11)
	elif won:
		# Celebrate without jumping off the pressure switch.
		animation = &"cheer"
		pause()
		frame = 5
		stretch += 0.045 * sin(13 * clock) * exp(-clock)
		lean = 0.04 * sin(5 * clock)
	elif listening:
		play(&"watch")
		lean = 0.07 + 0.024 * sin(clock * 7)
	elif settle > 0:
		play(&"surprise")
	else:
		play(&"idle")
	scale = stance * Vector2(1.0 / sqrt(stretch), stretch)
	rotation = -lean if flip_h else lean
	position = feet - Vector2(0, 300.0 * scale.y).rotated(rotation)
	queue_redraw()

func _draw() -> void:
	draw_set_transform_matrix(transform.affine_inverse() * Transform2D(0, Vector2(31, 5), 0, feet))
	draw_circle(Vector2.ZERO, 1, Color(0.09, 0.05, 0.03, 0.34))
