@tool
extends RigidBody2D

func _ready() -> void:
	# Keep editor placement relative to the cart, but let the solver own the
	# world transform at runtime. Only the axle joint should move this wheel.
	if not Engine.is_editor_hint():
		var initial_pose := global_transform
		top_level = true
		global_transform = initial_pose

func _draw() -> void:
	var radius := ($CollisionShape2D.shape as CircleShape2D).radius
	var ink := Color("#322638")
	draw_circle(Vector2.ZERO, radius, ink)
	draw_circle(Vector2.ZERO, radius - 2, Color("#a99480"))
	draw_circle(Vector2.ZERO, radius - 3.5, Color("#65515a"))
	for j in 3:
		var spoke := Vector2.from_angle(j * PI / 3) * (radius - 2)
		draw_line(-spoke, spoke, ink, 2.6, true)
	draw_circle(Vector2.ZERO, 3.6, ink)
	draw_circle(Vector2.ZERO, 2.4, Color("#eeb264"))
