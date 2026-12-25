extends Node2D
## Sprites and contact positions share the 1672 x 941 workshop illustration.
const ART := preload("res://assets/conductors/series_workshop.png")
const HOT := Color("#ff951e")
const COOL := Color("#31dcff")
const BRASS := Color("#ffcf71")
const PULSE_SECONDS := 0.45
const SPACING := 136.0
var travel := [0.0, 0.0, 0.0]
var current := 0.0
var bolts := [0.0, 0.0]
var stage := -1
var supply := Curve2D.new()
var return_wire := Curve2D.new()
@onready var guide = get_parent()

func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _route() -> void:
	stage = guide.stage
	var x := 102.0
	var lock_x: float = (guide.first_gate if stage == 0 else guide.door).position.x - 85
	supply.clear_points()
	return_wire.clear_points()
	supply.add_point(Vector2(x-24,651))
	if stage == 1:
		supply.add_point(Vector2(78,640))
		supply.add_point(Vector2(170,640))
		supply.add_point(Vector2(188,670))
		supply.add_point(Vector2(325,670))
	for p in [Vector2(342 if stage == 1 else x-24,640),Vector2(lock_x,640),Vector2(lock_x,438)]:
		supply.add_point(p)
	for p in [Vector2(lock_x+22,438),Vector2(lock_x+22,693),Vector2(x+45,693),Vector2(x+45,662),Vector2(x+22,662)]:
		return_wire.add_point(p)

func advance(delta: float) -> bool:
	if stage != guide.stage:
		_route()
	for i in travel.size():
		travel[i] = move_toward(travel[i], float(guide.pressed[i]), 11 * delta)
	var g1_closed: bool = travel[0] == 1 and travel[1] == 1
	var g2_closed: bool = travel[1] == 1 and travel[2] == 1
	var closed: bool = g1_closed or g2_closed
	current = fmod(current + delta, PULSE_SECONDS) if closed else 0.0
	bolts[0] = move_toward(bolts[0], 1.0 if g1_closed else 0.0, delta * 3.5)
	bolts[1] = move_toward(bolts[1], 1.0 if (g2_closed or guide.latched or guide.salim_escaping) else 0.0, delta * 3.5)
	queue_redraw()
	return closed

func _draw() -> void:
	if stage < 0:
		return
	draw_rect(Rect2(-1000,565,3280,700), Color("#271b16"))
	for i in range(-3,10):
		draw_texture_rect_region(ART, Rect2(i*188,565,188,175), Rect2(680,650,162,115), Color("#b29b85"))
	for i in 2:
		var gate = guide.first_gate if i == 0 else guide.door
		draw_set_transform(Vector2(gate.position.x-1165,0))
		var lock_live: bool = guide.gate1_powered if i == 0 else guide.gate2_powered
		_lock(gate.position.y, bolts[i], lock_live)
	draw_set_transform(Vector2.ZERO)
	for path in [supply,return_wire]:
		var points: PackedVector2Array = path.get_baked_points()
		draw_polyline(points,Color("#231514"),12,true)
		draw_polyline(points,Color("#b54c17") if path == supply else Color("#285980"),8,true)
		draw_polyline(points,Color(1,0.84,0.65,0.35),2,true)
	var x := 102.0
	draw_texture_rect_region(ART, Rect2(x-45,649,90,65), Rect2(67,725,175,159))
	for i in travel.size():
		_pad(i)
	if guide.powered:
		_flow(supply, HOT)
		_flow(return_wire, COOL)

func _pad(i: int) -> void:
	var x: float = guide.PADS[i]
	var amount: float = travel[i]
	var y := 542.0 - 18 * (1.0 - amount)
	# Replace the baked-in actuator with a piston, two real contacts and a moving bar.
	var active := stage == 2 or i == stage or i == stage + 1
	if active:
		draw_rect(Rect2(x-51,632,102,16), Color("#30201b"))
		for side in [-1,1]:
			draw_circle(Vector2(x+side*51,640),9,BRASS)
			draw_circle(Vector2(x+side*51,640),5,Color("#975124"))
	var bar_y := 614.0 + 20 * amount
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
	var badge := Vector2(x,589)
	draw_circle(badge,18,Color("#261a17"))
	draw_arc(badge,17,0,TAU,32, BRASS if active else Color.DIM_GRAY,2,true)
	draw_string(ThemeDB.fallback_font,badge+Vector2(-14,7),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,28,20,Color("#65ffde") if amount == 1 else Color.WHITE)
	if guide.selected and active:
		draw_arc(Vector2(x,y+4), 88 + 4*sin(guide._clock*5), PI, TAU, 48, BRASS, 3, true)

func _lock(door_y: float, bolt: float, live: bool) -> void:
	if door_y > 140:
		for x in [1133,1197]:
			draw_line(Vector2(x,0),Vector2(x,door_y-96),Color("#322117"),8)
			for y in range(0,int(door_y)-99,12):
				draw_arc(Vector2(x,y),4,0,TAU,10,Color("#ae7a42"),2,true)
	for x in [1080,1102]:
		var orange: bool = x == 1080
		var start := Vector2(x,437)
		var end := Vector2(x,566)
		draw_line(start,end,Color("#201512"),13)
		draw_line(start,end,Color("#bb5012") if orange else Color("#1a4974"),9)
		draw_line(start-Vector2(2,0),end-Vector2(2,0),Color("#ffac5c") if orange else Color("#78afd5"),2)
		draw_texture_rect_region(ART, Rect2(x-7,501,14,9), Rect2(1400,639,22,17))
	# Fixed solenoid on the jamb. Only the keeper rises with the gate.
	draw_texture_rect_region(ART,Rect2(1157,door_y-30,20,52),Rect2(1535,359,35,70))
	draw_rect(Rect2(1160,door_y-15,9,23), Color("#281e15"))
	draw_texture_rect_region(ART,Rect2(1114-45*bolt,418,55,11),Rect2(1487,386,64,17))
	draw_texture_rect_region(ART,Rect2(1041,383,81,62),Rect2(1398,350,98,92))
	if live:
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
	if bolt == 1:
		var lamp := Vector2(1157,door_y-100)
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
