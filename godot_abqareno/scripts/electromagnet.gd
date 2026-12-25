extends Node2D

const LIVE := Color("#69ffec")
const GOLD := Color("#ffcf70")
@onready var rails := $"../LiftRails"
@onready var upper_stop: float = rails.position.y - rails.SHOE_Y
@onready var lower_stop: float = upper_stop + rails.TRAVEL
const ANSWER := preload("res://assets/conductors/voice/salim_ok.wav")
enum Phase { ASK, WAIT, CROSS, TALK, LEVER, EXTEND, FOLLOW, EXIT }

@onready var ali: AbqarenoPlayer = $"../Player"
@onready var salim = $"../Salim"
@onready var pad: Polygon2D = $"../Pad"
@onready var lever: Polygon2D = $"../Lever"
@onready var box: AnimatableBody2D = $"../IronBox"
@onready var deck: Sprite2D = $"../Bridge/Deck"
@onready var bridge_shape: CollisionShape2D = $"../Bridge/CollisionShape2D"
@onready var mentor: FlashbackMentor = $"../FlashbackMentor"
@onready var portal: Area2D = $"../ExitPortal"
@onready var spawn := ali.position
var sfx: SfxManager
var phase := Phase.ASK
var selected := false
var powered := false
var extension := 0.0
var _clock := 0.0
var _speed := 0.0
var _taps := {}
var _queued_pull := false

func _ready() -> void:
	z_index = 3
	get_parent().ready.connect(func(): get_parent()._progress_bar.hide(), CONNECT_ONE_SHOT)

