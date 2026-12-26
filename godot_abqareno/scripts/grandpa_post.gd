@tool
class_name GrandpaPost
extends Area2D

const PORTRAIT := preload("res://assets/sprites/mentor/idle.png")

@export var mentor_path: NodePath = NodePath("../FlashbackMentor")
@export var label_text: String = "الجد حكيم"

var _time: float = 0.0
var _font: Font = null


func _ready() -> void:
	_font = ThemeDB.fallback_font
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and mentor_path != NodePath("") and has_node(mentor_path):
		var m := get_node(mentor_path)
		if m != null and m.has_method("replay_current"):
			m.replay_current()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# Soft warm ground shadow
	draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 28.0, Color(0.08, 0.06, 0.04, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Carved timber easel legs standing on the workshop floor
	draw_line(Vector2(-20, 26), Vector2(-6, -18), Color("#5c3a21"), 6.0)
	draw_line(Vector2(20, 26), Vector2(6, -18), Color("#5c3a21"), 6.0)
	draw_rect(Rect2(-24, 6, 48, 8), Color("#8c5530"), true)
	draw_rect(Rect2(-24, 6, 48, 8), Color("#292033"), false, 1.5)

	# Subtle warm pulsing lantern aura behind Grandpa Hakim
	var pulse := 1.0 + sin(_time * 2.6) * 0.08
	var cy := -24.0 + sin(_time * 2.0) * 1.5
	draw_circle(Vector2(0.0, cy), 42.0 * pulse, Color(1.0, 0.86, 0.42, 0.20))

	# Ornate brass cameo medallion holding Grandpa Hakim's real painted portrait
	draw_circle(Vector2(0.0, cy), 33.0, Color("#d89b38"))
	draw_circle(Vector2(0.0, cy), 29.0, Color("#f4e2b8"))
	if PORTRAIT != null:
		draw_texture_rect(PORTRAIT, Rect2(-26.0, cy - 26.0, 52.0, 52.0), false)
	draw_arc(Vector2(0.0, cy), 32.0, 0.0, TAU, 32, Color("#3f2710"), 2.4, true)
	draw_arc(Vector2(0.0, cy), 28.5, 0.0, TAU, 32, Color("#ffdf82"), 1.6, true)

	if _font != null and not Engine.is_editor_hint():
		var w := _font.get_string_size(tr(label_text), HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, cy - 58.0, w, 21.0)
		draw_rect(box, Color(0.10, 0.16, 0.20, 0.86), true)
		draw_rect(box, Color("#e3a842"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, cy - 42.0), tr(label_text), HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("#fef08a"))
