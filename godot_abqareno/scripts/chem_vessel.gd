@tool
class_name ChemVessel
extends RigidBody2D

enum Kind {
	ICE,
	WATER,
	VINEGAR,
	BAKING_SODA,
	DIRTY_MIX,
	SALT_CRYSTAL,
}

const TEX_CRATE := preload("res://assets/crate_wood.png")

@export var kind: Kind = Kind.ICE:
	set(value):
		kind = value
		if is_inside_tree():
			_init_defaults_from_kind()
			queue_redraw()
@export var label_text: String = ""
@export var vessel_size: Vector2 = Vector2(54.0, 54.0)
@export var respawn_y: float = 920.0

var temperature: float = -8.0
var phase: String = "solid"
var amount: float = 1.0
var water_mass: float = 1.0
var salt_mass: float = 0.0
var ph: float = 7.0
var has_pebbles: bool = false
var has_iron: bool = false
var has_sand: bool = false
var consumed: bool = false
var warning_timer: float = 0.0
var warning_text: String = ""
var sfx: Node = null

var _spawn_pos: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _bubble_phase: float = 0.0
var _font: Font = null


func _ready() -> void:
	_spawn_pos = global_position
	_font = ThemeDB.fallback_font
	lock_rotation = true
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	_init_defaults_from_kind()
	if not Engine.is_editor_hint():
		add_to_group("chem_vessel")
	queue_redraw()


func _init_defaults_from_kind() -> void:
	consumed = false
	amount = 1.0
	warning_timer = 0.0
	warning_text = ""
	has_pebbles = false
	has_iron = false
	has_sand = false
	salt_mass = 0.0
	match kind:
		Kind.ICE:
			temperature = -8.0
			phase = "solid"
			water_mass = 1.0
			ph = 7.0
			if label_text == "":
				label_text = "جليد"
		Kind.WATER:
			temperature = 22.0
			phase = "liquid"
			water_mass = 1.0
			ph = 7.0
			if label_text == "":
				label_text = "ماء"
		Kind.VINEGAR:
			temperature = 20.0
			phase = "liquid"
			water_mass = 0.5
			ph = 3.0
			if label_text == "":
				label_text = "خل"
		Kind.BAKING_SODA:
			temperature = 20.0
			phase = "solid"
			water_mass = 0.0
			ph = 9.0
			if label_text == "":
				label_text = "بيكربونات"
		Kind.DIRTY_MIX:
			temperature = 20.0
			phase = "liquid"
			water_mass = 1.0
			salt_mass = 1.0
			ph = 7.0
			has_pebbles = true
			has_iron = true
			has_sand = true
			if label_text == "":
				label_text = "ماء عكر"
		Kind.SALT_CRYSTAL:
			temperature = 25.0
			phase = "solid"
			water_mass = 0.0
			salt_mass = 1.0
			ph = 7.0
			if label_text == "":
				label_text = "ملح"


func reset_vessel() -> void:
	visible = true
	consumed = false
	set_deferred("freeze", false)
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	global_position = _spawn_pos
	rotation = 0.0
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		col.set_deferred("disabled", false)
	label_text = ""
	_init_defaults_from_kind()
	queue_redraw()


func consume_vessel() -> void:
	if consumed:
		return
	consumed = true
	amount = 0.0
	visible = false
	linear_velocity = Vector2.ZERO
	set_deferred("freeze", true)
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		col.set_deferred("disabled", true)
	queue_redraw()


func is_pure_saltwater() -> bool:
	return kind == Kind.DIRTY_MIX and not has_pebbles and not has_iron and not has_sand and water_mass > 0.05 and salt_mass > 0.05


