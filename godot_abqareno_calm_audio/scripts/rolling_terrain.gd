@tool
class_name RollingTerrain
extends StaticBody2D

@export var control_points: PackedVector2Array = PackedVector2Array([
	Vector2(-40, 514),
	Vector2(180, 512),
	Vector2(398, 515),
	Vector2(445, 616),
	Vector2(600, 620),
	Vector2(772, 616),
	Vector2(822, 444),
	Vector2(915, 440),
	Vector2(975, 452),
	Vector2(1155, 392),
	Vector2(1440, 390)
]):
	set(v):
		control_points = v
		if is_inside_tree():
			_rebuild()

@export var bottom_y: float = 800.0:
	set(v):
		bottom_y = v
		if is_inside_tree():
			_rebuild()

@export_range(2, 20) var subdivisions_per_segment: int = 10:
	set(v):
		subdivisions_per_segment = v
		if is_inside_tree():
			_rebuild()

@export var meadow_texture: Texture2D = preload("res://assets/meadow_paint_tex.png"):
	set(v):
		meadow_texture = v
		queue_redraw()

@export var base_shadow_color: Color = Color("#1b2914"):
	set(v):
		base_shadow_color = v
		queue_redraw()

var _top_curve: PackedVector2Array = PackedVector2Array()
var _base_poly: PackedVector2Array = PackedVector2Array()
var _strip_mesh: ArrayMesh = null


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_top_curve = _sample_cosine_spline()
	_rebuild_visual_cache()
	queue_redraw()


func _find_collision_poly() -> CollisionPolygon2D:
	for child in get_children():
		if child is CollisionPolygon2D:
			return child as CollisionPolygon2D
	return null


func _rebuild() -> void:
	_top_curve = _sample_cosine_spline()
	_sync_collision()
	_rebuild_visual_cache()
	queue_redraw()


func _rebuild_visual_cache() -> void:
	_base_poly = PackedVector2Array()
	_strip_mesh = null
	var count := _top_curve.size()
	if count < 2:
		return

	_base_poly.resize(count + 2)
	for i in count:
		var p := _top_curve[i]
		_base_poly[i] = Vector2(p.x, minf(bottom_y, p.y + 8.0))
	_base_poly[count] = Vector2(_top_curve[count - 1].x, bottom_y)
	_base_poly[count + 1] = Vector2(_top_curve[0].x, bottom_y)

	var segs := count - 1
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	verts.resize(segs * 6)
	uvs.resize(segs * 6)
	cols.resize(segs * 6)

	var tex_tile_w := 560.0
	var strip_h := 215.0
	var vi := 0
	for i in segs:
		var a := _top_curve[i]
		var b := _top_curve[i + 1]
		var slope := (b.y - a.y) / maxf(1.0, b.x - a.x)
		var shade := Color(0.84, 0.87, 0.80, 1.0) if absf(slope) > 0.8 else Color.WHITE

		var top_a := a.y - 16.0
		var top_b := b.y - 16.0
		var bot_a := minf(bottom_y, top_a + strip_h)
		var bot_b := minf(bottom_y, top_b + strip_h)
		var v_bot_a := clampf((bot_a - top_a) / strip_h * 0.94, 0.1, 0.96)
		var v_bot_b := clampf((bot_b - top_b) / strip_h * 0.94, 0.1, 0.96)
		var ua := a.x / tex_tile_w
		var ub := b.x / tex_tile_w

		var p0 := Vector2(a.x, top_a)
		var p1 := Vector2(b.x, top_b)
		var p2 := Vector2(b.x, bot_b)
		var p3 := Vector2(a.x, bot_a)
		var uv0 := Vector2(ua, 0.0)
		var uv1 := Vector2(ub, 0.0)
		var uv2 := Vector2(ub, v_bot_b)
		var uv3 := Vector2(ua, v_bot_a)

		verts[vi] = p0; verts[vi + 1] = p1; verts[vi + 2] = p2
		verts[vi + 3] = p0; verts[vi + 4] = p2; verts[vi + 5] = p3
		uvs[vi] = uv0; uvs[vi + 1] = uv1; uvs[vi + 2] = uv2
		uvs[vi + 3] = uv0; uvs[vi + 4] = uv2; uvs[vi + 5] = uv3
		for k in 6:
			cols[vi + k] = shade
		vi += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_strip_mesh = mesh


func _sample_cosine_spline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if control_points.size() < 2:
		return pts
	for i in range(control_points.size() - 1):
		var p0 := control_points[i]
		var p1 := control_points[i + 1]
		for s in subdivisions_per_segment:
			var t := float(s) / float(subdivisions_per_segment)
			var mu := (1.0 - cos(t * PI)) * 0.5
			pts.append(Vector2(lerpf(p0.x, p1.x, t), lerpf(p0.y, p1.y, mu)))
	pts.append(control_points[control_points.size() - 1])
	return pts


func get_surface_info(world_x: float) -> Dictionary:
	if _top_curve.size() < 2:
		_top_curve = _sample_cosine_spline()
	if _top_curve.size() < 2:
		return {"y": 550.0, "slope": 0.0}
	var lx := world_x - global_position.x
	if lx <= _top_curve[0].x:
		return {"y": _top_curve[0].y + global_position.y, "slope": 0.0}
	var last_i := _top_curve.size() - 1
	if lx >= _top_curve[last_i].x:
		return {"y": _top_curve[last_i].y + global_position.y, "slope": 0.0}
	var lo := 0
	var hi := last_i - 1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		var a := _top_curve[mid]
		var b := _top_curve[mid + 1]
		if lx < a.x:
			hi = mid - 1
		elif lx > b.x:
			lo = mid + 1
		else:
			var t := (lx - a.x) / maxf(0.001, b.x - a.x)
			var y := lerpf(a.y, b.y, t) + global_position.y
			var slope := (b.y - a.y) / maxf(1.0, b.x - a.x)
			return {"y": y, "slope": slope}
	return {"y": _top_curve[last_i].y + global_position.y, "slope": 0.0}


func _sync_collision() -> void:
	var col := _find_collision_poly()
	if col == null or _top_curve.size() < 2:
		return
	var poly := _top_curve.duplicate()
	poly.append(Vector2(_top_curve[_top_curve.size() - 1].x, bottom_y))
	poly.append(Vector2(_top_curve[0].x, bottom_y))
	col.polygon = poly


func _draw() -> void:
	if _top_curve.size() < 2:
		_top_curve = _sample_cosine_spline()
		_rebuild_visual_cache()
	if _top_curve.size() < 2:
		return
	if _base_poly.is_empty() or _strip_mesh == null:
		_rebuild_visual_cache()

	# 1. Deep forest-olive base below terrain contour (ensures zero gaps on steep slopes)
	if not _base_poly.is_empty():
		draw_colored_polygon(_base_poly, base_shadow_color)

	# 2. Curve-following hand-painted watercolor meadow strip batched in one ArrayMesh
	if meadow_texture != null and _strip_mesh != null:
		draw_mesh(_strip_mesh, meadow_texture)
