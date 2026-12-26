@tool
extends Node2D

signal activated(spawn_pos: Vector2, hint_text: String)

enum Reach { LOGS, LOCK, FERRY, ARCH }
@export var kind: Reach
const TITLES := ["Log Bridge", "Mill Lock", "Rope Ferry", "Low Arch"]
const Handline := preload("res://scripts/handline.gd")
const HINTS := [
	"Push both rafts, then crouch on each raft to pull the bank rope.",
	"Crouch at a handle to choose a block. Room for two blocks to raise water 24 cm.",
	"Choose a weight by pulling the handle, then push it off the ferry bow to tension the cable.",
	"Choose a load and push it onto the raft. Crouch to pull the rope under the arch.",
]
const HELP := [
	"Jumping needs a running start. Pull the rope until the rear tether draws tight.",
	"A submerged body displaces its own volume. Compare sizes, not weight alone.",
	"Each load is 2 liters. Subtract the weight of 2 L of water from the load's weight.",
	"A light load will not lower the deck enough. A heavy one will sink it.",
]
const RATIO := 3.6
const RESISTANCE := 205.0
var line: Handline
var stock: Array[PhysicsCrate] = []
var chosen: Array[PhysicsCrate] = []
var active_handle := -1
var held := false
var feedback := ""
var cable_start := 0.0
var cable_travel := 0.0
var cable_speed := 0.0
var latched := false
var sfx: SfxManager
var active := false
var solved := false
var resetting := false
var elapsed := 0.0
var released := false
var arrived := false
var opening := 0.0
var lift := 0.0
var loaded := false
var initial_surface := 0.0
@onready var river := $River as WaterZone
@onready var raft := $Raft as PhysicsCrate

func _ready() -> void:
	initial_surface = river.position.y - river.get_zone_size().y / 2.0
	queue_redraw()
	if not Engine.is_editor_hint() and kind in [Reach.LOGS,Reach.ARCH]:
		line = Handline.new()
		var span := river.get_zone_size().x
		line.left = Vector2(river.position.x-span/2-12,434)
		line.right = Vector2(river.position.x+span/2+12,434)
		line.stops.assign([630.0,890.0] if kind == Reach.LOGS else [1080.0])
		add_child(line)
	match kind:
		Reach.LOCK:
			stock.assign([$BlockA,$Iron,$BlockB])
		Reach.FERRY:
			stock.assign([$Wood,$Weight,$Stone])
		Reach.ARCH:
			stock.assign([$Ballast,$Lead,$Light])

func _handle(box: PhysicsCrate) -> float:
	return box.position.x - box.get_box_size().x*0.5 - 21.0

func _select(player: AbqarenoPlayer, px: float) -> void:
	active_handle = -1
	var down := player.is_crouching
	if player.is_on_floor() and not player.is_dead:
		for i in stock.size():
			var box := stock[i]
			if box in chosen or absf(_handle(box)-px) > 18:
				continue
			active_handle = i
			if down and not held:
				if chosen.size() >= (2 if kind == Reach.LOCK else 1):
					feedback = "Load full • Retry to change it"
				elif not chosen.is_empty() and chosen.back().position.y < 490:
					feedback = "Push the first block into the basin"
				else:
					feedback = ""
					chosen.append(box)
					box.collision_layer = 4
					box.collision_mask = 5
					if kind == Reach.FERRY:
						box.add_to_group("loose_cargo")
					box.freeze = false
					box.sleeping = false
					_clunk()
			break
	held = down

func retry_river() -> bool:
	if not active or solved:
		return false
	if not resetting:
		resetting = true
		_reset_reach.call_deferred()
	return true

func _reset_reach() -> void:
	var level := get_parent()
	var fresh := (load(scene_file_path) as PackedScene).instantiate() as Node2D
	fresh.position = position
	fresh.name = name
	var index := get_index()
	level.get_node("Player").return_to_bank(global_position + Vector2(42,417))
	level.remove_child(self)
	level.add_child(fresh)
	level.move_child(fresh,index)
	level._wire_scene_nodes(fresh)

	level.get_node("Camera2D").snap_to_target()
	queue_free()

