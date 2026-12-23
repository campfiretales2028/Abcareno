@tool
extends "res://scripts/crate.gd"

# Buoyant logs lashed to a narrow plank deck. The visible deck is the walking surface.
func _draw() -> void:
	var size := get_box_size()
	var half := size * 0.5
	var bark := Color("#5a3329")
	var cord := Color("#e3bd77")
	var count := maxi(2, roundi(size.y / 18.0))
	var h := size.y / count
	for i in count:
		var y := -half.y + (i + 0.5) * h
		var a := Vector2(-half.x + h * 0.5, y)
		var b := Vector2(half.x - h * 0.5, y)
		var fill := Color("#bc7036").darkened(i * 0.09)
		draw_line(a,b,bark,h)
		draw_line(a,b,fill,h-3)
		draw_line(a-Vector2(0,h*0.25),b-Vector2(0,h*0.25),Color("#eaa757"),2)
		for end in [a,b]:
			draw_circle(end,h*0.5,bark)
			draw_circle(end,h*0.39,Color("#e4ab66"))
			draw_arc(end,h*0.24,0.4,5.7,14,bark,1.3,true)
		for j in 5:
			var p := a.lerp(b,0.1 + 0.18*j)
			draw_line(p,p+Vector2(10+i,1),bark,1,true)
	for x in [-half.x+26,half.x-26]:
		draw_rect(Rect2(x-5,-half.y,10,size.y),bark)
		for j in 2:
			draw_line(Vector2(x-2+4*j,-half.y),Vector2(x-2+4*j,half.y),cord,3,true)
		for j in 4:
			draw_line(Vector2(x-5,-half.y+4+j*3),Vector2(x+5,-half.y+6+j*3),bark,1,true)
	draw_line(-half,Vector2(half.x,-half.y),Color("#ffda86"),3,true)