func get_active_label() -> String:
	if warning_timer > 0.0 and warning_text != "":
		return warning_text
	match kind:
		Kind.ICE:
			if phase == "liquid":
				return "ماء %.0f°" % temperature
			elif phase == "gas":
				return "بخار!"
			return "جليد %.0f°" % temperature
		Kind.WATER:
			if phase == "gas":
				return "بخار!"
			return "ماء %.0f°" % temperature
		Kind.VINEGAR:
			return "خل (حمض)"
		Kind.BAKING_SODA:
			return "بيكربونات (قاعدة)"
		Kind.DIRTY_MIX:
			var parts: Array[String] = []
			if has_pebbles:
				parts.append("حصى")
			if has_iron:
				parts.append("حديد")
			if has_sand:
				parts.append("رمل")
			if parts.is_empty():
				return "ماء مالح صافٍ" if water_mass > 0.05 else "بلورات ملح!"
			return "مخلوط: " + "، ".join(parts)
		Kind.SALT_CRYSTAL:
			return "ملح نقي"
	return label_text


func apply_heat(delta_c: float, delta: float) -> float:
	if consumed:
		return 0.0
	var prev_phase := phase
	temperature = minf(120.0, temperature + delta_c * delta)
	var boiled_steam := 0.0

	if kind == Kind.ICE or kind == Kind.WATER:
		if phase == "solid" and temperature >= 0.0:
			phase = "liquid"
			if sfx != null and sfx.has_method("play"):
				sfx.play("splash", -10.0, 1.15)
		if phase == "liquid" and temperature >= 100.0:
			boiled_steam = minf(water_mass, 0.42 * delta)
			water_mass = maxf(0.0, water_mass - boiled_steam)
			amount = clampf(water_mass, 0.0, 1.0)
			if water_mass <= 0.01:
				phase = "gas"
				water_mass = 0.0
				consume_vessel()
	elif kind == Kind.DIRTY_MIX:
		if has_pebbles or has_iron or has_sand:
			warning_text = "صفِّ المخلوط أولاً!"
			warning_timer = 1.6
		elif water_mass > 0.0 and temperature >= 100.0:
			boiled_steam = minf(water_mass, 0.45 * delta)
			water_mass = maxf(0.0, water_mass - boiled_steam)
			amount = clampf(water_mass, 0.0, 1.0)
			if water_mass <= 0.01:
				water_mass = 0.0
				kind = Kind.SALT_CRYSTAL
				phase = "solid"
				amount = 1.0
				label_text = "ملح نقي"
				if sfx != null and sfx.has_method("play"):
					sfx.play("switch_lock", -6.0, 1.25)

	if prev_phase != phase or boiled_steam > 0.0:
		queue_redraw()
	return boiled_steam


func flash_warning(msg: String) -> void:
	warning_text = msg
	warning_timer = 1.8
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or consumed:
		return
	_time += delta
	_bubble_phase += delta * 4.0
	if warning_timer > 0.0:
		warning_timer = maxf(0.0, warning_timer - delta)
		if warning_timer == 0.0:
			queue_redraw()
	if temperature >= 85.0 or kind == Kind.DIRTY_MIX:
		queue_redraw()
	if global_position.y > respawn_y:
		reset_vessel()


