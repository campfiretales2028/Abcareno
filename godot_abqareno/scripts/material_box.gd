class_name MaterialBox
extends RigidBody2D
## Pushable/pullable box whose material decides whether current passes.
## Sprite (with its own collision) rests in the world; label sign is drawn
## on the floor in front of the box, like the concept art.

@export_enum("wood", "metal", "rubber") var material_kind: String = "wood"
@export var label_text: String = "خشب"
@export var conducts: bool = false

var sfx: Node = null
var _font: Font = null
var _impact_cooldown: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _had_prev_vel: bool = false
var _spawn_grace: float = 0.5


func _ready() -> void:
	_font = ThemeDB.fallback_font
	add_to_group("material_boxes")
	queue_redraw()


func _physics_process(delta: float) -> void:
	_spawn_grace = maxf(0.0, _spawn_grace - delta)
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if sleeping:
		_had_prev_vel = false
		return
	var dv := (linear_velocity - (_prev_vel + get_gravity() * delta)).length()
	if _had_prev_vel and _spawn_grace <= 0.0 and _impact_cooldown <= 0.0 and get_contact_count() > 0 and dv > 150.0:
		_impact_cooldown = 0.35
		if sfx != null and sfx.has_method("play_at"):
			var snd := "iron_hit" if material_kind == "metal" else ("dull_thud" if material_kind == "rubber" else "wood_hit")
			sfx.play_at(snd, global_position, -10.0, randf_range(0.94, 1.06))
	if get_contact_count() > 0 and sfx != null and sfx.has_method("set_loop_target_at"):
		var h_spd := absf(linear_velocity.x)
		if h_spd > 26.0 and absf(linear_velocity.y) < 120.0:
			var intensity := clampf((h_spd - 26.0) / 170.0, 0.0, 1.0)
			var channel := "scrape_iron" if material_kind == "metal" else "scrape_wood"
			sfx.set_loop_target_at(channel, global_position, intensity, lerpf(0.9, 1.1, intensity))
	_prev_vel = linear_velocity
	_had_prev_vel = true


func _draw() -> void:
	# Contact shadow so the box rests on the stone floor.
	draw_set_transform(Vector2(0.0, 30.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, 36.0, Color(0.05, 0.04, 0.03, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _font == null:
		return
	# Small wooden name sign on the floor in front of the box.
	var w := _font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x + 22.0
	var box := Rect2(-w * 0.5, 36.0, w, 24.0)
	draw_rect(box, Color("#6b4226"), true)
	draw_rect(box, Color("#3f2710"), false, 1.6)
	draw_string(_font, Vector2(-w * 0.5, 53.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color("#fef3c7"))
