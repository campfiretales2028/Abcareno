class_name ChemGuide
extends Node2D

@export_enum("CHEM_1", "CHEM_2", "CHEM_3") var level_mode: int = 0

var _time: float = 0.0
var _hud_layer: CanvasLayer = null
var _goal_label: Label = null
var _from_pos: Vector2 = Vector2.ZERO
var _to_pos: Vector2 = Vector2.ZERO
var _has_link: bool = false
var _beacon_pos: Vector2 = Vector2.ZERO
var _has_beacon: bool = false
var _current_goal_text: String = ""


func _ready() -> void:
	z_index = 20
	_build_goal_banner()


func _build_goal_banner() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -290.0
	panel.offset_top = -92.0
	panel.offset_right = 290.0
	panel.offset_bottom = -46.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.15, 0.19, 0.88)
	sb.border_color = Color("#f4c24d")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	_hud_layer.add_child(panel)

	_goal_label = Label.new()
	_goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal_label.text_direction = Control.TEXT_DIRECTION_RTL
	_goal_label.add_theme_font_size_override("font_size", 18)
	_goal_label.add_theme_color_override("font_color", Color("#fef08a"))
	panel.add_child(_goal_label)


func _set_target(goal: String, beacon: Vector2, from_p: Vector2 = Vector2.ZERO, to_p: Vector2 = Vector2.ZERO, show_link: bool = false) -> void:
	_current_goal_text = goal
	_beacon_pos = beacon
	_has_beacon = true
	_from_pos = from_p
	_to_pos = to_p
	_has_link = show_link
	if _goal_label != null and _goal_label.text != goal:
		_goal_label.text = goal


func _update_chem_1(p: Node) -> void:
	var player := p.get_node_or_null("Player") as Node2D
	var gate1 := p.get_node_or_null("SteamGate1")
	var gate2 := p.get_node_or_null("SteamGate2")
	var ice1 := p.get_node_or_null("IceBlock1") as Node2D
	var ice2 := p.get_node_or_null("IceBlock2") as Node2D
	var h1 := p.get_node_or_null("Hearth1") as Node2D
	var h2 := p.get_node_or_null("Hearth2") as Node2D
	var portal := p.get_node_or_null("ExitPortal") as Node2D
	if gate1 != null and not bool(gate1.get("is_open")):
		if ice1 != null and h1 != null and not bool(ice1.get("consumed")):
			if absf(ice1.global_position.x - h1.global_position.x) > 68.0:
				_set_target("الهدف 1/3: ادفع قالب الجليد نحو الموقد الشمسي", ice1.global_position + Vector2(0, -64), ice1.global_position, h1.global_position + Vector2(0, -24), true)
			else:
				_set_target("رائع! يغلي الماء ويتكثف في الحوض (%.0f%%)" % clampf(float(gate1.get("current_amount")) / 0.85 * 100.0, 0.0, 100.0), gate1.global_position + Vector2(0, -68), h1.global_position + Vector2(0, -28), gate1.global_position + Vector2(0, -18), true)
		return
	if gate2 != null and not bool(gate2.get("is_open")):
		if player != null and player.global_position.x < 1090.0:
			_set_target("اعبر البوابة المفتوحة نحو الموقد الثاني!", gate1.global_position + Vector2(160, -100))
		elif ice2 != null and h2 != null and not bool(ice2.get("consumed")):
			var pct := clampf(float(gate2.get("current_amount")) / 1.6 * 100.0, 0.0, 100.0)
			if absf(ice2.global_position.x - h2.global_position.x) > 68.0:
				_set_target("الهدف 2/3: ادفع الجليد للموقد مرتين لملء الحوض (%.0f%%)" % pct, ice2.global_position + Vector2(0, -64), ice2.global_position, h2.global_position + Vector2(0, -24), true)
			else:
				_set_target("يتكثف البخار في الحوض الثاني (%.0f%%)" % pct, gate2.global_position + Vector2(0, -68), h2.global_position + Vector2(0, -28), gate2.global_position + Vector2(0, -18), true)
		else:
			_set_target("الهدف 2/3: انتظر قالباً جديداً من الجليد ثم ادفعه للموقد", h2.global_position + Vector2(0, -64))
		return
	if portal != null:
		_set_target("الهدف 3/3: ادخل البوابة الذهبية لإكمال المرحلة!", portal.global_position + Vector2(0, -78))