func _draw_shadow(hs: Vector2) -> void:
	draw_set_transform(Vector2(0.0, hs.y - 1.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, hs.x * 1.05, Color(0.08, 0.06, 0.04, 0.36))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ice_or_water(hs: Vector2) -> void:
	if phase == "solid":
		# Faceted hand-painted crystalline ice block
		var outer := PackedVector2Array([
			Vector2(-hs.x + 2, hs.y), Vector2(-hs.x, -hs.y + 8),
			Vector2(-hs.x + 9, -hs.y + 1), Vector2(hs.x - 8, -hs.y + 2),
			Vector2(hs.x, -hs.y + 11), Vector2(hs.x - 2, hs.y),
		])
		draw_colored_polygon(outer, Color("#7ecae3"))
		# Top sunlit icy face
		draw_colored_polygon(PackedVector2Array([
			Vector2(-hs.x + 9, -hs.y + 1), Vector2(hs.x - 8, -hs.y + 2),
			Vector2(hs.x - 4, -hs.y + 14), Vector2(-hs.x + 6, -hs.y + 14),
		]), Color("#e4f7ff"))
		# Left bright facet & right deep refractive facet
		draw_colored_polygon(PackedVector2Array([
			Vector2(-hs.x, -hs.y + 8), Vector2(-4, -hs.y + 14),
			Vector2(-8, hs.y), Vector2(-hs.x + 2, hs.y),
		]), Color(0.76, 0.93, 0.99, 0.88))
		draw_colored_polygon(PackedVector2Array([
			Vector2(6, -hs.y + 14), Vector2(hs.x, -hs.y + 11),
			Vector2(hs.x - 2, hs.y), Vector2(4, hs.y),
		]), Color("#3c8db5"))
		# Internal fracture lines & specular glints
		draw_line(Vector2(-12, -14), Vector2(3, 4), Color(1, 1, 1, 0.82), 2.2)
		draw_line(Vector2(3, 4), Vector2(14, -4), Color(1, 1, 1, 0.60), 1.6)
		draw_line(Vector2(-16, 12), Vector2(2, 16), Color(0.18, 0.45, 0.62, 0.55), 1.5)
		draw_polyline(outer + PackedVector2Array([outer[0]]), Color("#1e4259"), 2.4, true)
	else:
		# Rounded glass beaker containing liquid water
		var flask := PackedVector2Array([
			Vector2(-14, -hs.y + 1), Vector2(14, -hs.y + 1),
			Vector2(14, -hs.y + 10), Vector2(hs.x - 2, hs.y - 6),
			Vector2(hs.x - 8, hs.y), Vector2(-hs.x + 8, hs.y),
			Vector2(-hs.x + 2, hs.y - 6), Vector2(-14, -hs.y + 10),
		])
		draw_colored_polygon(flask, Color(0.84, 0.95, 0.98, 0.45))
		var lvl := clampf(amount, 0.14, 0.92)
		var ly := hs.y - 4.0 - (vessel_size.y - 20.0) * lvl
		var w_poly := PackedVector2Array([
			Vector2(-hs.x + 6, hs.y - 3), Vector2(hs.x - 6, hs.y - 3),
			Vector2(lerpf(14.0, hs.x - 5.0, clampf((ly + hs.y - 10.0) / 36.0, 0.0, 1.0)), ly),
			Vector2(-lerpf(14.0, hs.x - 5.0, clampf((ly + hs.y - 10.0) / 36.0, 0.0, 1.0)), ly),
		])
		draw_colored_polygon(w_poly, Color("#3a98be") if temperature < 85.0 else Color("#6ec2df"))
		draw_line(w_poly[3], w_poly[2], Color("#d8f4ff"), 2.4)
		# Boiling bubbles
		if temperature >= 75.0:
			for i in 4:
				var bx := -12.0 + float(i) * 8.0 + sin(_time * 4.0 + float(i)) * 2.0
				var by := hs.y - 8.0 - fmod(_bubble_phase * 10.0 + float(i) * 9.0, maxf(10.0, hs.y - ly))
				draw_circle(Vector2(bx, by), 2.8, Color(1, 1, 1, 0.85))
		# Glass reflection + cork rim
		draw_line(Vector2(-10, -8), Vector2(-17, 14), Color(1, 1, 1, 0.65), 3.0)
		draw_rect(Rect2(-16, -hs.y - 2, 32, 6), Color("#b86b42"), true)
		draw_rect(Rect2(-16, -hs.y - 2, 32, 6), Color("#292033"), false, 1.6)
		draw_polyline(flask + PackedVector2Array([flask[0]]), Color("#283c47"), 2.2, true)


func _draw_vinegar_bottle(hs: Vector2) -> void:
	# Corked apothecary bottle with rose/amber acid liquid
	var neck := Rect2(-9, -hs.y + 4, 18, 12)
	var body := PackedVector2Array([
		Vector2(-9, -hs.y + 15), Vector2(9, -hs.y + 15),
		Vector2(hs.x - 4, -2), Vector2(hs.x - 4, hs.y - 5),
		Vector2(hs.x - 10, hs.y), Vector2(-hs.x + 10, hs.y),
		Vector2(-hs.x + 4, hs.y - 5), Vector2(-hs.x + 4, -2),
	])
	# Cork stopper
	draw_rect(Rect2(-8, -hs.y - 3, 16, 9), Color("#b57c4b"), true)
	draw_rect(Rect2(-8, -hs.y - 3, 16, 9), Color("#292033"), false, 1.5)
	draw_rect(neck, Color(0.95, 0.90, 0.88, 0.55), true)
	draw_colored_polygon(body, Color(0.96, 0.88, 0.88, 0.48))
	# Acidic crimson-rose liquid
	draw_colored_polygon(PackedVector2Array([
		Vector2(-hs.x + 7, 2), Vector2(hs.x - 7, 2),
		Vector2(hs.x - 7, hs.y - 5), Vector2(hs.x - 11, hs.y - 2),
		Vector2(-hs.x + 11, hs.y - 2), Vector2(-hs.x + 7, hs.y - 5),
	]), Color("#cf3f63"))
	draw_line(Vector2(-hs.x + 7, 2), Vector2(hs.x - 7, 2), Color("#ff9cb3"), 2.4)
	# Parchment label band
	draw_rect(Rect2(-15, 7, 30, 12), Color("#f6ecd0"), true)
	draw_rect(Rect2(-15, 7, 30, 12), Color("#7a4d28"), false, 1.2)
	draw_line(Vector2(-9, 13), Vector2(9, 13), Color("#b83556"), 2.0)
	# Curved glass shine & outline
	draw_line(Vector2(-15, 0), Vector2(-15, hs.y - 9), Color(1, 1, 1, 0.65), 3.0)
	draw_polyline(body + PackedVector2Array([body[0]]), Color("#2e1e26"), 2.3, true)
	draw_rect(neck, Color("#2e1e26"), false, 1.8)


func _draw_baking_soda_jar(hs: Vector2) -> void:
	# Textured wooden crate base tinted ceramic/teal with heaped white soda powder
	draw_texture_rect(TEX_CRATE, Rect2(-hs.x + 2, -hs.y + 8, vessel_size.x - 4, vessel_size.y - 8), false, Color(0.88, 0.96, 0.95, 1.0))
	# Teal cloth/ribbon band signifying base
	draw_rect(Rect2(-hs.x + 2, 0, vessel_size.x - 4, 14), Color("#2c8e86"), true)
	draw_rect(Rect2(-hs.x + 2, 0, vessel_size.x - 4, 14), Color("#1b4744"), false, 1.6)
	# Parchment badge
	draw_rect(Rect2(-12, 2, 24, 10), Color("#f6ecd0"), true)
	# Heaped white crystalline bicarbonate mound on top
	var mound := PackedVector2Array([
		Vector2(-hs.x + 4, -hs.y + 10), Vector2(-10, -hs.y + 1),
		Vector2(2, -hs.y - 2), Vector2(12, -hs.y + 2), Vector2(hs.x - 4, -hs.y + 10),
	])
	draw_colored_polygon(mound, Color("#f7fbfa"))
	draw_polyline(mound, Color("#2b4f4d"), 1.8, true)


func _draw_dirty_mix_vat(hs: Vector2) -> void:
	# Oak-and-iron workshop barrel vat with visible real layers
	var r := Rect2(-hs.x + 2, -hs.y + 4, vessel_size.x - 4, vessel_size.y - 4)
	draw_rect(r, Color(0.86, 0.92, 0.94, 0.45), true)
	var muddy := has_pebbles or has_iron or has_sand
	var liq_col := Color("#6b5a42") if muddy else (Color("#55a9c8") if water_mass > 0.05 else Color("#fff5e6"))
	var fill_h := (vessel_size.y - 12.0) * clampf(0.30 + water_mass * 0.56, 0.25, 0.86)
	var top_y := hs.y - 4.0 - fill_h
	draw_rect(Rect2(-hs.x + 5, top_y, vessel_size.x - 10, fill_h), liq_col, true)
	draw_line(Vector2(-hs.x + 5, top_y), Vector2(hs.x - 5, top_y), liq_col.lightened(0.32), 2.4)
	if has_sand:
		draw_rect(Rect2(-hs.x + 5, hs.y - 11, vessel_size.x - 10, 7), Color("#caa468"), true)
		for i in 5:
			draw_circle(Vector2(-15 + float(i) * 7.5, hs.y - 7), 1.8, Color("#8f6e3a"))
	if has_pebbles:
		for p in [Vector2(-11, 12), Vector2(3, 14), Vector2(13, 10)]:
			draw_circle(p, 5.4, Color("#6a7076"))
			draw_circle(p + Vector2(-1.5, -1.5), 2.0, Color("#a3aab0"))
	if has_iron:
		for p in [Vector2(-13, 1), Vector2(-2, 4), Vector2(10, -2), Vector2(14, 6)]:
			draw_circle(p, 2.8, Color("#1f232b"))
			draw_circle(p + Vector2(-0.8, -0.8), 1.0, Color("#737c8c"))
	if not muddy and water_mass > 0.05:
		for i in 5:
			var sx := -13.0 + float(i) * 6.5
			draw_circle(Vector2(sx, 2.0 + sin(_time * 2.4 + float(i)) * 3.0), 2.0, Color(1, 1, 1, 0.85))
	# Copper hoops & wood rim
	draw_rect(Rect2(-hs.x, -hs.y + 1, vessel_size.x, 7), Color("#8c4f2e"), true)
	draw_rect(Rect2(-hs.x, hs.y - 8, vessel_size.x, 5), Color("#46424a"), true)
	draw_rect(r, Color("#292033"), false, 2.2)
	draw_line(Vector2(-hs.x + 9, top_y + 4), Vector2(-hs.x + 9, hs.y - 12), Color(1, 1, 1, 0.45), 2.6)


func _draw_salt_crystal(hs: Vector2) -> void:
	# Brass dish with gleaming cubic salt crystal cluster
	draw_rect(Rect2(-hs.x + 4, hs.y - 10, vessel_size.x - 8, 10), Color("#b86b42"), true)
	draw_rect(Rect2(-hs.x + 4, hs.y - 10, vessel_size.x - 8, 10), Color("#292033"), false, 2.0)
	for spec in [
		[Vector2(-11, 6), 14.0], [Vector2(9, 4), 15.0],
		[Vector2(-1, -4), 18.0], [Vector2(-15, 13), 10.0], [Vector2(15, 12), 11.0],
	]:
		var p: Vector2 = spec[0]
		var s: float = spec[1]
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color("#f8fbff"), true)
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s * 0.4)), Color("#ffffff"), true)
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color("#8aa9ba"), false, 1.5)


func _draw() -> void:
	if consumed:
		return
	var hs := vessel_size * 0.5
	_draw_shadow(hs)
	match kind:
		Kind.ICE, Kind.WATER:
			_draw_ice_or_water(hs)
		Kind.VINEGAR:
			_draw_vinegar_bottle(hs)
		Kind.BAKING_SODA:
			_draw_baking_soda_jar(hs)
		Kind.DIRTY_MIX:
			_draw_dirty_mix_vat(hs)
		Kind.SALT_CRYSTAL:
			_draw_salt_crystal(hs)

	if _font != null and not Engine.is_editor_hint():
		var txt := get_active_label()
		var txt_col := Color("#fff5dc") if warning_timer <= 0.0 else Color("#fca5a5")
		var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, -hs.y - 30.0, w, 21.0)
		draw_rect(box, Color(0.08, 0.14, 0.18, 0.86), true)
		draw_rect(box, Color("#e3a842") if warning_timer <= 0.0 else Color("#f87171"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, -hs.y - 14.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 13, txt_col)