func _clunk() -> void:
	if sfx:
		sfx.play_at("lever_clunk", raft.global_position, -4.0)

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint() or resetting:
		return
	var player := get_node("../Player") as AbqarenoPlayer
	var pos := to_local(player.global_position)
	if not active:
		if pos.x < -65.0 or player.is_dead:
			return
		active = true
		var cam := get_node("../Camera2D") as CinematicCamera2D
		cam.base_zoom = Vector2.ONE * 1.12
		cam.vertical_composition_offset = 14.0
		activated.emit(global_position + Vector2(42,417),HINTS[kind])
	if not solved:
		elapsed += dt
		if elapsed >= 22:
			activated.emit(global_position + Vector2(42,417),HELP[kind])
			elapsed = -10000
		var finish_x: float = $Shore.position.x - $Shore/CollisionShape2D.shape.size.x / 2.0 + 20
		if kind == Reach.LOCK:
			finish_x = $Gate.position.x + 24
		if pos.x > finish_x and player.is_on_floor() and not player.is_dead:
			solved = true
			activated.emit(player.global_position, "Well done! Continue along the bank.")
	if not solved:
		_select(player,pos.x)
	if solved and pos.x > $Shore.position.x + 800:
		return
	match kind:
		Reach.LOGS:
			line.pull($NearRaft,player,630.0,$NearRaft.position.x > 490)
			line.pull(raft,player,890.0,raft.position.x > 490)
		Reach.LOCK:
			_update_lock(dt)
		Reach.FERRY:
			_update_ferry(dt,player)
		Reach.ARCH:
			_update_arch(dt, player)
	queue_redraw()

func _update_lock(dt: float) -> void:
	# Both banks and the bed are fixed. Count only the submerged cross-section
	# inside the basin. All offered blocks are denser than water.
	var displaced := 0.0
	var span := river.get_zone_size().x
	var left := river.position.x - span/2
	var sunk := 0
	for block in chosen:
		var size := block.get_box_size()
		var width := clampf(block.position.x + size.x/2 - left,0,size.x)
		var depth := clampf(block.position.y + size.y/2 - initial_surface + lift,0,size.y)
		displaced += width * depth
		if is_equal_approx(depth,size.y):
			sunk += 1
	lift = displaced / span
	river.set_surface(initial_surface-lift,710.0)
	if not released and lift >= 24.0:
		released = true
		feedback = ""
		_clunk()
	elif not released and sunk == 2:
		feedback = "Displaced volume too small • Retry with a larger block"
	# The float releases a pawl. A pre-raised counterweight then falls.
	if released:
		$Gate.position.y = move_toward($Gate.position.y,125,dt*110.0)

func _update_ferry(dt: float, player: AbqarenoPlayer) -> void:
	if not latched:
		# Dock cleat holds the ferry while the passenger loads the drop cage.
		raft.linear_velocity.x = clampf((357.0-raft.position.x)*25.0,-25.0,25.0)
		if chosen.is_empty():
			return
		var weight := chosen[0]
		if weight.position.x > 462 and weight.position.y > 475 and weight.density < 1.0:
			feedback = "Wood floats • Retry"
		if weight.position.y < 539 or weight.position.x < 462:
			return
		latched = true
		cable_start = weight.position.y
		weight.freeze = true
		weight.collision_layer = 0
		weight.collision_mask = 0
		_clunk()
	var block := chosen[0]
	# The submerged mass drives a geared drum. Reflect its inertia and net
	# weight through the drum, accounting for buoyancy, friction and water drag.
	var pull := block.mass * 980.0 * (1.0 - 1.0/block.density) / RATIO
	var load := raft.mass + block.mass/(RATIO*RATIO)
	if player._floor_body == raft:
		load += player.PLAYER_MASS
	if pull <= RESISTANCE:
		feedback = "Pull force cannot overcome friction • Retry"
		return
	released = true
	var travel_limit := minf(520.0,(678.0-cable_start)*RATIO)
	var force := pull - RESISTANCE - 0.037*cable_speed*cable_speed
	cable_speed = minf(cable_speed + dt*force/load,(travel_limit-cable_travel)/dt)
	cable_speed = maxf(0.0,cable_speed)
	raft.linear_velocity.x = cable_speed
	cable_travel = minf(travel_limit, cable_travel+cable_speed*dt)
	block.position.y = cable_start + cable_travel/RATIO
	arrived = cable_travel >= travel_limit-0.1

