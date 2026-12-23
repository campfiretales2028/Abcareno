extends Node2D
## Realistic baking-soda volcano (from real experiment videos):
## dark cone, crater cup, white foam rises, turns pink-orange, overflows
## down the sides in streaks, then subsides. Loop with pause.
var _foam: Array[Polygon2D] = []
var _t := 0.0

func _ready() -> void:
	var cone := Polygon2D.new()
	cone.polygon = PackedVector2Array([Vector2(-190,0),Vector2(-55,-230),Vector2(55,-230),Vector2(190,0)])
	cone.color = Color(0.23,0.18,0.16)
	add_child(cone)
	var streak := Polygon2D.new()
	streak.polygon = PackedVector2Array([Vector2(-20,-228),Vector2(8,-228),Vector2(38,-60),Vector2(12,-40)])
	streak.color = Color(0.75,0.25,0.12,0.85)
	add_child(streak)
	var crater := Polygon2D.new()
	crater.polygon = PackedVector2Array([Vector2(-58,-238),Vector2(58,-238),Vector2(44,-214),Vector2(-44,-214)])
	crater.color = Color(0.12,0.1,0.1)
	add_child(crater)
	for i in 26:
		var b := Polygon2D.new()
		var pts := PackedVector2Array()
		for j in 12:
			pts.append(Vector2.from_angle(j*TAU/12) * randf_range(10.0,26.0))
		b.polygon = pts
		b.color = Color(1,0.97,0.92,0.95)
		b.position = Vector2(randf_range(-40,40), -235)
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
			-235.0 - cycle * 130.0 * erupt + cycle * cycle * 190.0 * erupt)
		b.scale = Vector2.ONE * (0.4 + erupt * (0.6 + cycle))
		b.color = Color(1.0, lerpf(0.97, 0.55, cycle * erupt), lerpf(0.92, 0.35, cycle * erupt), 0.95)
		b.visible = erupt > 0.05
