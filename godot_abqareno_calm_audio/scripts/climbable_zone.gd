@tool
class_name ClimbableZone
extends Area2D

@export var vine_color: Color = Color("#4a7c38"):
	set(v):
		vine_color = v
		queue_redraw()
@export var vine_highlight: Color = Color("#74a84e"):
	set(v):
		vine_highlight = v
		queue_redraw()
@export var rope_color: Color = Color("#7b5230"):
	set(v):
		rope_color = v
		queue_redraw()

var _last_size: Vector2 = Vector2.ZERO
var _last_has_sprite: bool = false


func _has_sprite_tex() -> bool:
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_zone_size() -> Vector2:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return (child.shape as RectangleShape2D).size
	return Vector2(44, 150)


func _ready() -> void:
	_last_size = get_zone_size()
	_last_has_sprite = _has_sprite_tex()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
		set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var sz := get_zone_size()
		var has_sp := _has_sprite_tex()
		if sz != _last_size or has_sp != _last_has_sprite:
			_last_size = sz
			_last_has_sprite = has_sp
			queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("enter_climbable"):
		body.call("enter_climbable", self)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("exit_climbable"):
		body.call("exit_climbable", self)


func _draw() -> void:
	if _has_sprite_tex():
		return
	var sz := get_zone_size()
	var half := sz * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077

	# Two organic braided vine/root stalks spanning top-to-bottom of the CollisionShape2D
	for x_off in [-sz.x * 0.22, sz.x * 0.22]:
		var pts := PackedVector2Array()
		var steps := maxi(6, int(sz.y / 18.0))
		for s in range(steps + 1):
			var u := float(s) / float(steps)
			var y := lerpf(-half.y + 4.0, half.y - 4.0, u)
			var sway := sin(u * TAU * 2.0 + x_off) * 3.5
			pts.append(Vector2(x_off + sway, y))
		draw_polyline(pts, rope_color, 5.0, true)
		draw_polyline(pts, vine_color, 3.0, true)

		# Handhold knots & painted meadow leaves along the vines
		for s in range(1, steps):
			var p := pts[s]
			draw_circle(p, 3.2, Color("#56381f"))
			var side := -1.0 if (s + int(x_off > 0)) % 2 == 0 else 1.0
			var leaf_tip := p + Vector2(side * rng.randf_range(9.0, 14.0), rng.randf_range(-4.0, 5.0))
			draw_line(p, leaf_tip, vine_color, 2.2, true)
			draw_circle(leaf_tip, 3.4, vine_highlight)
