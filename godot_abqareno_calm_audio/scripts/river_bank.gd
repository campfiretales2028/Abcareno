@tool
extends StaticBody2D

@export var grassy_edge := false

func _ready() -> void:
	var bank := ShaderMaterial.new()
	bank.shader = preload("res://scripts/river_bank.gdshader")
	bank.set_shader_parameter("rock", preload("res://assets/river_rock.jpg"))
	bank.set_shader_parameter("relief", preload("res://assets/river_normal.jpg"))
	bank.set_shader_parameter("meadow", preload("res://assets/ground_meadow.jpg"))
	material = bank
	if Engine.is_editor_hint():
		$CollisionShape2D.shape.changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if not is_node_ready():
		return
	var size := ($CollisionShape2D.shape as RectangleShape2D).size
	material.set_shader_parameter("top", -size.y * 0.5)
	material.set_shader_parameter("wall", not grassy_edge)
	draw_rect(Rect2(-size * 0.5, size), Color.WHITE)