func _update_arch(dt: float, player: AbqarenoPlayer) -> void:
	if chosen.is_empty():
		raft.linear_velocity.x = 0.0
		return
	var box := chosen[0]
	loaded = raft in box.get_colliding_bodies()
	var aboard := player._floor_body == raft or player._floor_body == box
	if not released:
		raft.linear_velocity.x = 0.0
		if loaded and aboard:
			var draft := raft.get_box_size().y * raft.density * (raft.mass+box.mass+player.PLAYER_MASS)/raft.mass
			var clearance := initial_surface - (raft.get_box_size().y - draft) - 438.0
			if clearance < 33:
				feedback = "Deck too high for the arch • Swap the load"
			elif draft > raft.get_box_size().y-10:
				feedback = "Not enough freeboard above water • Lighten the load"
			elif player.is_crouching:
				released = true
				_clunk()
		return
	if not arrived:
		line.pull(raft,player,1080,true)
		if not player.is_crouching and raft.position.x > 490:
			feedback = "Keep crouching to pull the rope"
		else:
			feedback = ""
		arrived = raft.position.x >= 1079
	if arrived:
		raft.linear_velocity.x = 0.0
		feedback = ""
		# The rising empty deck trips the latch. Gravity lowers the gangway.
		if opening > 0 or (box.position.y > 540 and raft.position.y < 503):
			if opening == 0: _clunk()
			opening = minf(1.0,opening + dt*0.9)
			var angle := (1.0 - smoothstep(0.0,1.0,opening)) * PI * 0.5
			var center := Vector2(1489,448) + Vector2(-141,9).rotated(angle)
			$Gangway.transform = Transform2D(angle,center)

const INK := Color("#193537")
const PAPER := Color("#fff0c4")
const GOLD := Color("#ffcc64")
const WOOD := Color("#955030")
const LEAF := Color("#52804b")

func _timber(a: Vector2,b: Vector2,width := 11.0) -> void:
	draw_line(a,b,INK,width+3,true)
	draw_line(a,b,WOOD,width,true)
	var d := (b-a).normalized().orthogonal()*width*0.32
	draw_line(a+d,b+d,Color("#e39f56"),2,true)
	for end in [a,b]:
		draw_circle(end,2.6,INK)
		draw_circle(end-Vector2(0.4,0.6),1.4,GOLD)

func _rope(a: Vector2,b: Vector2) -> void:
	draw_line(a,b,INK,4.0,true)
	draw_line(a,b,Color("#e7bf76"),1.8,true)

func _pulley(hub: Vector2, radius: float, phase: float) -> void:
	draw_circle(hub,radius,INK)
	draw_circle(hub,radius-3,WOOD)
	draw_circle(hub,radius-7,Color("#472f28"))
	for i in 4:
		var spoke := Vector2.from_angle(phase+i*PI/4)*(radius-5)
		draw_line(hub-spoke,hub+spoke,Color("#d09955"),3,true)
	draw_circle(hub,4,GOLD)

func _plaque(center: Vector2, caption: String, width: float, color := PAPER) -> void:
	var left := center - Vector2(width*0.5,15)
	draw_rect(Rect2(left,Vector2(width,30)),INK)
	draw_rect(Rect2(left,Vector2(width,30)),Color("#cd9950"),false,1.5)
	draw_string(ThemeDB.fallback_font,left+Vector2(0,20),caption,HORIZONTAL_ALIGNMENT_CENTER,width,15,color)

