@tool
extends Node2D

# Origin sits on the ridge. The sign is scenery and has no collision.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.22))
	draw_circle(Vector2.ZERO, 23, Color("#30231e70"))
	draw_set_transform(Vector2.ZERO, 0.04)
	draw_line(Vector2(0, 2), Vector2(0, -105), Color("#402922"), 15, true)
	draw_line(Vector2(-1, 0), Vector2(-1, -105), Color("#97552c"), 10, true)
	draw_line(Vector2(-5, -6), Vector2(-5, -102), Color("#e6aa5e"), 2, true)
	draw_line(Vector2(1, -14), Vector2(2, -39), Color("#653527"), 2, true)
	for y in [-56, -52, -48]:
		draw_line(Vector2(-8, y), Vector2(8, y + 2), Color("#edba72"), 3, true)

	draw_set_transform(Vector2(3, -86), -0.08)
	var board := PackedVector2Array([Vector2(-44,-23),Vector2(22,-23),Vector2(49,0),Vector2(22,23),Vector2(-44,23),Vector2(-39,2),Vector2(-44,-23)])
	draw_polyline(board, Color("#39231c"), 9, true)
	draw_colored_polygon(board.slice(0,6), Color("#10605b"))
	draw_polyline(board, Color("#ffc86a"), 4, true)
	draw_polyline(PackedVector2Array([Vector2(-40,-19),Vector2(21,-19),Vector2(42,0)]), Color("#ffebaf"), 1.6, true)
	var arrow := PackedVector2Array([Vector2(-23,-5),Vector2(6,-5),Vector2(6,-15),Vector2(29,0),Vector2(6,15),Vector2(6,5),Vector2(-23,5)])
	draw_colored_polygon(arrow, Color("#fff1a4"))
	draw_circle(Vector2(-31, 0), 3, Color("#35261c"))
	draw_circle(Vector2(-31, -1), 2, Color("#ffcf77"))
