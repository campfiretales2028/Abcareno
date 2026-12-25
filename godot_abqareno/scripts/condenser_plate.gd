@tool
class_name CondenserPlate
extends Node2D

@export var width: float = 150.0
@export var target_basin_path: NodePath = NodePath("")
@export var label_text: String = "مكثّف نحاسي بارد"

var total_condensed: float = 0.0
var _basin: Node = null
var _drops: Array[Dictionary] = []
var _pending_steam: float = 0.0
var _font: Font = null


func _ready() -> void:
	_font = ThemeDB.fallback_font
	if target_basin_path != NodePath("") and has_node(target_basin_path):
		_basin = get_node(target_basin_path)
	queue_redraw()


func add_steam(amount: float) -> void:
	if amount <= 0.0:
		return
	_pending_steam += amount
	total_condensed += amount
	if _basin != null and _basin.has_method("add_fluid"):
		_basin.add_fluid(amount)
	if _drops.size() < 20:
		_drops.append({
			"pos": Vector2(randf_range(-width * 0.28, width * 0.28), 16.0),
			"vy": 95.0,
		})
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _pending_steam > 0.0:
		_pending_steam = maxf(0.0, _pending_steam - delta * 0.8)
	var target_drop_y := 180.0
	if _basin != null and is_instance_valid(_basin):
		target_drop_y = maxf(40.0, _basin.global_position.y - global_position.y)
	for i in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		d["vy"] = float(d["vy"]) + 320.0 * delta
		d["pos"] = (d["pos"] as Vector2) + Vector2(30.0 * delta, float(d["vy"]) * delta)
		if (d["pos"] as Vector2).y >= target_drop_y:
			_drops.remove_at(i)
	if not _drops.is_empty() or _pending_steam > 0.0:
		queue_redraw()


func _draw() -> void:
	var hw := width * 0.5
	# Supporting copper riser pipe connecting right edge down toward target basin
	if _basin != null and is_instance_valid(_basin):
		var bp := to_local(_basin.global_position) + Vector2(0.0, -24.0)
		draw_line(Vector2(hw - 12.0, 18.0), Vector2(bp.x, 18.0), Color("#8c4f2e"), 12.0, true)
		draw_line(Vector2(hw - 12.0, 16.0), Vector2(bp.x, 16.0), Color("#d8905a"), 4.0, true)
		draw_line(Vector2(bp.x, 18.0), Vector2(bp.x, bp.y - 12.0), Color("#8c4f2e"), 10.0, true)
		draw_line(Vector2(bp.x - 2.0, 18.0), Vector2(bp.x - 2.0, bp.y - 12.0), Color("#d8905a"), 3.0, true)

	# Curved hammered-copper alembic hood with cool verdigris sheen when condensing
	var active_c := Color("#6ca6a2") if _pending_steam > 0.01 else Color("#b86b42")
	var dome := PackedVector2Array([
		Vector2(-hw, 14.0), Vector2(-hw + 14.0, -24.0),
		Vector2(-10.0, -34.0), Vector2(hw - 18.0, -14.0),
		Vector2(hw, 20.0), Vector2(-hw, 14.0),
	])
	draw_colored_polygon(dome, active_c)
	# Warm upper rim highlight & shaded underside
	draw_line(Vector2(-hw + 14.0, -24.0), Vector2(-10.0, -34.0), active_c.lightened(0.35), 4.0, true)
	draw_line(Vector2(-10.0, -34.0), Vector2(hw - 18.0, -14.0), active_c.lightened(0.28), 3.0, true)
	draw_line(Vector2(-hw, 14.0), Vector2(hw, 20.0), Color("#2d221c"), 5.0, true)
	draw_polyline(dome, Color("#292033"), 2.4, true)
	for rx in [-hw + 22.0, -12.0, 24.0, hw - 24.0]:
		draw_circle(Vector2(rx, -4.0), 2.5, Color("#f2cc6c"))

	# Tapered teardrop condensed water droplets
	for d in _drops:
		var p: Vector2 = d["pos"]
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0.0, -8.0), p + Vector2(4.6, 1.5),
			p + Vector2(0.0, 5.5), p + Vector2(-4.6, 1.5),
		]), Color("#3da0c7"))
		draw_circle(p + Vector2(-1.4, -0.5), 1.6, Color("#e4f7ff"))

	if _font != null and not Engine.is_editor_hint():
		var w := _font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, -62.0, w, 21.0)
		draw_rect(box, Color(0.08, 0.16, 0.20, 0.86), true)
		draw_rect(box, Color("#78e2bd"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, -46.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("#d8eef2"))
