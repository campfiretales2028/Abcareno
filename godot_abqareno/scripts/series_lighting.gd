extends Node2D

# The Cycles pass is registered to the fixed workshop camera, including overscan.
# Multiplying after the sprites preserves Ali's existing idle and blink shader.
const LIGHT_MAP: Texture2D = preload("res://assets/conductors/workshop_light.png")
@onready var guide = $"../SeriesGuide"
@onready var ali: AbqarenoPlayer = $"../Player"
@onready var salim = $"../Salim"
var coil: PointLight2D
var pads: Array[PointLight2D] = []

func _ready() -> void:
	z_index = 3
	var pass_sprite := Sprite2D.new()
	pass_sprite.texture = LIGHT_MAP
	pass_sprite.position = Vector2(640,360)
	pass_sprite.scale = Vector2(2.5,2.5)
	pass_sprite.z_index = 12
	var multiply := ShaderMaterial.new()
	multiply.shader = preload("res://scripts/series_light.gdshader")
	pass_sprite.material = multiply
	add_child(pass_sprite)

	var falloff := GradientTexture2D.new()
	falloff.width = 256
	falloff.height = 256
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1, 0.5)
	falloff.gradient = Gradient.new()
	falloff.gradient.offsets = PackedFloat32Array([0, 0.45, 1])
	falloff.gradient.colors = PackedColorArray([Color.WHITE, Color(0.42,0.42,0.42), Color.BLACK])
	# Reflected light on faces at the shaded entrance. Both actors sample it.
	ali.get_node("AnimatedSprite2D").light_mask = 3
	salim.light_mask = 3
	var fill := _light(falloff, Vector2(220,415), 3.2)
	fill.range_item_cull_mask = 2
	fill.color = Color("#ffdfbf")
	fill.energy = 0.31
	coil = _light(falloff, Vector2(1081,414), 2.6)
	for x in guide.PADS:
		pads.append(_light(falloff, Vector2(x,548), 1.35))

func _light(texture: Texture2D, center: Vector2, diameter: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.position = center
	light.texture = texture
	light.texture_scale = diameter
	light.color = Color("#ffbd6d")
	light.energy = 0
	light.range_z_max = 10
	add_child(light)
	return light

func _process(delta: float) -> void:
	var power := 0.64 + 0.09 * sin(TAU * guide.circuit.current / guide.circuit.PULSE_SECONDS)
	coil.position.x = guide.first_gate.position.x - 84 if guide.stage == 0 else 1081
	coil.energy = move_toward(coil.energy, power if guide.powered else 0.0, delta * 6)
	var bounce := 0.0
	for i in pads.size():
		pads[i].energy = guide.circuit.travel[i] * (0.32 if guide.powered else 0.1)
		var distance := absf(ali.position.x - pads[i].position.x)
		bounce += pads[i].energy * (1.0 - smoothstep(45.0, 112.0, distance)) * 0.65
	ali.pose_material.set_shader_parameter("bounce", bounce)
	queue_redraw()

func _draw() -> void:
	# Soft cast shadows point away from the daylight in the arch.
	for x in [ali.position.x, salim.feet.x]:
		var offset := clampf((x - 805.0) * 0.10, -54, 54)
		for i in 4:
			draw_set_transform(Vector2(x + offset * 0.5, 545 + i), 0, Vector2(25 + absf(offset)*0.55 + i*3, 4+i))
			draw_circle(Vector2.ZERO, 1, Color(0.09,0.045,0.025,0.065))