func _update_chem_2(p: Node) -> void:
	var player := p.get_node_or_null("Player") as Node2D
	var b1 := p.get_node_or_null("AcidBasinGate1")
	var b2 := p.get_node_or_null("BaseBasinGate2")
	var soda1 := p.get_node_or_null("SodaJar1") as Node2D
	var vin2 := p.get_node_or_null("VinegarJar2") as Node2D
	var portal := p.get_node_or_null("ExitPortal") as Node2D
	if b1 != null and not bool(b1.get("is_open")):
		var ph1 := float(b1.get("current_ph"))
		if soda1 != null and not bool(soda1.get("consumed")):
			_set_target("الهدف 1/2: ادفع البيكربونات لمعادلة الحمض (pH %.0f ← 7)" % ph1, soda1.global_position + Vector2(0, -64), soda1.global_position, b1.global_position + Vector2(0, -18), true)
		else:
			_set_target("الهدف 1/2: انتظر البيكربونات ثم أضفها للحوض الوردي (pH %.0f)" % ph1, b1.global_position + Vector2(0, -68))
		return
	if b2 != null and not bool(b2.get("is_open")):
		if player != null and player.global_position.x < 1020.0:
			_set_target("ممتاز! اعبر البوابة نحو الحوض القاعدي الأخضر", b1.global_position + Vector2(200, -100))
		elif vin2 != null and not bool(vin2.get("consumed")):
			var ph2 := float(b2.get("current_ph"))
			_set_target("الهدف 2/2: ادفع الخل لمعادلة القاعدة (pH %.0f ← 7)" % ph2, vin2.global_position + Vector2(0, -64), vin2.global_position, b2.global_position + Vector2(0, -18), true)
		else:
			_set_target("الهدف 2/2: انتظر زجاجة الخل ثم أضفها للحوض الأخضر", b2.global_position + Vector2(0, -68))
		return
	if portal != null:
		_set_target("أحسنت! ادخل البوابة الذهبية لإكمال المرحلة!", portal.global_position + Vector2(0, -78))


func _update_chem_3(p: Node) -> void:
	var vat := p.get_node_or_null("DirtyMixVat") as Node2D
	var sieve := p.get_node_or_null("SieveStation") as Node2D
	var magnet := p.get_node_or_null("MagnetStation") as Node2D
	var cloth := p.get_node_or_null("ClothFilterStation") as Node2D
	var evap := p.get_node_or_null("EvaporatorStation") as Node2D
	var gate := p.get_node_or_null("SaltGate")
	var portal := p.get_node_or_null("ExitPortal") as Node2D
	if gate != null and bool(gate.get("is_open")):
		if portal != null:
			_set_target("الهدف الأخير: تبلور الملح النقي! ادخل البوابة", portal.global_position + Vector2(0, -78))
		return
	if vat == null:
		return
	if bool(vat.get("has_pebbles")) and sieve != null:
		_set_target("الهدف 1/4: ادفع الوعاء عبر الغربال لفصل الحصى", sieve.global_position + Vector2(0, -148), vat.global_position, sieve.global_position + Vector2(0, -36), true)
	elif bool(vat.get("has_iron")) and magnet != null:
		_set_target("الهدف 2/4: ادفعه نحو المغناطيس لجذب برادة الحديد", magnet.global_position + Vector2(0, -148), vat.global_position, magnet.global_position + Vector2(0, -36), true)
	elif bool(vat.get("has_sand")) and cloth != null:
		_set_target("الهدف 3/4: مرّره بالمرشّح القماشي لفصل الرمل", cloth.global_position + Vector2(0, -148), vat.global_position, cloth.global_position + Vector2(0, -36), true)
	elif evap != null:
		_set_target("الهدف 4/4: ادفع الماء المالح الصافي إلى المبخّر!", evap.global_position + Vector2(0, -148), vat.global_position, evap.global_position + Vector2(0, -36), true)


func _process(delta: float) -> void:
	_time += delta
	var p := get_parent()
	if p == null:
		return
	_has_beacon = false
	_has_link = false
	match level_mode:
		0: _update_chem_1(p)
		1: _update_chem_2(p)
		2: _update_chem_3(p)
	queue_redraw()


func _draw() -> void:
	if _has_link:
		var a := to_local(_from_pos)
		var b := to_local(_to_pos)
		draw_dashed_line(a, b, Color(1.0, 0.86, 0.32, 0.72), 4.0, 12.0)
		var dir := (b - a).normalized()
		if dir.length_squared() > 0.1:
			var t := fmod(_time * 0.85, 1.0)
			var mp := a.lerp(b, t)
			var perp := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([
				mp + dir * 12.0,
				mp - dir * 6.0 + perp * 8.0,
				mp - dir * 6.0 - perp * 8.0,
			]), Color("#fef08a"))
	if _has_beacon:
		var bp := to_local(_beacon_pos) + Vector2(0.0, sin(_time * 4.2) * 8.0)
		var pulse := 1.0 + sin(_time * 4.0) * 0.14
		draw_circle(bp, 18.0 * pulse, Color(1.0, 0.84, 0.30, 0.25))
		draw_colored_polygon(PackedVector2Array([
			bp + Vector2(0.0, 14.0),
			bp + Vector2(-13.0, -6.0),
			bp + Vector2(-5.0, -6.0),
			bp + Vector2(-5.0, -20.0),
			bp + Vector2(5.0, -20.0),
			bp + Vector2(5.0, -6.0),
			bp + Vector2(13.0, -6.0),
		]), Color("#ffcf4a"))
		draw_polyline(PackedVector2Array([
			bp + Vector2(0.0, 14.0), bp + Vector2(-13.0, -6.0), bp + Vector2(-5.0, -6.0),
			bp + Vector2(-5.0, -20.0), bp + Vector2(5.0, -20.0), bp + Vector2(5.0, -6.0),
			bp + Vector2(13.0, -6.0), bp + Vector2(0.0, 14.0),
		]), Color("#3d270a"), 2.0, true)
