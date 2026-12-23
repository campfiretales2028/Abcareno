@tool
class_name PhysicsSeesaw
extends Node2D

@export var plank_size: Vector2 = Vector2(360, 26):
	set(value):
		plank_size = value
		queue_redraw()
@export var initial_angle: float = 0.24:
	set(value):
		initial_angle = value
		queue_redraw()
@export var trunk_mass: float = 3.6
@export var root_com_offset_x: float = 36.0:
	set(value):
		root_com_offset_x = value
		queue_redraw()
@export var rock_radius: float = 46.0:
	set(value):
		rock_radius = value
		queue_redraw()

var sfx: SfxManager = null
var plank: RigidBody2D
var _creak_cooldown: float = 0.0
var _was_at_limit: bool = true
var _tex_boulder: Texture2D = null


func _ready() -> void:
	if ResourceLoader.exists("res://assets/boulder.png"):
		_tex_boulder = load("res://assets/boulder.png") as Texture2D
	if Engine.is_editor_hint():
		queue_redraw()
		return

	# Pivot anchor (layer 0 so it never blocks the trunk)
	var anchor := StaticBody2D.new()
	anchor.collision_layer = 0
	anchor.collision_mask = 0
	add_child(anchor)

	# Big mossy fulcrum boulder underneath pivot (solid for player/crates, exempt from trunk)
	var rock_body := StaticBody2D.new()
	rock_body.position = Vector2(0.0, rock_radius * 0.74)
	rock_body.collision_layer = 1
	rock_body.collision_mask = 0
	var r_mat := PhysicsMaterial.new()
	r_mat.friction = 0.80
	rock_body.physics_material_override = r_mat
	var r_shape := CircleShape2D.new()
	r_shape.radius = rock_radius * 0.86
	var r_col := CollisionShape2D.new()
	r_col.shape = r_shape
	rock_body.add_child(r_col)
	add_child(rock_body)

	# Fallen Oak Tree Trunk using Godot's native CENTER_OF_MASS_MODE_CUSTOM
	# (Thicker root end on the right shifts center of mass naturally to +root_com_offset_x!)
	plank = RigidBody2D.new()
	plank.collision_layer = 1
	plank.collision_mask = 1 | 2 | 4
	plank.mass = trunk_mass
	plank.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	plank.center_of_mass = Vector2(root_com_offset_x, 0.0)
	plank.angular_damp = 1.15
	plank.rotation = initial_angle

	var mat := PhysicsMaterial.new()
	mat.friction = 0.84
	mat.bounce = 0.02
	plank.physics_material_override = mat

	var shape := RectangleShape2D.new()
	shape.size = plank_size
	var col := CollisionShape2D.new()
	col.shape = shape
	plank.add_child(col)
	add_child(plank)

	# Prevent trunk from jamming on its own fulcrum rock collider
	plank.add_collision_exception_with(rock_body)

	var joint := PinJoint2D.new()
	joint.node_a = anchor.get_path()
	joint.node_b = plank.get_path()
	joint.angular_limit_enabled = true
	joint.angular_limit_lower = -0.26
	joint.angular_limit_upper = 0.24
	add_child(joint)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or plank == null:
		return

	_creak_cooldown = maxf(0.0, _creak_cooldown - delta)
	var ang_spd := absf(plank.angular_velocity)
	if ang_spd > 0.22 and _creak_cooldown <= 0.0 and sfx:
		_creak_cooldown = 0.24
		sfx.play("creak", -10.0, randf_range(0.88, 1.04))

	var at_limit := plank.rotation <= -0.245 or plank.rotation >= 0.225
	if at_limit and not _was_at_limit and ang_spd > 0.14 and sfx:
		sfx.play("lever_clunk", -6.0, randf_range(0.92, 1.04))
	_was_at_limit = at_limit

	queue_redraw()


func _draw() -> void:
	if _tex_boulder == null and ResourceLoader.exists("res://assets/boulder.png"):
		_tex_boulder = load("res://assets/boulder.png") as Texture2D

	# 1. Big Mossy Fulcrum Boulder seated in the grass underneath the trunk
	var rock_center := Vector2(0.0, rock_radius * 0.74)
	draw_set_transform(rock_center + Vector2(0.0, rock_radius * 0.76), 0.0, Vector2(1.6, 0.42))
	draw_circle(Vector2.ZERO, rock_radius * 0.65, Color(0.06, 0.10, 0.06, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _tex_boulder != null:
		var d := rock_radius * 2.15
		draw_texture_rect(_tex_boulder, Rect2(rock_center.x - d * 0.5, rock_center.y - d * 0.5, d, d), false)
	else:
		draw_circle(rock_center, rock_radius, Color("#6b7068"))
		draw_arc(rock_center, rock_radius, 0.0, TAU, 28, Color("#2f332e"), 2.5, true)

	# 2. Fallen Oak Tree Trunk (tapered: slimmer tip on left, thicker root flare on right)
	var beam_pos := plank.position if plank != null else Vector2.ZERO
	var beam_rot := plank.rotation if plank != null else initial_angle
	draw_set_transform(beam_pos, beam_rot, Vector2.ONE)

	var half_w := plank_size.x * 0.5
	var half_h := plank_size.y * 0.5
	var left_h := half_h * 0.78
	var right_h := half_h * 1.24

	var trunk_poly := PackedVector2Array([
		Vector2(-half_w + 4.0, -left_h),
		Vector2(0.0, -half_h),
		Vector2(half_w - 6.0, -right_h * 0.96),
		Vector2(half_w + 8.0, -right_h * 1.15), # Natural root flare top
		Vector2(half_w + 10.0, right_h * 1.12), # Natural root flare bottom
		Vector2(half_w - 6.0, right_h * 0.98),
		Vector2(0.0, half_h),
		Vector2(-half_w + 4.0, left_h),
		Vector2(-half_w - 2.0, 0.0)
	])
	draw_colored_polygon(trunk_poly, Color("#7c4f2b"))

	# Sunlit upper bark highlight strip
	var hi_poly := PackedVector2Array([
		Vector2(-half_w + 4.0, -left_h),
		Vector2(0.0, -half_h),
		Vector2(half_w - 4.0, -right_h * 0.96),
		Vector2(half_w - 4.0, -right_h * 0.35),
		Vector2(0.0, -half_h * 0.35),
		Vector2(-half_w + 4.0, -left_h * 0.35)
	])
	draw_colored_polygon(hi_poly, Color("#9e6b3d"))

	# Organic oak bark grain lines & knot
	draw_line(Vector2(-half_w + 26.0, -2.0), Vector2(half_w - 24.0, -3.5), Color("#59371c"), 2.2, true)
	draw_line(Vector2(-half_w + 55.0, 5.0), Vector2(half_w - 12.0, 6.5), Color("#523218"), 2.4, true)
	draw_circle(Vector2(root_com_offset_x + 28.0, 2.0), 5.5, Color("#59371c"))
	draw_arc(Vector2(root_com_offset_x + 28.0, 2.0), 5.5, 0.0, TAU, 14, Color("#9e6b3d"), 1.3, true)

	# Subtle sunlit moss patches clinging to the bark
	draw_circle(Vector2(-36.0, -half_h + 2.0), 7.0, Color("#5d8a3c"))
	draw_circle(Vector2(74.0, -half_h - 1.0), 8.5, Color("#689942"))

	# Warm gouache ink outline
	var outline := trunk_poly.duplicate()
	outline.append(trunk_poly[0])
	draw_polyline(outline, Color("#3b251b"), 2.4, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
