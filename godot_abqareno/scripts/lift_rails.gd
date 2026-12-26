@tool
extends Node2D

# Origin is the underside of each fixed stop. The shoes ride on the box sides.
const SHOE_Y := 17.0
const TRAVEL := 192.0
const BRASS := Color("#e19c40")
const EDGE := Color("#422923")

func _draw() -> void:
	for side in [-1,1]:
		draw_set_transform(Vector2(side*123,0),0,Vector2(side,1))
		draw_rect(Rect2(-9,-15,18,TRAVEL+275), EDGE)
		draw_rect(Rect2(-7,-15,14,TRAVEL+275), Color("#746052"))
		draw_rect(Rect2(-5,-15,3,TRAVEL+275), Color("#edcc89"))
		draw_rect(Rect2(-2,-15,6,TRAVEL+275), Color("#302c32"))
		for y in [-21, TRAVEL+16]:
			draw_rect(Rect2(-16,y,32,21), EDGE)
			draw_rect(Rect2(-14,y+2,28,16), BRASS)
			draw_rect(Rect2(-14,y+3,28,2), Color("#ffe199"))
			for x in [-9,0,9]:
				draw_line(Vector2(x-3,y+16),Vector2(x+3,y+6),EDGE,4,true)
		draw_rect(Rect2(-6,-33,12,13), EDGE)
		draw_circle(Vector2(0,-31),9,EDGE)
		draw_circle(Vector2(0,-31),6,BRASS)
		draw_circle(Vector2(0,-31),3,EDGE)

