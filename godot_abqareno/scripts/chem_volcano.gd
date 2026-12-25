extends Node2D
## Realistic baking-soda volcano (from real experiment videos):
## dark cone, crater cup, white foam rises, turns pink-orange, overflows
## down the sides in streaks, then subsides. Loop with pause.
var _foam: Array[Polygon2D] = []
var _t := 0.0

func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/volcano.png")
	sprite.scale = Vector2.ONE * 0.62
	sprite.position = Vector2(0, -150)
	add_child(sprite)
	for i in 26:
		var b := Polygon2D.new()
		var pts := PackedVector2Array()
		for j in 12:
			pts.append(Vector2.from_angle(j*TAU/12) * randf_range(5.0,13.0))
		b.polygon = pts
		b.color = Color(1,0.97,0.92,0.95)
		b.position = Vector2(randf_range(-40,40), -285)
		b.set_meta("seed", randf())
		add_child(b)
		_foam.append(b)

func _process(delta: float) -> void:
	_t = fmod(_t + delta, 7.0)
	var erupt := clampf(_t / 1.6, 0.0, 1.0) * clampf((7.0 - _t) / 2.0, 0.0, 1.0)
	for b in _foam:
		var s: float = b.get_meta("seed")
		var cycle := fmod(_t * (0.5 + s * 0.5) + s * 3.0, 1.0)
		b.position = Vector2(lerpf(-35.0, 35.0, s) + sin(_t * 3.0 + s * 20.0) * 8.0,
			-285.0 - cycle * 130.0 * erupt + cycle * cycle * 190.0 * erupt)
		b.scale = Vector2.ONE * (0.3 + erupt * (0.4 + cycle * 0.6))
		b.color = Color(1.0, lerpf(0.97, 0.55, cycle * erupt), lerpf(0.92, 0.35, cycle * erupt), 0.95)
		b.visible = erupt > 0.05
