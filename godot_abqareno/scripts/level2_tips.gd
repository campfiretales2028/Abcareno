extends Node2D

## Live step-by-step contextual tips & diegetic target marker for Level 2's
## opening Momentum puzzle (Starter Ramp -> ReinforcedBarricade).
## Guides players through:
##   1) Jump over the heavy boulder and push the upper block down to the barricade
##   2) Return behind the boulder and push it down the ramp
##   3) If the boulder rolled down too early and stopped, prompt Retry with exact reason

@onready var _main: Node = get_parent()
@onready var _player: Node2D = $"../Player"
@onready var _boulder: RigidBody2D = $"../SteelBall"
@onready var _upper_chock: RigidBody2D = $"../WoodenChock2"
@onready var _wall: Node = $"../ReinforcedBarricade"

var _state: int = -1
var _time: float = 0.0
var _stalled_time: float = 0.0
var _marker_pos: Vector2 = Vector2.ZERO
var _marker_visible: bool = false
var _marker_step: String = "1"
var _redraw_accum: float = 0.0


func _ready() -> void:
	z_index = 14


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _wall == null or not is_instance_valid(_wall):
		set_process(false)
		return
	_time += delta

	var broken: bool = bool(_wall.get("_broken"))
	if broken:
		if _state != 3:
			_state = 3
			_marker_visible = false
			_set_hint(
				"برافو! الزخم كسّر الحاجز — كمّل يمين للمحجر!",
				"Nice! Momentum smashed the barricade — head right into the quarry!"
			)
			queue_redraw()
		set_process(false)
		return

	var chock_down: bool = _upper_chock != null and is_instance_valid(_upper_chock) and _upper_chock.global_position.x >= 780.0
	var boulder_top: bool = _boulder != null and is_instance_valid(_boulder) and _boulder.global_position.x < 460.0
	var boulder_stalled := false
	if _boulder != null and is_instance_valid(_boulder) and _boulder.global_position.x >= 520.0:
		if _boulder.linear_velocity.length() < 18.0:
			_stalled_time += delta
		else:
			_stalled_time = 0.0
		boulder_stalled = _stalled_time >= 1.2
	else:
		_stalled_time = 0.0

	var next_state := 0
	if boulder_stalled:
		next_state = 2
	elif chock_down and boulder_top:
		next_state = 1
	else:
		next_state = 0

	if next_state != _state:
		_state = next_state
		match _state:
			0:
				_set_hint(
					"١) نُط فوق الصخرة التقيلة الأول، وزُق الصندوق اللي قدّامها لحد تحت جنب الحاجز!",
					"1) Jump OVER the boulder first, then push the upper block all the way down to the barricade!"
				)
			1:
				_set_hint(
					"٢) ممتاز! دلوقتي ارجع فوق ورا الصخرة التقيلة وزُقّها لتحت عشان تكسّر الحاجز!",
					"2) Great! Now go back UP behind the heavy boulder and push it down the ramp!"
				)
			2:
				_set_hint(
					"الصخرة فقدت سرعتها! اضغط «إعادة»، ونُط فوق الصخرة وزُق الصندوق اللي قدّامها لتحت الأول.",
					"The boulder lost speed! Tap Retry, jump OVER the boulder first, and push the upper block down first."
				)

	# Update diegetic bouncing pointer above the current target object
	if _state == 0 and _upper_chock != null and is_instance_valid(_upper_chock):
		_marker_pos = _upper_chock.global_position + Vector2(0.0, -52.0)
		_marker_step = "1"
		_marker_visible = true
	elif _state == 1 and _boulder != null and is_instance_valid(_boulder):
		_marker_pos = _boulder.global_position + Vector2(0.0, -64.0)
		_marker_step = "2"
		_marker_visible = true
	else:
		_marker_visible = false

	_redraw_accum += delta
	if _redraw_accum >= 0.04:
		_redraw_accum = 0.0
		queue_redraw()


func _set_hint(ar_text: String, en_text: String) -> void:
	if _main == null or not is_instance_valid(_main):
		return
	var lbl = _main.get("_hint_label")
	if lbl is Label:
		lbl.text = LocaleManager.tr_pair(ar_text, en_text)


func _draw() -> void:
	if not _marker_visible:
		return
	var bob := sin(_time * 4.5) * 6.0
	var p := to_local(_marker_pos) + Vector2(0.0, bob)
	var gold := Color("#ffd277")
	var ink := Color("#162342")
	# Downward pointer triangle + numbered badge
	var tri := PackedVector2Array([
		p + Vector2(-9.0, 12.0),
		p + Vector2(9.0, 12.0),
		p + Vector2(0.0, 24.0),
	])
	draw_colored_polygon(tri, gold)
	draw_circle(p, 13.0, ink)
	draw_arc(p, 13.0, 0.0, TAU, 20, gold, 2.2, false)
	var font := ThemeDB.fallback_font
	draw_string(font, p + Vector2(-10.0, 5.0), _marker_step, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 15, gold)
