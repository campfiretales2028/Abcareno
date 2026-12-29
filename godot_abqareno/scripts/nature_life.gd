@tool
class_name NatureLife
extends Node2D

@export var terrain_path: NodePath = NodePath("../ValleyTerrain")
@export var player_path: NodePath = NodePath("../Player")

var sfx: SfxManager = null
var _time: float = 0.0
var _terrain: Node = null
var _player: Node2D = null

var _sticks: Array[Dictionary] = []
var _reeds: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _rabbits: Array[Dictionary] = []
var _span: Vector2 = Vector2(0.0, 1400.0)
var _populated: bool = false
var _cam: Camera2D = null
var _vis_min_x: float = -100000.0
var _vis_max_x: float = 100000.0
var _redraw_accum: float = 0.0
var _sticks_node: Node2D = null
var _beak_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _leaf_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	_resolve_refs()
	_populate_scene()
	if not Engine.is_editor_hint():
		_sticks_node = Node2D.new()
		_sticks_node.draw.connect(_draw_static_sticks)
		add_child(_sticks_node)
		_sticks_node.queue_redraw()
	queue_redraw()


func _draw_static_sticks() -> void:
	for st in _sticks:
		_sticks_node.draw_line(st["sh0"], st["sh1"], Color(0.08, 0.12, 0.06, 0.30), 4.0, false)
		_sticks_node.draw_line(st["p0"], st["p1"], Color("#634124"), 3.2, false)
		_sticks_node.draw_line(st["hi0"], st["hi1"], Color("#8a5d36"), 1.4, false)
		if st["has_fork"]:
			_sticks_node.draw_line(st["pos"], st["fork_tip"], Color("#634124"), 2.1, false)


func _resolve_refs() -> void:
	if terrain_path != NodePath("") and has_node(terrain_path):
		_terrain = get_node(terrain_path)
	if player_path != NodePath("") and has_node(player_path):
		_player = get_node(player_path) as Node2D


func _sample_ground(x: float) -> Dictionary:
	if _terrain != null and _terrain.has_method("get_surface_info"):
		return _terrain.get_surface_info(x)
	return {"y": 515.0, "slope": 0.0}


func _get_terrain_span() -> Vector2:
	if _terrain != null and _terrain.get("control_points") != null:
		var pts: PackedVector2Array = _terrain.get("control_points")
		if pts.size() >= 2:
			return Vector2(maxf(0.0, pts[0].x), pts[pts.size() - 1].x)
	return Vector2(0.0, 1400.0)