func _reeds(at: Vector2) -> void:
	for i in 8:
		var root := at+Vector2(i*3,0)
		var stem := root+Vector2(2*i-7,-19-absf(sin(i*1.4))*29)
		draw_line(root,stem,LEAF,3,true)
		draw_line(root,root+Vector2(14-i*4,-18),Color("#92a647"),3,true)
		if i%3 == 0:
			draw_line(stem,stem-Vector2(0,10),Color("#8b4935"),5,true)

func _draw_rack(span: float) -> void:
	_timber(Vector2(-8,448),Vector2(-8,190))
	_timber(Vector2(span,448),Vector2(span,190))
	_timber(Vector2(-15,194),Vector2(span+8,194))
	_plaque(Vector2(span+122,208),TITLES[kind],184)
	for i in stock.size():
		var box := stock[i]
		if box in chosen:
			continue
		var x := box.position.x
		var handle := Vector2(_handle(box),396)
		var tint := GOLD if active_handle == i else PAPER
		_rope(Vector2(handle.x,194),handle)
		_rope(Vector2(x,194),box.position)
		_pulley(Vector2(handle.x,194),10,0)
		draw_circle(handle,10,INK)
		draw_arc(handle,8,0,TAU,24,tint,4,true)
		if active_handle == i:
			_plaque(Vector2(handle.x,356),"Crouch",56,GOLD)
		var label := "%.1f kg" % box.mass
		if kind == Reach.LOCK:
			var size := box.get_box_size()
			label += "  %.1f L" % (size.x*size.y*0.0005)
		_plaque(Vector2(x,225),label,106 if kind == Reach.LOCK else 73,tint)

func _draw() -> void:
	if not is_node_ready():
		return
	var bank_end := river.position.x-river.get_zone_size().x*0.5
	var far := bank_end+river.get_zone_size().x
	_reeds(Vector2(bank_end-30,448))
	_reeds(Vector2(far+5,448))
	if kind != Reach.LOGS:
		_draw_rack(bank_end-5)
	if feedback != "":
		_plaque(Vector2(bank_end+105,333),feedback,338,GOLD)
	match kind:
		Reach.LOGS:
			_plaque(Vector2(200,295),TITLES[kind],160)
			_plaque(Vector2(760,365),"Crouch on the raft to pull the rope",220,GOLD)
		Reach.LOCK:
			var gauge := 747
			_timber(Vector2(gauge,461),Vector2(gauge,617),15)
			for i in 10:
				var point := Vector2(gauge-7,initial_surface-i*5)
				draw_line(point,point+Vector2(10 if i%2==0 else 5,0),PAPER,1.5)
			draw_line(Vector2(gauge-19,502),Vector2(gauge+21,502),GOLD,5)
			var float_y := initial_surface-lift
			_rope(Vector2(gauge,float_y),Vector2(gauge,295))
			_rope(Vector2(gauge,295),Vector2(904,180))
			draw_rect(Rect2(gauge-17,float_y-8,34,12), Color("#db5834"))
			_pulley(Vector2(gauge,295),16,lift*0.05)
			_pulley(Vector2(904,180),34,(310-$Gate.position.y)/34)
			for x in [880,928]:
				_timber(Vector2(x,448),Vector2(x,159),14)
			_timber(Vector2(870,158),Vector2(999,158))
			var drop: float = 310 - $Gate.position.y
			_rope(Vector2(905,180),Vector2(985,180))
			_rope(Vector2(985,180),Vector2(985,211+drop))
			_pulley(Vector2(985,180),16,drop/16)
			draw_rect(Rect2(969,211+drop,32,39),INK)
			draw_rect(Rect2(972,215+drop,26,28),Color("#748486"))
			var foot: float = $Gate.position.y + 140.0
			for i in 14:
				var y := foot-i*20-10
				if y>190:
					_timber(Vector2(884,y),Vector2(924,y),18)
			_plaque(Vector2(588,330),"%d cm   •   Target 24 cm" % roundi(lift),205,GOLD)
		Reach.FERRY:
			var hub := Vector2(524,277)
			_timber(hub,Vector2(524,710),15)
			_timber(Vector2(998,448),Vector2(998,276))
			var cage := Vector2(535,568)
			if latched:
				cage = chosen[0].position + Vector2(0,29)
			_timber(cage-Vector2(52,0),cage+Vector2(52,0),6)
			for side in [-52,52]:
				_rope(hub+Vector2(10,0),cage+Vector2(side,0))
			_rope(hub-Vector2(0,36),Vector2(998,258))
			_rope(Vector2(1016,276),raft.position+Vector2(100,-36))
			_pulley(hub,36,cable_travel/36)
			_pulley(hub,10,cable_travel/36)
			_pulley(Vector2(998,276),18,raft.position.x/18)
			_plaque(Vector2(560,209),"Each weight is 2 liters",174,GOLD)
		Reach.ARCH:
			_draw_viaduct()
			_timber(Vector2(1490,448),Vector2(1490,257),14)
			_pulley(Vector2(1489,448),16,opening*PI/2)
			draw_set_transform($Gangway.position,$Gangway.rotation)
			_timber(Vector2(-141,0),Vector2(141,0),16)
			for i in 13:
				draw_line(Vector2(i*22-132,-9),Vector2(i*22-132,9),INK,2)
			draw_set_transform(Vector2.ZERO)
			if arrived and opening == 0.0:
				_plaque(Vector2(1110,334),"Push the weight into the water",182,GOLD)
			elif not loaded and not released and feedback.is_empty():
				_plaque(Vector2(414,367),"Load lowers the raft",175,GOLD)


