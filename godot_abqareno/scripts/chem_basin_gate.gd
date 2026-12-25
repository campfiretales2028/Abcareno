@tool
class_name ChemBasinGate
extends Node2D

const ChemVesselScript := preload("res://scripts/chem_vessel.gd")

enum Mode {
	FILL_LEVEL,
	NEUTRAL_PH,
	CRYSTAL_MASS,
}

@export var mode: Mode = Mode.FILL_LEVEL
@export var target_amount: float = 0.85
@export var initial_ph: float = 3.0
@export var target_ph: float = 7.0
@export var ph_tolerance: float = 0.8
@export var required_co2: float = 1.0
@export var gate_open_offset_y: float = -165.0
@export var basin_size: Vector2 = Vector2(118.0, 56.0)

var sfx: Node = null
var is_open: bool = false
var current_amount: float = 0.0
var current_ph: float = 7.0
var co2_generated: float = 0.0

var _input_area: Area2D = null
var _gate_body: AnimatableBody2D = null
var _gate_closed_y: float = 0.0
var _gate_size: Vector2 = Vector2(28.0, 170.0)
var _bubbles: Array[Dictionary] = []
var _time: float = 0.0
var _font: Font = null


func _resolve() -> void:
	if _input_area == null:
		_input_area = get_node_or_null("InputArea") as Area2D
	if _gate_body == null:
		_gate_body = get_node_or_null("GateBody") as AnimatableBody2D
	if _gate_body != null:
		for c in _gate_body.get_children():
			if c is CollisionShape2D and c.shape is RectangleShape2D:
				_gate_size = (c.shape as RectangleShape2D).size
				break


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_resolve()
	current_ph = initial_ph
	if _gate_body != null:
		_gate_closed_y = _gate_body.position.y
	if not Engine.is_editor_hint() and _input_area != null:
		_input_area.body_entered.connect(_on_input_entered)
	queue_redraw()


func add_fluid(amount: float) -> void:
	if amount <= 0.0:
		return
	current_amount += amount
	_evaluate_open()
	queue_redraw()


func deposit_salt(amount: float) -> void:
	if amount <= 0.0:
		return
	current_amount += amount
	if sfx != null and sfx.has_method("play"):
		sfx.play("stone_hit", -8.0, 1.35)
	_evaluate_open()
	queue_redraw()


func _on_input_entered(body: Node2D) -> void:
	if not (body is ChemVesselScript):
		return
	var v: ChemVesselScript = body
	if v.consumed:
		return
	match mode:
		Mode.NEUTRAL_PH:
			if v.kind == ChemVesselScript.Kind.BAKING_SODA:
				v.consume_vessel()
				var was_acid := current_ph < 6.5
				current_ph = clampf(current_ph + 2.0, 1.0, 13.0)
				if was_acid:
					co2_generated += 1.0
					_spawn_co2_burst()
				if sfx != null and sfx.has_method("play"):
					sfx.play("splash", -6.0, 1.25)
			elif v.kind == ChemVesselScript.Kind.VINEGAR:
				v.consume_vessel()
				var was_base := current_ph > 7.5
				current_ph = clampf(current_ph - 2.0, 1.0, 13.0)
				if was_base:
					co2_generated += 1.0
					_spawn_co2_burst()
				if sfx != null and sfx.has_method("play"):
					sfx.play("splash", -7.0, 0.92)
		Mode.CRYSTAL_MASS:
			if v.kind == ChemVesselScript.Kind.SALT_CRYSTAL:
				var added := maxf(v.salt_mass, 1.0)
				v.consume_vessel()
				deposit_salt(added)
			elif v.kind == ChemVesselScript.Kind.DIRTY_MIX:
				v.flash_warning("بخّر الماء بعد التصفية!")
	_evaluate_open()
	queue_redraw()


func _spawn_co2_burst() -> void:
	for i in 12:
		_bubbles.append({
			"pos": Vector2(randf_range(-basin_size.x * 0.35, basin_size.x * 0.35), -8.0),
			"vy": randf_range(-55.0, -95.0),
			"r": randf_range(4.0, 8.0),
			"life": randf_range(0.9, 1.5),
		})


