extends Node2D
## Sprites and contact positions share the 1672 x 941 workshop illustration.
const ART := preload("res://assets/conductors/series_workshop.png")
const HOT := Color("#ff951e")
const COOL := Color("#31dcff")
const BRASS := Color("#ffcf71")
const PANEL := Rect2(0, 565, 1280, 155)
const SOURCE := Rect2(0, 640, 1672, 280)
const PULSE_SECONDS := 0.45
const SPACING := 136.0
var travel := [0.0, 0.0]
var current := 0.0
var bolt := 0.0
var supply := Curve2D.new()
var return_wire := Curve2D.new()
@onready var guide = get_parent()

func _map(p: Vector2) -> Vector2:
	return PANEL.position + (p - SOURCE.position) * PANEL.size / SOURCE.size

func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Route along the two painted conductors and through both movable bridges.
	for point in [Vector2(110,730), Vector2(115,711), Vector2(136,703), Vector2(253,703),
			Vector2(277,710), Vector2(294,760), Vector2(314,774), Vector2(384,775),
			Vector2(397,755), Vector2(510,755), Vector2(522,775), Vector2(570,776),
			Vector2(672,801), Vector2(864,801), Vector2(995,775), Vector2(1043,775),
			Vector2(1054,755), Vector2(1172,755), Vector2(1182,775), Vector2(1318,775),
			Vector2(1371,766), Vector2(1401,739), Vector2(1411,700), Vector2(1411,640)]:
		supply.add_point(_map(point))
	supply.add_point(Vector2(1080, 438))
	return_wire.add_point(Vector2(1102, 438))
	for point in [Vector2(1439,640), Vector2(1439,777), Vector2(1429,819),
			Vector2(1407,844), Vector2(1376,857), Vector2(315,857), Vector2(283,851),
			Vector2(258,834), Vector2(246,786), Vector2(234,763), Vector2(215,758)]:
		return_wire.add_point(_map(point))

func advance(delta: float) -> bool:
	for i in 2:
		travel[i] = move_toward(travel[i], float(guide.pressed[i]), 11 * delta)
	var closed: bool = guide.pressed[0] and guide.pressed[1] and travel.min() >= 1.0
	if closed:
		current = fmod(current + delta, PULSE_SECONDS)
	else:
		current = 0
	if guide.latched:
		bolt = move_toward(bolt, 1.0, delta * 4.0)
	queue_redraw()
	return closed

func _draw() -> void:
	# Continue the masonry into the overscan on wide phones and tall tablets.
	draw_rect(Rect2(-1000,565,3280,700), Color("#271b16"))
	for x in [-1, 1]:
		draw_texture_rect_region(ART, Rect2(1280 if x > 0 else -680,565,680,155), Rect2(737,380,200,103), Color("#51362a"))
	draw_texture_rect_region(ART, PANEL, SOURCE)
	draw_texture_rect_region(ART, Rect2(0,720,1280,180), Rect2(0,881,1672,60), Color("#69534a"))
	for i in 2:
		_pad(i)
	_lock()
	if guide.powered:
		_flow(supply, HOT)
		_flow(return_wire, COOL)

func _pad(i: int) -> void:
	var x: float = guide.PADS[i]
	var amount: float = travel[i]
	var y := 542.0 - 18 * (1.0 - amount)
	# Replace the baked-in actuator with a piston, two real contacts and a moving bar.
	draw_texture_rect_region(ART, Rect2(x-69,565,138,58), Rect2(680,652,162,104))
	draw_texture_rect_region(ART, Rect2(x-67,623,134,27), Rect2(1025,744,176,49))
	var bar_y := 609.0 + 20 * amount
	draw_texture_rect_region(ART, Rect2(x-13, y+7,26,bar_y-y-7), Rect2(436,647,32,87))
	draw_texture_rect_region(ART, Rect2(x-58,bar_y-8,116,16), Rect2(1037,718,151,24))
	draw_rect(Rect2(x-86,553,172,12), Color("#251b16"))
	for side in [-1,1]:
		draw_texture_rect_region(ART, Rect2(x+side*49-16,y+11,32,565-y-11), Rect2(1017,600,47,38))
	# Trapezoid cropped to the brass plate silhouette, with no baked-in feet.
	var outline := PackedVector2Array([Vector2(982,578),Vector2(1017,543),Vector2(1207,543),
		Vector2(1242,578),Vector2(1242,599),Vector2(982,599)])
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in outline:
		vertices.append(Vector2(x+(p.x-1112)*0.69,y+(p.y-561)*0.53))
		uv.append(p/ART.get_size())
	draw_polygon(vertices, PackedColorArray([Color.WHITE]), uv, ART)
	if amount > 0:
		draw_line(Vector2(x-71,y+8), Vector2(x+71,y+8), Color(BRASS, amount*0.85), 3,true)
	if guide.selected:
		draw_arc(Vector2(x,y+4), 88 + 4*sin(guide._clock*5), PI, TAU, 48, BRASS, 3, true)

