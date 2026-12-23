@tool
class_name SeparatorStation
extends Area2D

const ChemVesselScript := preload("res://scripts/chem_vessel.gd")

enum Stage {
	SIEVE,
	MAGNET,
	CLOTH_FILTER,
	EVAPORATOR,
}

@export var stage: Stage = Stage.SIEVE
@export var target_basin_path: NodePath = NodePath("")

var sfx: Node = null
var _basin: Node = null
var _flash: float = 0.0
var _font: Font = null


func _ready() -> void:
	_font = ThemeDB.fallback_font
	if target_basin_path != NodePath("") and has_node(target_basin_path):
		_basin = get_node(target_basin_path)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not (body is ChemVesselScript):
		return
	var v: ChemVesselScript = body
	if v.consumed:
		return
	if v.kind != ChemVesselScript.Kind.DIRTY_MIX:
		return
	var acted := false
	match stage:
		Stage.SIEVE:
			if v.has_pebbles:
				v.has_pebbles = false
				acted = true
				v.flash_warning("فُصل الحصى ✓")
		Stage.MAGNET:
			if v.has_iron:
				v.has_iron = false
				acted = true
				v.flash_warning("جُذب الحديد ✓")
		Stage.CLOTH_FILTER:
			if v.has_sand:
				v.has_sand = false
				acted = true
				v.flash_warning("تصفّى الرمل وبقي الملح ذائباً!")
		Stage.EVAPORATOR:
			if v.has_pebbles or v.has_iron or v.has_sand:
				v.flash_warning("صفِّ المخلوط أولاً!")
			elif v.water_mass > 0.05:
				v.water_mass = 0.0
				v.kind = ChemVesselScript.Kind.SALT_CRYSTAL
				v.phase = "solid"
				v.amount = 1.0
				v.label_text = "ملح نقي"
				v.flash_warning("تبلور الملح ✓")
				acted = true
				if _basin != null and _basin.has_method("deposit_salt"):
					_basin.deposit_salt(v.salt_mass)
					v.consume_vessel()
	if acted:
		_flash = 0.8
		if sfx != null and sfx.has_method("play"):
			sfx.play("iron_hit" if stage == Stage.MAGNET else "splash", -7.0, 1.15)
		v.queue_redraw()
		queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.8)
		queue_redraw()


func _stage_title() -> String:
	match stage:
		Stage.SIEVE: return "غربال (حصى)"
		Stage.MAGNET: return "مغناطيس (حديد)"
		Stage.CLOTH_FILTER: return "مرشّح قماش (رمل)"
		Stage.EVAPORATOR: return "تبخير (ملح)"
	return ""


func _stage_color() -> Color:
	match stage:
		Stage.SIEVE: return Color("#a88b68")
		Stage.MAGNET: return Color("#c85250")
		Stage.CLOTH_FILTER: return Color("#d8d0bd")
		Stage.EVAPORATOR: return Color("#f27438")
	return Color("#b86b42")


const TEX_ROCK := preload("res://assets/river_rock.jpg")

func _draw() -> void:
	var c := _stage_color()
	# Dressed stone pillars & riveted copper header beam
	draw_texture_rect(TEX_ROCK, Rect2(-48.0, -100.0, 14.0, 100.0), false, Color(0.76, 0.70, 0.60, 1.0))
	draw_texture_rect(TEX_ROCK, Rect2(34.0, -100.0, 14.0, 100.0), false, Color(0.76, 0.70, 0.60, 1.0))
	draw_rect(Rect2(-48.0, -100.0, 14.0, 100.0), Color("#292033"), false, 2.0)
	draw_rect(Rect2(34.0, -100.0, 14.0, 100.0), Color("#292033"), false, 2.0)
	draw_rect(Rect2(-52.0, -112.0, 104.0, 18.0), c.lightened(_flash * 0.35), true)
	draw_rect(Rect2(-49.0, -109.0, 98.0, 4.0), Color(1, 1, 1, 0.25), true)
	draw_rect(Rect2(-52.0, -112.0, 104.0, 18.0), Color("#292033"), false, 2.2)
	for rx in [-42.0, 42.0]:
		draw_circle(Vector2(rx, -103.0), 2.5, Color("#f2cc6c"))

	match stage:
		Stage.SIEVE:
			# Woven brass mesh screen catching small stones
			for x in range(-28, 30, 10):
				draw_line(Vector2(x, -94), Vector2(x, -12), Color(0.78, 0.62, 0.34, 0.78), 2.2)
			for y in range(-86, -12, 16):
				draw_line(Vector2(-32, y), Vector2(32, y), Color(0.65, 0.50, 0.28, 0.58), 1.6)
			for p in [Vector2(-16, -24), Vector2(4, -38), Vector2(18, -22)]:
				draw_circle(p, 4.2, Color("#6b7076"))
		Stage.MAGNET:
			# Forged crimson-and-steel horseshoe magnet with metallic sheen
			draw_arc(Vector2(0, -68), 22.0, 0.0, PI, 20, Color("#b93b39"), 10.0, true)
			draw_arc(Vector2(0, -68), 22.0, 0.0, PI, 20, Color("#e87570"), 3.0, true)
			draw_rect(Rect2(-27, -75, 10, 12), Color("#dce2e6"))
			draw_rect(Rect2(17, -75, 10, 12), Color("#dce2e6"))
			draw_rect(Rect2(-27, -75, 10, 12), Color("#292033"), false, 1.5)
			draw_rect(Rect2(17, -75, 10, 12), Color("#292033"), false, 1.5)
			# Subtle magnetic field arcs
			draw_arc(Vector2(0, -56), 16.0, PI * 0.15, PI * 0.85, 12, Color(0.95, 0.85, 0.45, 0.45), 1.6, true)
		Stage.CLOTH_FILTER:
			# Pleated linen funnel cone inside a brass ring
			draw_colored_polygon(PackedVector2Array([
				Vector2(-30, -88), Vector2(30, -88), Vector2(5, -34), Vector2(-5, -34)
			]), Color("#f0e6d2"))
			draw_line(Vector2(-16, -88), Vector2(-2, -34), Color("#c2b398"), 2.0)
			draw_line(Vector2(0, -88), Vector2(0, -34), Color("#c2b398"), 2.0)
			draw_line(Vector2(16, -88), Vector2(2, -34), Color("#c2b398"), 2.0)
			draw_rect(Rect2(-34, -92, 68, 7), Color("#b86b42"), true)
			draw_rect(Rect2(-34, -92, 68, 7), Color("#292033"), false, 1.6)
		Stage.EVAPORATOR:
			# Copper brazier + glowing embers + rising vapor ring
			draw_rect(Rect2(-32, -12, 64, 12), Color("#b86b42"), true)
			draw_rect(Rect2(-32, -12, 64, 12), Color("#292033"), false, 2.0)
			for i in 5:
				var fx := -22.0 + float(i) * 11.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(fx - 6, -12), Vector2(fx, -26), Vector2(fx + 6, -12)
				]), Color("#f27438") if i % 2 == 0 else Color("#ffcf65"))
			draw_circle(Vector2(0, -56), 16.0 + _flash * 10.0, Color(1.0, 0.94, 0.80, 0.36 + _flash * 0.35))

	if _font != null and not Engine.is_editor_hint():
		var txt := _stage_title()
		var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 14.0
		var box := Rect2(-w * 0.5, -138.0, w, 21.0)
		draw_rect(box, Color(0.08, 0.14, 0.18, 0.88), true)
		draw_rect(box, Color("#e3a842"), false, 1.4)
		draw_string(_font, Vector2(-w * 0.5, -122.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("#fef08a"))
