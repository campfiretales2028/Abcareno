extends TextureRect

# Page coordinates use the native 1254 px illustration. The binding stays fixed.
var period := 4.8
const TURN_START := 1.25
const TURN_TIME := 2.0
# Center the softer, slower rustle on the fastest part of the turn.
const RUSTLE_AT := TURN_START + TURN_TIME * 0.5 - 0.45
const SPINE := Vector2(639, 875)
const PAGE_SOUNDS := [
	preload("res://assets/sfx/page_turn_1.wav"),
	preload("res://assets/sfx/page_turn_2.wav"),
]
var elapsed := 0.0
var _turning := false
var _page_sound := AudioStreamPlayer.new()

func _init() -> void:
	_page_sound.stream = PAGE_SOUNDS[0]
	_page_sound.bus = &"Foley"
	_page_sound.volume_db = -26.0
	add_child(_page_sound)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture = preload("res://assets/sprites/kid/tree_reading.png")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if elapsed < RUSTLE_AT and elapsed + delta >= RUSTLE_AT:
		_page_sound.stream = PAGE_SOUNDS.pick_random()
		_page_sound.pitch_scale = randf_range(0.80, 0.86)
		_page_sound.play()
	elapsed += delta
	if elapsed >= period:
		elapsed = 0.0
		period = randf_range(4.4, 6.8)
	pivot_offset = size * Vector2(0.5, 1)
	scale.y = 1.0 + sin(elapsed * TAU / period) * 0.006
	var progress := (elapsed - TURN_START) / TURN_TIME
	var active := progress > 0.0 and progress < 1.0
	if active or _turning:
		_turning = active
		queue_redraw()

# u runs from spine to outer edge, v from the far edge toward Ali's hands.
func _point(u: float, v: float, t: float) -> Vector2:
	var angle := PI * t + 0.45 * sin(PI * t) * (u - 0.45)
	var side := -cos(angle)
	var width := 273.0 + 49.0 * v
	var curl := sin(angle) * u
	var rise := 88.0 * sqrt(u) + (221.0 - 95.0 * v) * curl
	return SPINE + Vector2(7.0*v + side * width * u - (v - 0.5) * 114.0 * curl * cos(PI * t), 40.0*v + 18.0*v*u - rise)

func _draw() -> void:
	var progress := (elapsed - TURN_START) / TURN_TIME
	if progress <= 0 or progress >= 1:
		return
	var t := smoothstep(0.0, 1.0, progress)
	draw_set_transform(Vector2.ZERO, 0.0, size / texture.get_size())
	var edge := PackedVector2Array()
	var outline := PackedVector2Array()
	for i in 25:
		var u := float(i) / 24
		edge.append(_point(u, 0, t))
		outline.append(_point(1.0-u, 1, t))
	edge.append_array(outline)
	var sheet := Color("#fff1c7").lerp(Color("#d6a969"), t)
	# Draw adjacent strips, since the curved edge folds back across itself mid-turn.
	for i in 24:
		var strip := PackedVector2Array([edge[i], edge[i+1], edge[48-i], edge[49-i]])
		draw_primitive(strip, PackedColorArray([sheet]), PackedVector2Array())
	edge.append(edge[0])
	draw_polyline(edge, Color("#bd874b"), 4.0, false)
	for row in [0.23, 0.48, 0.72]:
		var ink := PackedVector2Array()
		for j in range(2, 16):
			ink.append(_point(j / 17.0, row, t))
		draw_polyline(ink, Color("#975d365e"), 3, false)
