@tool
class_name FulcrumRock
extends StaticBody2D

@export var rock_texture: Texture2D = preload("res://assets/boulder.png"):
	set(value):
		rock_texture = value
		queue_redraw()
@export var texture_scale: float = 2.15:
	set(value):
		texture_scale = value
		queue_redraw()
@export var show_ground_shadow: bool = true:
	set(value):
		show_ground_shadow = value
		queue_redraw()

var _last_r: float = -1.0
var _last_has_sprite: bool = false


func _has_sprite_tex() -> bool:
	for child in get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return true
	return false


func get_visual_radius() -> float:
	for child in get_children():
		if child is CollisionShape2D and child.shape is CircleShape2D:
			return (child.shape as CircleShape2D).radius / 0.86
	return 46.0


func _ready() -> void:
	_last_r = get_visual_radius()
	_last_has_sprite = _has_sprite_tex()
	if not Engine.is_editor_hint():
		set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var r := get_visual_radius()
		var has_sp := _has_sprite_tex()
		if not is_equal_approx(r, _last_r) or has_sp != _last_has_sprite:
			_last_r = r
			_last_has_sprite = has_sp
			queue_redraw()


func _draw() -> void:
	var r := get_visual_radius()
	if show_ground_shadow:
		draw_set_transform(Vector2(0.0, r * 0.76), 0.0, Vector2(1.6, 0.42))
		draw_circle(Vector2.ZERO, r * 0.65, Color(0.06, 0.10, 0.06, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _has_sprite_tex():
		return

	if rock_texture != null:
		var d := r * texture_scale
		draw_texture_rect(rock_texture, Rect2(-d * 0.5, -d * 0.5, d, d), false)
	else:
		draw_circle(Vector2.ZERO, r, Color("#6b7068"))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color("#2f332e"), 2.5, true)
