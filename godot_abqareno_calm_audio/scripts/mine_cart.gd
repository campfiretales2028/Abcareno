@tool
extends RigidBody2D

const CRATE := preload("res://assets/crate_wood.png")
var cargo := 0
@onready var rear: RigidBody2D = $RearWheel
@onready var front: RigidBody2D = $FrontWheel

func total_mass() -> float:
	return mass + rear.mass + front.mass

func momentum() -> Vector2:
	return mass * linear_velocity + rear.mass * rear.linear_velocity + front.mass * front.linear_velocity

func load_crate(box: RigidBody2D) -> void:
	# Cargo joins the chassis. The pins transmit the impulse to the wheels.
	var total := mass + box.mass
	if not freeze:
		linear_velocity.x = (mass * linear_velocity.x + box.mass * box.linear_velocity.x) / total
	mass = total
	cargo += 1
	box.queue_free()
	queue_redraw()

func _draw() -> void:
	var ink := Color("#322638")
	for i in cargo:
		draw_texture_rect(CRATE, Rect2(-33 + i * 33, -35, 32, 32), false)
	var bin := PackedVector2Array([Vector2(-40,-21), Vector2(40,-21), Vector2(31,7), Vector2(-31,7)])
	draw_colored_polygon(bin, Color("#924829"))
	bin.append(bin[0])
	draw_polyline(bin, ink, 3, true)
	for y in [-18,-10,-2]:
		draw_line(Vector2(-33,y),Vector2(33,y),Color("#d98d45"),2)
	for side in [-1,1]:
		draw_line(Vector2(32 * side,-21),Vector2(24 * side,6),ink,6)
		for y in [-16,2]:
			draw_circle(Vector2((27-y*0.25)*side,y),1.6,Color("#ffca86"))
	draw_rect(Rect2(-42,-24,84,6),ink)
	draw_line(Vector2(-40,-23),Vector2(40,-23),Color("#ae9e89"),2)
