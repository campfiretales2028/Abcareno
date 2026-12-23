@tool
class_name ChemDispenser
extends Node2D

const ChemVesselScript := preload("res://scripts/chem_vessel.gd")

@export var vessel_path: NodePath = NodePath("")
@export var respawn_delay: float = 0.75
@export var only_when_consumed: bool = true

var _vessel: ChemVesselScript = null
var _timer: float = 0.0


func _ready() -> void:
	if vessel_path != NodePath("") and has_node(vessel_path):
		_vessel = get_node(vessel_path) as ChemVesselScript
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _vessel == null or not is_instance_valid(_vessel):
		return
	var needs_respawn: bool = _vessel.consumed if only_when_consumed else (_vessel.consumed or _vessel.global_position.y > _vessel.respawn_y)
	if needs_respawn:
		_timer += delta
		if _timer >= respawn_delay:
			_timer = 0.0
			_vessel.reset_vessel()
			_vessel.global_position = global_position + Vector2(0.0, -32.0)
			queue_redraw()
	else:
		_timer = 0.0


const TEX_ROCK := preload("res://assets/river_rock.jpg")

func _draw() -> void:
	# Carved stone-and-brass supply pedestal
	draw_texture_rect(TEX_ROCK, Rect2(-32.0, -4.0, 64.0, 12.0), false, Color(0.84, 0.76, 0.64, 1.0))
	draw_rect(Rect2(-32.0, -4.0, 64.0, 12.0), Color("#292033"), false, 1.8)
	draw_rect(Rect2(-26.0, -8.0, 52.0, 6.0), Color("#b86b42"), true)
	draw_rect(Rect2(-26.0, -8.0, 52.0, 6.0), Color("#292033"), false, 1.4)
	draw_circle(Vector2(0.0, -5.0), 3.0, Color("#f2cc6c"))