func _hint(line: String) -> void:
	get_parent()._hint_label.text = line

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		if _taps.has(event.index) and event.position.distance_to(_taps[event.index]) > 18:
			_taps.erase(event.index)
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_taps[event.index] = event.position
		else:
			var start: Vector2 = _taps.get(event.index, Vector2.INF)
			_taps.erase(event.index)
			if not event.canceled and start.distance_to(event.position) <= 18:
				_tap(get_canvas_transform().affine_inverse() * event.position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_tap(lever.position if phase >= Phase.CROSS else (pad.position if selected else salim.position))

func _tap(point: Vector2) -> void:
	if phase == Phase.ASK:
		if selected and Rect2(pad.position - Vector2(85,46), Vector2(170,92)).has_point(point):
			selected = false
			phase = Phase.WAIT
			mentor.dismiss()
			salim.command(pad.position.x)
			sfx.play_voice(ANSWER)
			_hint("استنى الصندوق يطلع، وبعدين اقفز عليه من طرف الحفرة.")
		elif Rect2(salim.position - Vector2(50,72), Vector2(100,144)).has_point(point):
			selected = not selected
			salim.listening = selected
			mentor.dismiss()
			sfx.play("climb_grab", -14)
			_hint("المس المفتاح الأرضي." if selected else get_parent().level_hint)
	elif phase in [Phase.TALK, Phase.LEVER] and point.distance_to(lever.position + Vector2.UP*35) < 91:
		if not _near_lever():
			_hint("قرّب من الذراع والمسها.")
		elif phase == Phase.TALK:
			_queued_pull = true
		else:
			_extend()

func _near_lever() -> bool:
	return ali.is_on_floor() and ali.position.x >= 880 and absf(ali.position.x - lever.position.x) <= 118

func _conversation() -> void:
	phase = Phase.TALK
	salim.speaking = true
	_hint("سليم • أيوه حلو، وإنت عديت… أنا بقى هعيش هنا؟!")
	await get_tree().create_timer(2.6).timeout
	salim.speaking = false
	_hint("علي • اصبر يا عم، بدورلك على طريقة تعدي بيها.")
	await get_tree().create_timer(2.5).timeout
	mentor.replay_current()
	phase = Phase.LEVER
	_hint("قرّب من الذراع والمسها علشان تنزّل الجسر.")
	if _queued_pull and _near_lever():
		_extend()

func _extend() -> void:
	phase = Phase.EXTEND
	deck.visible = true
	sfx.play("switch_lock", -7)
	_hint("الجسر بينزل… استنى سليم يعدّي.")

func _physics_process(delta: float) -> void:
	_clock += delta
	if ali.position.y > 550:
		ali.position = spawn
		ali.velocity = Vector2.ZERO
		sfx.play("dull_thud", -13)
	_update_magnet(delta)
	match phase:
		Phase.WAIT:
			if salim.feet.x == pad.position.x and is_equal_approx(box.position.y, upper_stop):
				phase = Phase.CROSS
				_hint("المصدّات وقّفت الصندوق. اقفز عليه ومنه للناحية التانية.")
		Phase.CROSS:
			if ali.position.x >= 880 and ali.is_on_floor():
				_conversation()
		Phase.EXTEND:
			extension = move_toward(extension, 1.0, delta / 1.35)
			deck.scale.x = extension * bridge_shape.shape.size.x / deck.region_rect.size.x
			sfx.set_loop_target("gate_grind", 0.55)
			if extension == 1:
				bridge_shape.disabled = false
				sfx.play("iron_hit", -10)
				phase = Phase.FOLLOW
				salim.command(1075)
				_hint("سليم ساب المفتاح، فالتيار انقطع والصندوق نزل.")
		Phase.FOLLOW:
			if salim.feet.x == salim.target:
				phase = Phase.EXIT
				salim.celebrate()
				portal.monitoring = true
				_hint("سليم وصل! روح للباب يا علي.")
	queue_redraw()

func _update_magnet(delta: float) -> void:
	var held: bool = absf(salim.feet.x - pad.position.x) < 63
	var down: bool = held or (ali.is_on_floor() and absf(ali.position.x - pad.position.x) < 63)
	if powered != down:
		powered = down
		pad.position.y = 481 if down else 475
		sfx.play("switch_lock", -10, 1.1 if down else 0.85)
	if powered:
		sfx.set_loop_target("series_coil", 0.65)
		if box.position.y > upper_stop:
			var lift: float = (lower_stop - box.position.y) / rails.TRAVEL
			_speed -= (240.0 + 480.0 * lift) * delta
	elif box.position.y < lower_stop:
		_speed += 980 * delta
	var next := box.position.y + _speed * delta
	box.position.y = clampf(next, upper_stop, lower_stop)
	if next <= upper_stop or next >= lower_stop:
		if absf(_speed) > 60:
			sfx.play("iron_hit", -9)
		_speed = 0

func _lamp(p: Vector2, color: Color, radius: float) -> void:
	for i in range(4, 0, -1):
		draw_circle(p, i * radius, Color(color, 0.09))
	draw_circle(p, radius, color)
	draw_circle(p + Vector2(-2,-2), radius*0.45, Color.WHITE)

func _draw() -> void:
	for side in [-1,1]:
		var shoe := box.position + Vector2(side * 120, rails.SHOE_Y + 8)
		draw_rect(Rect2(shoe - Vector2(15,8), Vector2(30,16)), Color("#35242a"))
		draw_rect(Rect2(shoe - Vector2(14,6), Vector2(28,12)), Color("#b27b44"))
		draw_circle(shoe, 5, GOLD)
		draw_circle(shoe, 3, Color("#52382e"))
	var pivot := lever.position + Vector2(0,-19)
	var end := pivot + Vector2(0,-80).rotated(0.52 - smoothstep(0,0.35,extension))
	draw_line(pivot, end, Color("#48261b"), 15, true)
	draw_line(pivot, end, GOLD, 9, true)
	draw_line(pivot, end, Color("#c8792c"), 4, true)
	draw_circle(pivot, 10, GOLD)
	draw_circle(pivot, 7, Color("#86431a"))
	draw_circle(end, 18, Color("#4e1514"))
	draw_circle(end, 15, Color("#c12218"))
	draw_circle(end + Vector2(-5,-6), 5, Color("#ffdda4"))
	if phase == Phase.EXIT:
		_lamp(Vector2(1189,122), Color("#a4ff51"), 11)
	if powered:
		_lamp(Vector2(641,176), LIVE, 7)
		_lamp(pad.position + Vector2(0,10), LIVE, 5)
		for side in [-1,1]:
			var from := Vector2(640+70*side,214)
			var to := Vector2(640+104*side,box.position.y)
			draw_line(from, to, Color(LIVE,0.14), 8, true)
			draw_line(from, to, Color(LIVE,0.8), 1.6, true)
			for j in 6:
				draw_circle(to.lerp(from, fmod(_clock*0.65+j/6.0,1)), 2, LIVE)
			_lamp(to,LIVE,4)
	if phase in [Phase.ASK, Phase.LEVER]:
		var target := end + Vector2.UP*32
		if phase == Phase.ASK:
			target = pad.position + Vector2.UP*39 if selected else salim.position + Vector2.UP*81
		target.y += 5*sin(4*_clock)
		draw_colored_polygon(PackedVector2Array([target+Vector2(-13,-14),target+Vector2(13,-14),target]), LIVE if selected else GOLD)