func _evaluate_open() -> void:
	var prev := is_open
	match mode:
		Mode.FILL_LEVEL, Mode.CRYSTAL_MASS:
			is_open = current_amount >= target_amount
		Mode.NEUTRAL_PH:
			is_open = absf(current_ph - target_ph) <= ph_tolerance and co2_generated >= required_co2
	if is_open and not prev and sfx != null and sfx.has_method("play"):
		sfx.play("switch_lock", -3.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _gate_body == null:
		return
	_time += delta
	var target_y := _gate_closed_y + (gate_open_offset_y if is_open else 0.0)
	var prev_y := _gate_body.position.y
	var next_y := move_toward(prev_y, target_y, 200.0 * delta)
	_gate_body.position.y = next_y
	if absf(next_y - prev_y) > 0.25 and sfx != null and sfx.has_method("set_loop_target_at"):
		sfx.set_loop_target_at("gate_grind", _gate_body.global_position, 0.85, 1.0)
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		b["pos"] = (b["pos"] as Vector2) + Vector2(sin(_time * 4.0 + float(i)) * 14.0 * delta, float(b["vy"]) * delta)
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			_bubbles.remove_at(i)
	if not is_equal_approx(next_y, prev_y) or not _bubbles.is_empty():
		queue_redraw()


func _get_liquid_color() -> Color:
	match mode:
		Mode.FILL_LEVEL:
			return Color("#4ea7c9")
		Mode.CRYSTAL_MASS:
			return Color("#fff5e6")
		Mode.NEUTRAL_PH:
			if current_ph < 6.0:
				return Color("#d94f70") # Acid (red-cabbage pink/red)
			elif current_ph > 8.0:
				return Color("#3ca59d") # Base (teal/green)
			return Color("#7d56a5") # Neutral (purple)
	return Color("#4ea7c9")


func _get_status_label() -> String:
	match mode:
		Mode.FILL_LEVEL:
			return "ماء متكثف %.0f%%" % clampf((current_amount / maxf(target_amount, 0.01)) * 100.0, 0.0, 100.0)
		Mode.CRYSTAL_MASS:
			return "ملح %.0f%%" % clampf((current_amount / maxf(target_amount, 0.01)) * 100.0, 0.0, 100.0)
		Mode.NEUTRAL_PH:
			var tag := "متعادل ✓"
			if current_ph < target_ph - ph_tolerance:
				tag = "حمضي"
			elif current_ph > target_ph + ph_tolerance:
				tag = "قاعدي"
			return "pH %.0f • %s" % [current_ph, tag]
	return ""


const TEX_ROCK := preload("res://assets/river_rock.jpg")
const TEX_IRON := preload("res://assets/weight_iron.png")

func _draw() -> void:
	_resolve()
	var g_pos := _gate_body.position if _gate_body != null else Vector2(220.0, -70.0)
	# Braided copper conduit connecting observation tank to the sluice gate
	var wire_col := Color("#78e2bd") if is_open else Color("#d8905a")
	draw_line(Vector2(0.0, 12.0), Vector2(g_pos.x, 12.0), Color("#3b2820"), 7.0, true)
	draw_line(Vector2(0.0, 12.0), Vector2(g_pos.x, 12.0), wire_col, 3.0, true)
	draw_line(Vector2(g_pos.x, 12.0), g_pos, wire_col, 3.0, true)

	# Stone-plinth glass observation basin
	var hs := basin_size * 0.5
	draw_texture_rect(TEX_ROCK, Rect2(-hs.x - 8.0, hs.y - 6.0, basin_size.x + 16.0, 12.0), false, Color(0.84, 0.78, 0.68, 1.0))
	draw_rect(Rect2(-hs, basin_size), Color(0.14, 0.24, 0.28, 0.72), true)
	var frac := 0.78 if mode == Mode.NEUTRAL_PH else clampf(current_amount / maxf(target_amount, 0.01), 0.0, 1.0)
	var liq := _get_liquid_color()
	if frac > 0.01:
		var fh := (basin_size.y - 10.0) * frac
		var top_y := hs.y - 5.0 - fh
		draw_rect(Rect2(-hs.x + 5.0, top_y, basin_size.x - 10.0, fh), liq, true)
		draw_line(Vector2(-hs.x + 5.0, top_y), Vector2(hs.x - 5.0, top_y), liq.lightened(0.35), 2.8)
	# Glass specular glint & copper brackets
	draw_line(Vector2(-hs.x + 12.0, -hs.y + 8.0), Vector2(-hs.x + 12.0, hs.y - 10.0), Color(1, 1, 1, 0.42), 3.4)
	draw_rect(Rect2(-hs, basin_size), Color("#b86b42"), false, 4.0)
	draw_rect(Rect2(-hs.x - 2, -hs.y - 2, basin_size.x + 4, basin_size.y + 4), Color("#292033"), false, 1.8)
	for cx in [-hs.x + 2, hs.x - 2]:
		for cy in [-hs.y + 2, hs.y - 2]:
			draw_circle(Vector2(cx, cy), 3.2, Color("#f2cc6c"))

	# Red-cabbage pH scale bar under NEUTRAL_PH tank
	if mode == Mode.NEUTRAL_PH:
		var bar_y := hs.y + 9.0
		draw_rect(Rect2(-hs.x, bar_y, basin_size.x * 0.36, 6.0), Color("#d94f70"))
		draw_rect(Rect2(-hs.x + basin_size.x * 0.36, bar_y, basin_size.x * 0.28, 6.0), Color("#7d56a5"))
		draw_rect(Rect2(-hs.x + basin_size.x * 0.64, bar_y, basin_size.x * 0.36, 6.0), Color("#3ca59d"))
		var marker_x := lerpf(-hs.x, hs.x, clampf((current_ph - 1.0) / 12.0, 0.0, 1.0))
		draw_circle(Vector2(marker_x, bar_y + 3.0), 5.0, Color("#fff5dc"))
		draw_arc(Vector2(marker_x, bar_y + 3.0), 5.0, 0.0, TAU, 12, Color("#292033"), 1.6, true)
	else:
		draw_line(Vector2(-hs.x + 4, -hs.y + 8), Vector2(hs.x - 4, -hs.y + 8), Color("#ffcf65"), 2.4)

	# CO2 bubbles
	for b in _bubbles:
		var p: Vector2 = b["pos"]
		draw_circle(p, float(b["r"]), Color(1, 1, 1, clampf(float(b["life"]) * 0.78, 0.0, 0.9)))
		draw_circle(p + Vector2(-1.4, -1.4), float(b["r"]) * 0.35, Color(1, 1, 1, 0.95))

	# Textured cast-iron & brass sluice gate
	var g_rect := Rect2(g_pos - _gate_size * 0.5, _gate_size)
	draw_texture_rect(TEX_ROCK, g_rect, false, Color(0.56, 0.56, 0.60, 1.0))
	draw_rect(Rect2(g_pos.x - 5.0, g_rect.position.y + 12.0, 10.0, _gate_size.y - 24.0), Color("#78e2bd") if is_open else liq, true)
	draw_rect(g_rect, Color("#b86b42"), false, 3.0)
	draw_rect(g_rect, Color("#292033"), false, 1.8)
	draw_texture_rect(TEX_IRON, Rect2(g_pos.x - 16.0, g_rect.position.y - 10.0, 32.0, 26.0), false)

	if _font != null and not Engine.is_editor_hint():
		var txt := _get_status_label()
		var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, -hs.y - 30.0, w, 21.0)
		draw_rect(box, Color(0.08, 0.14, 0.18, 0.88), true)
		draw_rect(box, Color("#78e2bd") if is_open else Color("#e3a842"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, -hs.y - 14.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("#78e2bd") if is_open else Color("#fff5dc"))
