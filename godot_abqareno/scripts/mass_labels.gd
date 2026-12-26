extends Node2D

@export var bodies: Array[RigidBody2D]

const HEIGHT := 38.0
const WIDTH := 102.0
const GOLD := Color("#ffd46a")
const FONT_SIZE := 13
const INK := Color("#21313b")
const PAPER := Color("#fff3cd")
@export var extra_lift := 0.0
var badge := StyleBoxFlat.new()
var _last_sig: String = ""
var _check_accum: float = 0.0


func _ready() -> void:
	badge.bg_color = INK
	badge.border_color = PAPER
	badge.set_border_width_all(1)
	badge.set_corner_radius_all(6)
	queue_redraw()


func _process(delta: float) -> void:
	_check_accum += delta
	if _check_accum < 0.033:
		return
	_check_accum = 0.0
	var sig := ""
	for body in bodies:
		if not is_instance_valid(body) or not body.is_visible_in_tree():
			continue
		var p := body.global_position
		var v: Vector2 = body.momentum() if body.has_method("momentum") else body.mass * body.linear_velocity
		sig += "%d,%d,%d;" % [roundi(p.x), roundi(p.y), roundi(v.length())]
	if sig != _last_sig:
		_last_sig = sig
		queue_redraw()


func momentum_text(body: RigidBody2D) -> String:
	# Same game units as the barricade threshold.
	var value: Vector2 = body.momentum() if body.has_method("momentum") else body.mass * body.linear_velocity
	return LocaleManager.tr_pair("الدفعة %d", "Mom. %d") % roundi(value.length())


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var visible_bodies: Array[RigidBody2D] = []
	for body in bodies:
		if not is_instance_valid(body) or not body.is_visible_in_tree():
			continue
		visible_bodies.append(body)
	visible_bodies.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	var previous_right := -INF
	for body in visible_bodies:
		var shape := body.get_node("CollisionShape2D") as CollisionShape2D
		var top := to_local(shape.global_position)
		top.y -= shape.shape.get_rect().size.y * 0.5
		var kg: float = body.total_mass() if body.has_method("total_mass") else body.mass
		var caption := LocaleManager.tr_pair("تقيلة قوي", "Very heavy") if kg >= 10.0 else (LocaleManager.tr_pair("تقيلة", "Heavy") if kg >= 3.0 else LocaleManager.tr_pair("خفيفة", "Light"))
		var momentum := momentum_text(body)
		var size := Vector2(WIDTH, HEIGHT)
		var rect := Rect2(top - Vector2(size.x * 0.5, HEIGHT + 10.0 + extra_lift), size)
		# Spread neighboring tags left and right, keeping their pointers in order.
		for other in visible_bodies:
			var distance := other.global_position.x - body.global_position.x
			if distance > 0.0:
				rect.position.x -= maxf(0.0, size.x + 5.0 - distance) * 0.5
		rect.position.x = maxf(previous_right + 4.0, rect.position.x)
		previous_right = rect.end.x
		var anchor := Vector2(rect.get_center().x, rect.end.y)
		draw_line(anchor, top, INK, 3.0, true)
		draw_line(anchor, top, PAPER, 1.4, true)
		draw_circle(top, 2.0, PAPER)
		draw_style_box(badge, rect)
		draw_string(font, rect.position + Vector2(0, 15), caption, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, FONT_SIZE, PAPER)
		draw_string(font, rect.position + Vector2(0, 31), momentum, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, FONT_SIZE, GOLD, TextServer.JUSTIFICATION_NONE, LocaleManager.draw_dir())
