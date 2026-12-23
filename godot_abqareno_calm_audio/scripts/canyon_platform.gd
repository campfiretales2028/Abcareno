@tool
extends StaticBody2D

@export var is_stone_wall := false

func _ready() -> void:
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if Engine.is_editor_hint() and shape:
		shape.changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if not shape:
		return
	var size := shape.size
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	draw_set_transform(-size * 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#583137"))
	# Stagger the fissures in each sediment layer.
	var y := 0.0
	while y < size.y:
		var h := minf(size.y - y, rng.randf_range(16, 43))
		var x := 0.0
		while x < size.x:
			var w := minf(size.x - x, rng.randf_range(65, 185))
			var rock := Color("#b66744").lerp(Color("#60333a"), clampf(y / size.y * 0.75 + rng.randf_range(-0.15, 0.24), 0, 1))
			var cut := minf(w * 0.22, h * rng.randf_range(0.08, 0.32))
			draw_set_transform(Vector2(x,y) - size * 0.5)
			draw_colored_polygon(PackedVector2Array([Vector2(0,cut),Vector2(cut,0),Vector2(w,0),Vector2(w-cut*0.4,h*0.8),Vector2(w-cut,h),Vector2(0,h)]), rock)
			draw_colored_polygon(PackedVector2Array([Vector2(0,cut),Vector2(cut,0),Vector2(w,0),Vector2(w*0.65,cut*0.5)]),rock.lightened(0.23))
			for i in 24:
				var p := Vector2(rng.randf()*w*0.7,rng.randf()*h)
				draw_line(p,p+Vector2(w*rng.randf_range(0.02,0.22),-0.6), Color(0.98,0.7,0.45,0.09),1.3)
			x += w
		y += h
	if is_stone_wall:
		return
	draw_set_transform(-size * 0.5)
	draw_rect(Rect2(0,0,size.x,10),Color("#83522d"))
	draw_rect(Rect2(0,0,size.x,5),Color("#ebbb59"))
	for i in int(size.x * 1.6):
		var x := rng.randf()*size.x
		var shade := Color("#806324").lerp(Color("#ffda73"),rng.randf())
		draw_line(Vector2(x,rng.randf_range(3,9)),Vector2(x+rng.randf_range(-3,4),rng.randf_range(-1,3)),Color(shade,0.55),2.4)
		if rng.randf()<0.06:
			for blade in 5:
				draw_line(Vector2(x,2),Vector2(x+rng.randf_range(-6,7),-rng.randf_range(2,9)),shade,1.1,true)
