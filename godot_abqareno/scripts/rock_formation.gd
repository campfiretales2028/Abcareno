@tool
class_name RockFormation
extends StaticBody2D

@export var size: Vector2 = Vector2(180, 140):
	set(v):
		size = v
		_rebuild_polys()
		_sync_shape()
		queue_redraw()
@export var has_grass_cap: bool = true:
	set(v):
		has_grass_cap = v
		queue_redraw()

var _col: CollisionPolygon2D = null
var _time: float = 0.0
var _redraw_accum: float = 0.0
var _cam: Camera2D = null
var _poly: PackedVector2Array = PackedVector2Array()
var _shade_poly: PackedVector2Array = PackedVector2Array()
var _hi_poly: PackedVector2Array = PackedVector2Array()
var _outline: PackedVector2Array = PackedVector2Array()
var _cap: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var mat := PhysicsMaterial.new()
	mat.friction = 0.80
	mat.bounce = 0.02
	physics_material_override = mat
	_rebuild_polys()
	_sync_shape()
	if not Engine.is_editor_hint() and not has_grass_cap:
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not has_grass_cap:
		return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum < 0.05:
		return
	_redraw_accum = 0.0
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + size.x * 0.6 + 60.0
		if absf(global_position.x - _cam.get_screen_center_position().x) > half_w:
			return
	queue_redraw()


func _rebuild_polys() -> void:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	_poly = _get_rock_polygon()
	_shade_poly = PackedVector2Array([
		Vector2(-hw * 0.10, -hh * 0.55),
		Vector2(hw * 0.88, -hh * 0.58),
		Vector2(hw, hh * 0.45),
		Vector2(hw * 0.96, hh),
		Vector2(-hw * 0.35, hh),
		Vector2(-hw * 0.25, hh * 0.15)
	])
	_hi_poly = PackedVector2Array([
		Vector2(-hw * 0.66, -hh),
		Vector2(hw * 0.58, -hh),
		Vector2(hw * 0.35, -hh * 0.48),
		Vector2(-hw * 0.78, -hh * 0.42),
		Vector2(-hw * 0.88, -hh * 0.58)
	])
	_outline = _poly.duplicate()
	_outline.append(_poly[0])
	_cap = PackedVector2Array([
		Vector2(-hw * 0.72, -hh - 2.0),
		Vector2(hw * 0.72, -hh - 2.0),
		Vector2(hw * 0.80, -hh + 13.0),
		Vector2(hw * 0.32, -hh + 18.0),
		Vector2(0.0, -hh + 11.0),
		Vector2(-hw * 0.36, -hh + 19.0),
		Vector2(-hw * 0.80, -hh + 12.0)
	])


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
	if _poly.is_empty():
		_rebuild_polys()
	var hw := size.x * 0.5
	var hh := size.y * 0.5

	# Main granite rock body (warm sage-stone matched to Planet of Lana valley)
	draw_colored_polygon(_poly, Color("#6e7369"))
	draw_colored_polygon(_shade_poly, Color("#575c54"))
	draw_colored_polygon(_hi_poly, Color("#888e81"))

	# Painterly stone crack lines
	draw_line(Vector2(-hw * 0.35, -hh * 0.40), Vector2(-hw * 0.12, hh * 0.25), Color("#424740"), 2.0, false)
	draw_line(Vector2(hw * 0.25, -hh * 0.25), Vector2(hw * 0.48, hh * 0.45), Color("#424740"), 1.8, false)

	# Warm dark ink contour
	draw_polyline(_outline, Color("#353932"), 2.4, false)

	# Lush overhanging meadow moss & sunlit grass cap
	if has_grass_cap:
		draw_colored_polygon(_cap, Color("#5f9139"))
		draw_line(Vector2(-hw * 0.68, -hh), Vector2(hw * 0.68, -hh), Color("#8ec04c"), 4.0, false)

		# Live wind-swaying grass tufts & wildflowers on top of the boulder
		var gx := -hw * 0.58
		var idx := 0
		while gx <= hw * 0.58:
			var wind := sin(_time * 2.4 + (global_position.x + gx) * 0.03) * 3.8
			draw_line(Vector2(gx, -hh + 1.0), Vector2(gx - 2.0 + wind, -hh - 8.5), Color("#65a30d"), 2.0, false)
			draw_line(Vector2(gx + 4.0, -hh + 1.0), Vector2(gx + 5.0 + wind * 0.85, -hh - 6.5), Color("#84cc16"), 1.8, false)
			if idx % 3 == 1:
				draw_circle(Vector2(gx + 1.5 + wind * 0.9, -hh - 9.0), 2.3, Color("#fef9c3"))
			gx += 28.0
			idx += 1