func _populate_scene() -> void:
	if _populated:
		return
	_populated = true
	_span = _get_terrain_span()
	var span_w := maxf(1400.0, _span.y - _span.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# 1. Fallen sticks & branched oak twigs spread across the entire valley
	var stick_step := 165.0
	var sx := _span.x + 65.0
	while sx < _span.y - 40.0:
		var info := _sample_ground(sx)
		var pos := Vector2(sx, float(info["y"]) - 1.5)
		var ang := atan(float(info["slope"])) + rng.randf_range(-0.08, 0.08)
		var dir := Vector2(cos(ang), sin(ang))
		var half_len := rng.randf_range(26.0, 46.0) * 0.5
		var has_fork := rng.randf() > 0.4
		_sticks.append({
			"x": sx,
			"p0": pos - dir * half_len,
			"p1": pos + dir * half_len,
			"sh0": pos - dir * half_len + Vector2(0.0, 2.0),
			"sh1": pos + dir * half_len + Vector2(0.0, 2.0),
			"hi0": pos - dir * (half_len * 0.7),
			"hi1": pos + dir * (half_len * 0.7),
			"pos": pos,
			"has_fork": has_fork,
			"fork_tip": pos + dir.rotated(-0.48) * (half_len * 0.65)
		})
		sx += stick_step + rng.randf_range(-28.0, 34.0)

	# 2. Interactive tall meadow reeds & wildflower stalks across the whole valley
	var rx := _span.x + 48.0
	while rx < _span.y - 30.0:
		var info := _sample_ground(rx)
		_reeds.append({
			"x": rx,
			"y": float(info["y"]) + 2.0,
			"h": rng.randf_range(28.0, 48.0),
			"has_flower": rng.randf() > 0.35,
			"flower_col": Color("#fef9c3") if rng.randf() > 0.45 else Color("#ffffff"),
			"phase": rng.randf_range(0.0, TAU),
			"bend": 0.0
		})
		rx += 95.0 + rng.randf_range(-18.0, 26.0)

	# 3. Drifting sunlit autumn/meadow leaves
	var leaf_count := maxi(14, int(span_w / 100.0))
	for i in leaf_count:
		_leaves.append({
			"pos": Vector2(rng.randf_range(_span.x + 20.0, _span.y - 20.0), rng.randf_range(110.0, 560.0)),
			"vx": rng.randf_range(14.0, 32.0),
			"vy": rng.randf_range(10.0, 22.0),
			"phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(4.5, 7.0),
			"col": Color("#d99b38") if i % 3 == 0 else (Color("#8ca843") if i % 3 == 1 else Color("#c96f32"))
		})

	# 4. Perched meadow songbirds spread every ~520 px along the valley
	var bird_palette := [
		{"col": Color("#c86d42"), "belly": Color("#f3e3c3")},
		{"col": Color("#4a7a96"), "belly": Color("#e8eef2")},
		{"col": Color("#b55c38"), "belly": Color("#f5e5c8")}
	]
	var bx := _span.x + 255.0
	var b_idx := 0
	while bx < _span.y - 160.0:
		var pal: Dictionary = bird_palette[b_idx % bird_palette.size()]
		var info := _sample_ground(bx)
		_birds.append({
			"pos": Vector2(bx, float(info["y"])),
			"vel": Vector2.ZERO,
			"flying": false,
			"facing": -1 if b_idx == 0 else 1,
			"phase": rng.randf_range(0.0, TAU),
			"col": pal["col"],
			"belly": pal["belly"]
		})
		bx += 500.0 + rng.randf_range(-45.0, 55.0)
		b_idx += 1

	# 5. Gentle fluttering meadow butterflies
	var bf_count := maxi(4, int(span_w / 320.0))
	for i in bf_count:
		var bfx := lerpf(_span.x + 180.0, _span.y - 180.0, float(i) / maxf(1.0, float(bf_count - 1)))
		var g_info := _sample_ground(bfx)
		_butterflies.append({
			"home": Vector2(bfx, float(g_info["y"]) - rng.randf_range(65.0, 115.0)),
			"pos": Vector2.ZERO,
			"phase": rng.randf_range(0.0, TAU),
			"col": Color("#fde68a") if i % 2 == 0 else Color("#bae6fd")
		})

	# 6. Meadow rabbits leading the boy along sunlit vistas
	var rabbit_spots := [920.0]
	if _span.y > 2600.0:
		rabbit_spots.append(2720.0)
	for rx_spot in rabbit_spots:
		var r_info := _sample_ground(float(rx_spot))
		_rabbits.append({
			"x": float(rx_spot),
			"y": float(r_info["y"]),
			"target_x": float(rx_spot),
			"hop1_x": float(rx_spot) + 175.0,
			"hop2_x": float(rx_spot) + 410.0,
			"hop_phase": 0.0,
			"hopping": false,
			"facing": -1,
			"scared_stage": 0
		})


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _terrain == null or _player == null:
		_resolve_refs()
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.1, _cam.zoom.x) + 140.0
		var cx := _cam.get_screen_center_position().x
		_vis_min_x = cx - half_w
		_vis_max_x = cx + half_w
	else:
		_vis_min_x = _span.x - 140.0
		_vis_max_x = _span.y + 140.0
	_time += delta

	var px := _player.global_position.x if _player != null and is_instance_valid(_player) else -9999.0
	var py := _player.global_position.y if _player != null and is_instance_valid(_player) else -9999.0

	# Update interactive reeds (bend away softly when the boy walks through)
	for r in _reeds:
		var dx := float(r["x"]) - px
		if absf(dx) > 48.0 and absf(float(r["bend"])) < 0.01:
			continue
		var dy := float(r["y"]) - py
		var target_bend := 0.0
		if absf(dx) < 34.0 and absf(dy) < 48.0:
			target_bend = signf(dx if absf(dx) > 1.0 else 1.0) * (1.0 - absf(dx) / 34.0) * 16.0
		r["bend"] = lerpf(float(r["bend"]), target_bend, minf(1.0, delta * 12.0))

	# Update drifting sunlit leaves
	for lf in _leaves:
		lf["phase"] += delta * 2.4
		lf["pos"].x += (float(lf["vx"]) + sin(float(lf["phase"])) * 12.0) * delta
		lf["pos"].y += (float(lf["vy"]) + cos(float(lf["phase"]) * 1.3) * 6.0) * delta
		if lf["pos"].x > _span.y + 30.0:
			lf["pos"].x = _span.x - 20.0
		if lf["pos"].y > 640.0:
			lf["pos"].y = 70.0

	# Update perched songbirds -> chirp & fly away when boy gets near!
	for b in _birds:
		b["phase"] += delta * (18.0 if b["flying"] else 3.2)
		if not b["flying"]:
			if _time > 0.5 and absf(b["pos"].x - px) < 105.0 and absf(b["pos"].y - py) < 110.0:
				b["flying"] = true
				var away := 1.0 if b["pos"].x >= px else -1.0
				b["facing"] = int(away)
				b["vel"] = Vector2(away * 145.0, -165.0)
				if sfx:
					sfx.play_at("bird_chirp", b["pos"], -16.0, randf_range(0.92, 1.14))
		else:
			b["vel"].y = lerpf(b["vel"].y, -110.0, delta * 1.5)
			b["pos"] += b["vel"] * delta

	# Update butterflies (only visible ones need trigonometric motion updates)
	for bf in _butterflies:
		var home: Vector2 = bf["home"]
		if home.x < _vis_min_x - 80.0 or home.x > _vis_max_x + 80.0:
			continue
		bf["phase"] += delta * 2.2
		var ph: float = bf["phase"]
		bf["pos"] = home + Vector2(sin(ph * 0.7) * 52.0, cos(ph * 1.3) * 24.0)

	# Update gentle meadow rabbits
	for rb in _rabbits:
		var rx: float = rb["x"]
		if rb["scared_stage"] == 0 and absf(rx - px) < 135.0 and absf(float(rb["y"]) - py) < 95.0:
			rb["scared_stage"] = 1
			rb["target_x"] = minf(_span.y - 40.0, float(rb["hop1_x"]))
			rb["hopping"] = true
			rb["facing"] = 1
		elif rb["scared_stage"] == 1 and absf(rx - px) < 110.0 and not rb["hopping"]:
			rb["scared_stage"] = 2
			rb["target_x"] = minf(_span.y - 30.0, float(rb["hop2_x"]))
			rb["hopping"] = true
			rb["facing"] = 1

		if rb["hopping"]:
			var tx: float = rb["target_x"]
			rb["x"] = move_toward(rx, tx, 130.0 * delta)
			rb["hop_phase"] += delta * 10.5
			var info := _sample_ground(rb["x"])
			rb["y"] = float(info["y"]) - absf(sin(rb["hop_phase"])) * 16.0
			if absf(rb["x"] - tx) < 1.5:
				rb["hopping"] = false
				rb["hop_phase"] = 0.0
				rb["y"] = float(info["y"])
				rb["facing"] = -1

	_redraw_accum += delta
	if _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	# 1. Fallen sticks & branched twigs (drawn once in _sticks_node at runtime)
	if _sticks_node == null:
		for st in _sticks:
			var sx: float = float(st["x"])
			if sx < _vis_min_x or sx > _vis_max_x:
				continue
			draw_line(st["sh0"], st["sh1"], Color(0.08, 0.12, 0.06, 0.30), 4.0, false)
			draw_line(st["p0"], st["p1"], Color("#634124"), 3.2, false)
			draw_line(st["hi0"], st["hi1"], Color("#8a5d36"), 1.4, false)
			if st["has_fork"]:
				draw_line(st["pos"], st["fork_tip"], Color("#634124"), 2.1, false)

	# 2. Interactive swaying meadow reeds & wildflowers
	for r in _reeds:
		var rx: float = float(r["x"])
		if rx < _vis_min_x or rx > _vis_max_x:
			continue
		var base := Vector2(rx, float(r["y"]))
		var h := float(r["h"])
		var sway := sin(_time * 2.4 + float(r["phase"])) * 4.5 + float(r["bend"])
		var mid := base + Vector2(sway * 0.4, -h * 0.52)
		var tip := base + Vector2(sway, -h)
		draw_line(base, mid, Color("#628034"), 2.1, false)
		draw_line(mid, tip, Color("#92ab49"), 1.7, false)
		if r["has_flower"]:
			draw_circle(tip, 2.7, r["flower_col"])
			draw_circle(tip, 1.1, Color("#eab308"))

	# 3. Gentle meadow rabbits
	for rb in _rabbits:
		var rbx: float = float(rb["x"])
		if rbx < _vis_min_x or rbx > _vis_max_x:
			continue
		var rp := Vector2(rbx, float(rb["y"]))
		var rf := float(rb["facing"])
		draw_set_transform(rp, 0.0, Vector2(rf * 1.35, 1.35))
		# Ground shadow
		draw_circle(Vector2(0.0, 0.5), 7.5, Color(0.08, 0.12, 0.06, 0.28))
		# Soft fluffy cotton tail
		draw_circle(Vector2(-7.5, -5.0), 3.2, Color("#faf5eb"))
		# Warm brown-cream rabbit body & head
		draw_circle(Vector2(-1.5, -5.5), 6.2, Color("#b69272"))
		draw_circle(Vector2(4.5, -9.5), 4.5, Color("#c7a282"))
		# Twitching long ears
		var ear_twitch := sin(_time * 4.5) * 0.08
		draw_line(Vector2(3.5, -13.0), Vector2(1.5 + ear_twitch * 6.0, -21.5), Color("#b69272"), 2.8, false)
		draw_line(Vector2(5.2, -13.0), Vector2(4.0 + ear_twitch * 4.0, -21.0), Color("#d9b99b"), 2.3, false)
		# Dark eye & pink nose
		draw_circle(Vector2(6.5, -10.2), 1.2, Color("#1e1b18"))
		draw_circle(Vector2(8.6, -8.8), 1.1, Color("#f4a4a4"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Perched & flying songbirds
	_beak_pts[0] = Vector2(7.2, -10.4)
	_beak_pts[1] = Vector2(10.5, -9.5)
	_beak_pts[2] = Vector2(7.2, -8.6)
	for b in _birds:
		var bp: Vector2 = b["pos"]
		if bp.y < -80.0 or bp.x < _vis_min_x or bp.x > _vis_max_x:
			continue
		var bf := float(b["facing"])
		var bob := absf(sin(float(b["phase"]))) * -1.4 if not b["flying"] else 0.0
		draw_set_transform(bp + Vector2(0.0, bob), -0.15 if b["flying"] else 0.0, Vector2(bf * 1.35, 1.35))
		if not b["flying"]:
			# Tiny perched legs
			draw_line(Vector2(-1.5, 0.0), Vector2(-1.5, -4.0), Color("#3b281c"), 1.3, false)
			draw_line(Vector2(1.5, 0.0), Vector2(1.5, -4.0), Color("#3b281c"), 1.3, false)
		# Songbird body & breast
		draw_circle(Vector2(0.0, -6.5), 4.8, b["col"])
		draw_circle(Vector2(2.0, -5.8), 3.4, b["belly"])
		# Tail feathers
		draw_line(Vector2(-3.5, -6.5), Vector2(-9.5, -8.5), b["col"], 2.6, false)
		# Head, eye & beak
		draw_circle(Vector2(4.2, -10.0), 3.4, b["col"])
		draw_circle(Vector2(5.4, -10.4), 1.0, Color("#1e1b18"))
		draw_colored_polygon(_beak_pts, Color("#eab308"))
		# Animated wing (folded when perched, flapping when flying)
		if b["flying"]:
			var flap := sin(float(b["phase"])) * 8.5
			draw_line(Vector2(-1.0, -7.5), Vector2(-4.5, -10.5 - flap), b["col"].darkened(0.15), 3.2, false)
		else:
			draw_line(Vector2(-2.0, -7.2), Vector2(-6.0, -5.8), b["col"].darkened(0.18), 2.8, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Fluttering butterflies
	for bf in _butterflies:
		var p: Vector2 = bf["pos"]
		if p.x < _vis_min_x or p.x > _vis_max_x:
			continue
		var flap := absf(sin(float(bf["phase"]) * 4.5))
		var w := 4.5 * flap + 1.2
		draw_circle(p + Vector2(-w * 0.5, -1.5), 2.8, bf["col"])
		draw_circle(p + Vector2(w * 0.5, -1.5), 2.8, bf["col"])
		draw_line(p + Vector2(0.0, -2.5), p + Vector2(0.0, 2.5), Color("#3b281c"), 1.3, false)

	# 6. Drifting sunlit meadow leaves (direct diamond polygon — zero per-leaf transform flushes)
	for lf in _leaves:
		var p: Vector2 = lf["pos"]
		if p.x < _vis_min_x or p.x > _vis_max_x:
			continue
		var rot := sin(float(lf["phase"])) * 0.7
		var ca := cos(rot)
		var sa := sin(rot)
		var sz: float = lf["size"]
		var axis_x := Vector2(ca, sa) * (sz * 1.4)
		var axis_y := Vector2(-sa, ca) * (sz * 0.65)
		_leaf_pts[0] = p + axis_x
		_leaf_pts[1] = p + axis_y
		_leaf_pts[2] = p - axis_x
		_leaf_pts[3] = p - axis_y
		draw_colored_polygon(_leaf_pts, lf["col"])