func _stone_row(x: float, y: float, width: float, height: float, row: int) -> void:
	var cursor := 0.0
	var stone := 0
	while cursor < width:
		var span := minf(width-cursor, 29 if row%2 and stone==0 else 53)
		var pos := Vector2(x+cursor,y)
		var shade := Color("#84765b").lightened(0.06*((row+stone*2)%4))
		draw_rect(Rect2(pos,Vector2(span,height)),INK)
		draw_rect(Rect2(pos+Vector2.ONE,Vector2(span-2,height-2)),shade)
		draw_line(pos+Vector2(2,2),pos+Vector2(span-2,2),Color("#d6bc8c"),2)
		draw_line(pos+Vector2(2,height-3),pos+Vector2(span-2,height-3),Color("#635942"),3)
		cursor += span
		stone += 1


func _draw_viaduct() -> void:
	# The piers are on the far side of the channel, behind the sailing lane.
	for x in [580,724]:
		for i in 11:
			_stone_row(x,438+i*25,30,25,i*2)
		_stone_row(x-6,468,42,18,0)
	draw_rect(Rect2(610,438,114,195),Color("#15394244"))
	for i in 8:
		_stone_row(580,254+23*i,174,23,i)
	for i in 2:
		var center := Vector2(625+84*i,331)
		draw_rect(Rect2(center-Vector2(22,0),Vector2(44,55)),INK)
		draw_circle(center,22,INK)
		draw_arc(center,26,PI,TAU,18,Color("#e4cea0"),7,true)
		for dx in [-13,0,13]:
			draw_line(center+Vector2(dx,-15),center+Vector2(dx,54),Color("#756449"),4)
		_stone_row(center.x-28,383,56,12,0)
	_stone_row(574,252,186,15,1)
	_stone_row(578,422,178,16,0)
	for i in 26:
		var origin := Vector2(580+i*6.8,253)
		draw_circle(origin,7+sin(i)*3,LEAF)
		if i%4==0:
			var length := 28+14*cos(i)
			draw_line(origin,origin+Vector2(-3,length),LEAF,2)
			for j in 5:
				draw_circle(origin+Vector2(-3+3*cos(j*PI),j*length/4),3,Color("#79973f"))
	_plaque(Vector2(667,408),"Crouch",70,GOLD)
