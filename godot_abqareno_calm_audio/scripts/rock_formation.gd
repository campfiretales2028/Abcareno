@tool
class_name RockFormation
extends StaticBody2D

@export var size: Vector2 = Vector2(180, 140):
	set(v):
		size = v
		_sync_shape()
		queue_redraw()
@export var has_grass_cap: bool = true:
	set(v):
		has_grass_cap = v
		queue_redraw()

var _col: CollisionPolygon2D = null
var _time: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var mat := PhysicsMaterial.new()
	mat.friction = 0.80
	mat.bounce = 0.02
	physics_material_override = mat
	_sync_shape()
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not has_grass_cap:
		return
	_time += delta
	queue_redraw()


func _get_rock_polygon() -> PackedVector2Array:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	# Natural slanted boulder/mountain profile with flat-ish climbable top (~66% width)
	return PackedVector2Array([
		Vector2(-hw * 0.66, -hh),
		Vector2(hw * 0.66, -hh),
		Vector2(hw * 0.90, -hh * 0.58),
		Vector2(hw, hh * 0.45),
		Vector2(hw * 0.96, hh),
		Vector2(-hw * 0.96, hh),
		Vector2(-hw, hh * 0.45),
		Vector2(-hw * 0.90, -hh * 0.58)
	])


func _sync_shape() -> void:
	if Engine.is_editor_hint():
		return
	if _col == null:
		_col = CollisionPolygon2D.new()
		add_child(_col)
	_col.polygon = _get_rock_polygon()


func _draw() -> void:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var poly := _get_rock_polygon()

	# Main granite rock body (warm sage-stone matched to Planet of Lana valley)
	draw_colored_polygon(poly, Color("#6e7369"))

	# Shaded lower-right rocky facet for painterly depth
	var shade_poly := PackedVector2Array([
		Vector2(-hw * 0.10, -hh * 0.55),
		Vector2(hw * 0.88, -hh * 0.58),
		Vector2(hw, hh * 0.45),
		Vector2(hw * 0.96, hh),
		Vector2(-hw * 0.35, hh),
		Vector2(-hw * 0.25, hh * 0.15)
	])
	draw_colored_polygon(shade_poly, Color("#575c54"))

	# Sunlit upper-left stone highlight facet
	var hi_poly := PackedVector2Array([
		Vector2(-hw * 0.66, -hh),
		Vector2(hw * 0.58, -hh),
		Vector2(hw * 0.35, -hh * 0.48),
		Vector2(-hw * 0.78, -hh * 0.42),
		Vector2(-hw * 0.88, -hh * 0.58)
	])
	draw_colored_polygon(hi_poly, Color("#888e81"))

	# Painterly stone crack lines
	draw_line(Vector2(-hw * 0.35, -hh * 0.40), Vector2(-hw * 0.12, hh * 0.25), Color("#424740"), 2.0, true)
	draw_line(Vector2(hw * 0.25, -hh * 0.25), Vector2(hw * 0.48, hh * 0.45), Color("#424740"), 1.8, true)

	# Warm dark ink contour
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, Color("#353932"), 2.4, true)

	# Lush overhanging meadow moss & sunlit grass cap
	if has_grass_cap:
		var cap := PackedVector2Array([
			Vector2(-hw * 0.72, -hh - 2.0),
			Vector2(hw * 0.72, -hh - 2.0),
			Vector2(hw * 0.80, -hh + 13.0),
			Vector2(hw * 0.32, -hh + 18.0),
			Vector2(0.0, -hh + 11.0),
			Vector2(-hw * 0.36, -hh + 19.0),
			Vector2(-hw * 0.80, -hh + 12.0)
		])
		draw_colored_polygon(cap, Color("#5f9139"))
		draw_line(Vector2(-hw * 0.68, -hh), Vector2(hw * 0.68, -hh), Color("#8ec04c"), 4.0, true)

		# Live wind-swaying grass tufts & wildflowers on top of the boulder
		var gx := -hw * 0.58
		var idx := 0
		while gx <= hw * 0.58:
			var wind := sin(_time * 2.4 + (global_position.x + gx) * 0.03) * 3.8
			draw_line(Vector2(gx, -hh + 1.0), Vector2(gx - 2.0 + wind, -hh - 8.5), Color("#65a30d"), 2.0, true)
			draw_line(Vector2(gx + 4.0, -hh + 1.0), Vector2(gx + 5.0 + wind * 0.85, -hh - 6.5), Color("#84cc16"), 1.8, true)
			if idx % 3 == 1:
				draw_circle(Vector2(gx + 1.5 + wind * 0.9, -hh - 9.0), 2.3, Color("#fef9c3"))
			gx += 28.0
			idx += 1
