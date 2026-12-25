@tool
class_name HeatSource
extends Area2D

const ChemVesselScript := preload("res://scripts/chem_vessel.gd")

@export var heat_rate: float = 48.0
@export var width: float = 124.0
@export var condenser_path: NodePath = NodePath("")
@export var basin_path: NodePath = NodePath("")
@export var label_text: String = "موقد نحاسي"

var sfx: Node = null
var _condenser: Node = null
var _basin: Node = null
var _vessels: Array[ChemVesselScript] = []
var _time: float = 0.0
var _steam_puffs: Array[Dictionary] = []
var _is_boiling: bool = false
var _font: Font = null


func _ready() -> void:
	_font = ThemeDB.fallback_font
	if condenser_path != NodePath("") and has_node(condenser_path):
		_condenser = get_node(condenser_path)
	if basin_path != NodePath("") and has_node(basin_path):
		_basin = get_node(basin_path)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is ChemVesselScript and not _vessels.has(body):
		_vessels.append(body)


func _on_body_exited(body: Node2D) -> void:
	if body is ChemVesselScript:
		_vessels.erase(body)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_is_boiling = false
	for i in range(_vessels.size() - 1, -1, -1):
		var v: ChemVesselScript = _vessels[i]
		if not is_instance_valid(v) or v.consumed:
			_vessels.remove_at(i)
			continue
		var steam: float = v.apply_heat(heat_rate, delta)
		if steam > 0.0:
			_is_boiling = true
			if _condenser != null and _condenser.has_method("add_steam"):
				_condenser.add_steam(steam)
			elif _basin != null and _basin.has_method("add_fluid"):
				_basin.add_fluid(steam)
			if _steam_puffs.size() < 18 and randf() < 0.45:
				_steam_puffs.append({
					"pos": Vector2(randf_range(-width * 0.25, width * 0.25), -24.0),
					"vy": randf_range(-52.0, -78.0),
					"life": 1.0,
					"r": randf_range(7.0, 14.0),
				})
	for i in range(_steam_puffs.size() - 1, -1, -1):
		var p: Dictionary = _steam_puffs[i]
		p["pos"] = (p["pos"] as Vector2) + Vector2(sin(_time * 2.5 + float(i)) * 12.0 * delta, float(p["vy"]) * delta)
		p["life"] = float(p["life"]) - delta * 0.55
		p["r"] = float(p["r"]) + delta * 10.0
		if float(p["life"]) <= 0.0:
			_steam_puffs.remove_at(i)
	queue_redraw()


const TEX_ROCK := preload("res://assets/river_rock.jpg")

func _draw() -> void:
	var hw := width * 0.5
	# Stone forge base textured with real rock
	draw_texture_rect(TEX_ROCK, Rect2(-hw - 8.0, -6.0, width + 16.0, 18.0), false, Color(0.76, 0.62, 0.50, 1.0))
	draw_rect(Rect2(-hw - 8.0, -6.0, width + 16.0, 18.0), Color("#2a1e18"), false, 2.2)

	# Riveted hammered-copper hearth pan
	draw_rect(Rect2(-hw, -12.0, width, 10.0), Color("#b86b42"), true)
	draw_rect(Rect2(-hw + 3.0, -10.5, width - 6.0, 3.0), Color("#e69c65"), true)
	draw_rect(Rect2(-hw, -12.0, width, 10.0), Color("#292033"), false, 2.0)
	for rx in [-hw + 10.0, 0.0, hw - 10.0]:
		draw_circle(Vector2(rx, -7.0), 2.2, Color("#f2cc6c"))

	# Warm radial glow cast upward from embers
	var glow := 1.0 + sin(_time * 4.5) * 0.08
	draw_circle(Vector2(0.0, -24.0), hw * 0.92 * glow, Color(1.0, 0.58, 0.20, 0.16))

	# Glowing coal bed & layered painterly flames
	draw_rect(Rect2(-hw + 10.0, -16.0, width - 20.0, 6.0), Color("#592214"), true)
	for i in 7:
		var fx := -hw + 18.0 + float(i) * ((width - 36.0) / 6.0)
		var fh := 15.0 + sin(_time * 7.2 + float(i) * 1.4) * 5.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx - 10.0, -12.0), Vector2(fx, -12.0 - fh), Vector2(fx + 10.0, -12.0),
		]), Color("#d94c26"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx - 6.0, -12.0), Vector2(fx, -12.0 - fh * 0.68), Vector2(fx + 6.0, -12.0),
		]), Color("#ffbe45"))
		draw_circle(Vector2(fx, -14.0), 3.0, Color("#fff5c2"))

	# Layered rising steam puffs
	for p in _steam_puffs:
		var a := clampf(float(p["life"]) * 0.68, 0.0, 0.72)
		var pp: Vector2 = p["pos"]
		var pr: float = float(p["r"])
		draw_circle(pp, pr, Color(0.96, 0.95, 0.91, a))
		draw_circle(pp + Vector2(-pr * 0.25, -pr * 0.2), pr * 0.65, Color(1.0, 1.0, 1.0, a * 0.8))

	if _font != null and not Engine.is_editor_hint():
		var w := _font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, 16.0, w, 21.0)
		draw_rect(box, Color(0.14, 0.09, 0.06, 0.86), true)
		draw_rect(box, Color("#e8a848"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, 31.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("#ffcf65"))