func _lock() -> void:
	for x in [1080,1102]:
		var orange: bool = x == 1080
		var start := Vector2(x,437)
		var end := Vector2(x,566)
		draw_line(start,end,Color("#201512"),13)
		draw_line(start,end,Color("#bb5012") if orange else Color("#1a4974"),9)
		draw_line(start-Vector2(2,0),end-Vector2(2,0),Color("#ffac5c") if orange else Color("#78afd5"),2)
		draw_texture_rect_region(ART, Rect2(x-7,501,14,9), Rect2(1400,639,22,17))
	# Fixed solenoid on the jamb. Only the keeper rises with the gate.
	var door_y: float = guide.door.position.y
	draw_texture_rect_region(ART,Rect2(1157,door_y-30,20,52),Rect2(1535,359,35,70))
	draw_rect(Rect2(1160,door_y-15,9,23), Color("#281e15"))
	draw_texture_rect_region(ART,Rect2(1114-45*bolt,418,55,11),Rect2(1487,386,64,17))
	draw_texture_rect_region(ART,Rect2(1041,383,81,62),Rect2(1398,350,98,92))
	if guide.powered:
		var pulse := 0.5+0.5*sin(TAU*current/PULSE_SECONDS)
		var center := Vector2(1081,414)
		_glow(center,HOT,40+pulse*8)
		for j in 9:
			var x := 1063.0 + 4.5*j
			draw_line(Vector2(x,398),Vector2(x,430),Color("#ffdc73",0.5+0.4*pulse),2.5,true)
		for side in [-1,1]:
			var angle := PI if side < 0 else 0.0
			for j in 3:
				draw_arc(center,46+j*7+pulse*3,angle-0.57,angle+0.57,18,Color(BRASS,0.8-j*0.19),2,true)
	if guide.latched:
		var lamp: Vector2 = guide.door.position + Vector2(-8,-100)
		_glow(lamp,Color.LIME_GREEN,23)
		draw_circle(lamp,8,Color("#92ff43"))
		draw_circle(lamp,3,Color.WHITE)

func _glow(pos: Vector2, color: Color, radius: float) -> void:
	for j in 5:
		draw_circle(pos,radius*(1.0-0.17*j),Color(color,0.075+j*0.03),true,-1.0,true)

func _flow(path: Curve2D, color: Color) -> void:
	var length := path.get_baked_length()
	draw_polyline(path.get_baked_points(),Color(color,0.16),11,true)
	draw_polyline(path.get_baked_points(),Color(color,0.62),3,true)
	var d := current / PULSE_SECONDS * SPACING
	while d < length:
		var head := path.sample_baked(d)
		_glow(head,color,20)
		for j in 6:
			var a := maxf(0,d-j*5)
			var b := maxf(0,a-5)
			if a > 0:
				draw_line(path.sample_baked(a),path.sample_baked(b),Color(color,1-j*0.14),7-j,true)
		draw_circle(head,3.3,Color.WHITE)
		var ahead := d + 25.0
		if ahead < length:
			var p := path.sample_baked(ahead)
			var dir := (p - path.sample_baked(ahead-6)).normalized()
			draw_polyline(PackedVector2Array([p-dir*6+dir.orthogonal()*6,p,p-dir*6-dir.orthogonal()*6]),color,2.5,true)
		d += SPACING
