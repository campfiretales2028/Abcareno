@tool
extends Node2D

signal shattered(pos: Vector2)
signal activated(spawn_pos: Vector2, hint_text: String)
enum Kind { LOADING, TIMBER, CROSSING, ESCAPE }
@export var kind: Kind
@export var threshold: float
@export var bridge_limit := 2500.0

const INTRO := [
	"Mine Cart • Load both crates, push aside the wooden chock, then push the cart.",
	"Leaning Tree • Clear the path for the small boulder to topple the tree.",
	"Fragile Bridge • Slow the cart before the bridge without losing all its momentum.",
	"Quarry Gate • Transfer the boulder's momentum into the loaded cart.",
]
const HINTS := [
	"Jump in front of the cart and push the chock right, then return behind the cart.",
	"Plug the gap with the crate, then go back and push the large boulder into the small one.",
	"Jump over the cart and push one crate from the deck onto the track, then return to the cart.",
	"Load the cart and plug the gap. Bring the cart near the boulder, then push the boulder from above.",
]
var sfx: SfxManager
var active := false
var solved := false
var failed := false
var resetting := false
var bridge_checked := false
var elapsed := 0.0
var idle_time := 0.0
var impact := 0.0
var previous_momentum := 0.0
var entry_momentum := 0.0
var result := ""
var plug_set := false
var relay_hit := false
var stuck := 0.0
@onready var cart := get_node_or_null("Cart") as RigidBody2D
@onready var rock := get_node_or_null("Boulder") as RigidBody2D
@onready var gate := $Gate as StaticBody2D

func _ready() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return
	if rock:
		rock.body_entered.connect(_on_rock_hit)

func _on_rock_hit(body: Node) -> void:
	if body == cart or body.name == "RelayRock":
		relay_hit = true

func retry_quarry() -> bool:
	if not active or solved:
		return false
	if not resetting:
		resetting = true
		_replace.call_deferred()
	return true

func _replace() -> void:
	var level := get_parent()
	var fresh := (load(scene_file_path) as PackedScene).instantiate() as Node2D
	fresh.position = position
	fresh.name = name
	level.remove_child(self)
	level.add_child(fresh)
	level._wire_scene_nodes(fresh)
	var player := level.get_node("Player") as CharacterBody2D
	player.position = fresh.position + Vector2(-20,-90)
	player.velocity = Vector2.ZERO
	level.get_node("Camera2D").snap_to_target()
	queue_free()

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint() or resetting:
		return
	var player := get_node("../Player") as AbqarenoPlayer
	var px := to_local(player.global_position).x
	if not active:
		if px < -70:
			return
		active = true
		activated.emit(global_position + Vector2(-20,-90), INTRO[kind])
		var camera := get_node("../Camera2D") as CinematicCamera2D
		camera.base_zoom = Vector2.ONE * 1.04
		camera.vertical_composition_offset = -72
	if solved or failed:
		elapsed += dt
		if solved and kind == Kind.TIMBER:
			gate.rotation = smoothstep(0.0, 0.85, elapsed) * PI / 2.0
			gate.position = Vector2(1060,0) + Vector2(0,-122).rotated(gate.rotation)
		queue_redraw()
		if failed and elapsed > 1.2:
			set_physics_process(false)
		elif solved and elapsed > 1.0:
			set_physics_process(false)
		return

	idle_time += dt
	if idle_time >= 18.0:
		activated.emit(global_position + Vector2(-20,-90), HINTS[kind])
		idle_time = -10000.0
	if kind == Kind.LOADING and has_node("Chock"):
		if cart.freeze and $Chock.position.x > 702:
			cart.freeze = false
			queue_redraw()
			$Chock.collision_layer = 0
			$Chock.collision_mask = 0
			if sfx:
				sfx.play_at("lever_clunk", cart.global_position)
		if $Chock.position.y > -46:
			$Chock.queue_free()
			queue_redraw()
	if kind == Kind.LOADING or kind == Kind.ESCAPE:
		for id in ["OreA","OreB"]:
			var box := get_node_or_null(id) as RigidBody2D
			if not box:
				continue
			var offset := box.position - cart.position
			var lip := 392.0 if kind == Kind.LOADING else 890.0
			if box.position.x > lip and offset.x > -112 and offset.x < 44 and offset.y >= -52 and offset.y < 0:
				cart.load_crate(box)
				# The parking brake holds the cart during loading.
				if cart.freeze or absf(cart.linear_velocity.x) < 45:
					cart.linear_velocity = Vector2.ZERO
				if sfx:
					sfx.play_at("lever_clunk", cart.global_position)
	if kind == Kind.TIMBER or kind == Kind.ESCAPE:
		# A snug wooden plug drops vertically into the notch as its base clears the lip.
		var slot := 840.0 if kind == Kind.TIMBER else 1185.0
		if not plug_set and absf($Plug.position.x - slot) < 3.5:
			plug_set = true
			$Plug.position.x = slot
			$Plug.linear_velocity = Vector2.ZERO
		if plug_set and not $Plug.freeze and $Plug.position.y >= 20:
			$Plug.freeze = true
			$Plug.position = Vector2(slot,21)
	# The bridge post catches the blocks until the cart reaches the approach.
	if kind == Kind.CROSSING and cart.position.x >= 810:
		var stop := get_node_or_null("RailStop") as StaticBody2D
		if stop != null and stop.collision_layer != 0:
			stop.collision_layer = 0
			queue_redraw()
	if kind == Kind.CROSSING and not bridge_checked and cart.position.x + 38.0 >= 965:
		bridge_checked = true
		entry_momentum = maxf(cart.momentum().x, 0.0)
		if entry_momentum < 1500:
			_finish(false, "Cart too slow", entry_momentum)
			return
		if entry_momentum > bridge_limit:
			$Bridge/CollisionShape2D.set_deferred("disabled", true)
			_finish(false, "Bridge collapsed", entry_momentum)
			return

	var striker: RigidBody2D = $RelayRock if kind == Kind.TIMBER else cart
	var speed := maxf(0, striker.linear_velocity.x)
	var incoming: float = cart.momentum().x if cart else speed * striker.mass
	var distance := gate.position.x - 17.0 - striker.position.x - (24 if kind == Kind.TIMBER else 38)
	# A block being pushed by the cart can transmit the impact to the door.
	if kind == Kind.CROSSING and bridge_checked:
		for brake in [$BrakeA, $BrakeB]:
			if brake.position.x > cart.position.x and cart in brake.get_colliding_bodies():
				distance = minf(distance, gate.position.x - 17.0 - brake.position.x - 16.0)
	if distance <= 2.0 and maxf(incoming, previous_momentum) > 20 * striker.mass:
		impact = maxf(incoming, previous_momentum)
		var enough := impact >= threshold
		if kind == Kind.TIMBER or kind == Kind.ESCAPE:
			enough = enough and relay_hit
		if enough or impact > threshold * 0.3:
			_finish(enough, "Path cleared!" if enough else "Not enough momentum", impact)
			return
	previous_momentum = incoming
	var runner := rock if rock else cart
	if runner.position.x > 600 and absf(runner.linear_velocity.x) < 8 and speed < 8:
		stuck += dt
		if stuck > 2.0:
			_finish(false, "Movement stopped", 0.0)
	else:
		stuck = 0.0

func _finish(success: bool, reason: String, momentum: float) -> void:
	solved = success
	failed = not success
	result = reason + ("  •  %d" % roundi(momentum) if momentum > 0 else "")
	queue_redraw()
	if solved:
		if kind != Kind.TIMBER:
			$Gate/CollisionShape2D.set_deferred("disabled", true)
		shattered.emit(gate.global_position)
	if sfx:
		sfx.play_at("shatter" if solved or entry_momentum > bridge_limit else "dull_thud", gate.global_position)

const INK := Color("#382636")
const WOOD := Color("#995131")
const GOLD := Color("#ffcf65")
const STEEL := Color("#918183")
const PAPER := Color("#ffedc6")
const TITLES := ["2   •   Mine Cart", "3   •   Leaning Tree", "4   •   Fragile Bridge", "5   •   Quarry Gate"]

func _beam(a: Vector2, b: Vector2, width := 10.0) -> void:
	var normal := (b-a).normalized().orthogonal()
	draw_line(a, b, INK, width+3, true)
	draw_line(a, b, WOOD, width, true)
	var edge := normal * (width * 0.35)
	draw_line(a+edge, b+edge, Color("#d88b4d"), 1.8, true)
	for point in [a, b]:
		draw_circle(point, 2.4, INK)
		draw_circle(point - Vector2(0.5,0.5), 1.2, STEEL)

func _sign(center: Vector2, caption: String, width: int, color := PAPER) -> void:
	var tl := center - Vector2(width/2.0,16)
	draw_rect(Rect2(tl,Vector2(width,32)),INK)
	draw_rect(Rect2(tl,Vector2(width,32)),Color("#cf8946"),false,1.6)
	draw_string(ThemeDB.fallback_font,tl+Vector2(0,21),caption,HORIZONTAL_ALIGNMENT_CENTER,width,15,color)

func _cliff(poly: PackedVector2Array) -> void:
	draw_colored_polygon(poly, Color("#673636"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 874 + kind
	for i in range(poly.size()-3):
		var a := poly[i]
		var b := poly[i+1]
		if b.x <= a.x:
			continue
		# Follow the collision surface with broken layers of sunlit sandstone.
		for layer in 5:
			var base := [0,13,42,85,147][layer] as int
			var height := [13,29,43,62,88][layer] as int
			var c: Color = [Color("#ebab60"),Color("#bd6440"),Color("#a34c39"),Color("#853e37"),Color("#6d3434")][layer]
			var start := 0.0
			while start < b.x-a.x:
				var end := minf(b.x-a.x, start + rng.randf_range(42,150))
				var l := a.lerp(b,start/(b.x-a.x)) + Vector2(0,base)
				var r := a.lerp(b,end/(b.x-a.x)) + Vector2(0,base)
				var cut := minf(8,(end-start)*0.2)
				draw_colored_polygon(PackedVector2Array([l,r-Vector2(cut,0),r+Vector2(0,5),r+Vector2(0,height),l+Vector2(0,height)]),c.lightened(rng.randf_range(0,0.07)))
				draw_line(l+Vector2(0,1),r-Vector2(cut,0),Color("#ffc77455"),1.7,true)
				for n in 7:
					var chip := l.lerp(r,rng.randf()) + Vector2.DOWN * rng.randf_range(2,height)
					draw_line(chip,chip+Vector2(rng.randf_range(1,7),0),Color("#582e343d"),2)
				start = end
		draw_line(a,b,Color("#472532"),3,true)

func _track(a: Vector2,b: Vector2) -> void:
	var n := int(a.distance_to(b)/26)
	for i in n:
		var p := a.lerp(b,(i+0.5)/n)
		draw_line(p,p+Vector2(0,10),INK,9)
		draw_line(p,p+Vector2(0,8),WOOD,5)
	draw_line(a,b,INK,5,true)
	draw_line(a-Vector2.DOWN,b-Vector2.DOWN,STEEL,2,true)

func _lantern(p: Vector2) -> void:
	for i in 7:
		draw_circle(p, 36-i*4, Color("#ffb63214"))
	draw_rect(Rect2(p-Vector2(7,10),Vector2(14,20)), INK)
	draw_rect(Rect2(p-Vector2(5,7),Vector2(10,14)), GOLD)
	draw_line(p-Vector2(0,4), p+Vector2(0,4), Color.WHITE, 3)
	draw_line(p-Vector2(0,10),p-Vector2(0,31),INK,2)

func _draw() -> void:
	if not is_node_ready():
		return
	for part in ["GroundWest","GroundEast"]:
		var ground := get_node_or_null(part + "/CollisionPolygon2D") as CollisionPolygon2D
		if ground:
			_cliff(ground.polygon)
	# Weathered entrance frame and the section's timber sign.
	_beam(Vector2(12,0),Vector2(12,-198),13)
	_beam(Vector2(0,-196),Vector2(206,-196),12)
	_beam(Vector2(12,-134),Vector2(70,-195),8)
	_lantern(Vector2(36,-165))
	_sign(Vector2(114,-196),TITLES[kind],183)
	if kind == Kind.LOADING:
		_track(Vector2(392,-120),Vector2(570,-120))
		_track(Vector2(570,-120),Vector2(880,0))
		_track(Vector2(880,0),Vector2(1060,0))
		if has_node("Chock") and cart.freeze:
			_beam(Vector2(551,-124), $Chock.position + Vector2(-12,12), 5)
		# Ore chute into the open cart.
		_beam(Vector2(393,-197),Vector2(472,-166),5)
	elif kind == Kind.CROSSING:
		_track(Vector2(187,-120),Vector2(430,-120))
		_track(Vector2(430,-120),Vector2(710,0))
		_track(Vector2(710,0),Vector2(965,0))
		# The editor may redraw an inherited instance while its children reload.
		var stop := get_node_or_null("RailStop") as StaticBody2D
		if stop != null and stop.collision_layer != 0:
			_beam(Vector2(964,-130),Vector2(964,0),9)
			draw_rect(Rect2(957,-133,14,6),GOLD)
		for side in [965,1205]:
			_beam(Vector2(side,-44),Vector2(side,107),11)
		for i in 12:
			var f := i / 12.0
			var dy := 0.0
			if failed and entry_momentum > bridge_limit:
				dy = minf(350, elapsed*elapsed*480) * (0.55+sin(f*PI))
			_beam(Vector2(966+i*20,6+dy),Vector2(984+i*20,6+dy),12)
			var rope := Vector2(965+240*f,-42+sin(f*PI)*24+dy)
			draw_line(rope,rope+Vector2(21,cos(f*PI)*6),INK,3,true)
			draw_line(rope,Vector2(965+240*f,6+dy),WOOD,2)
		_sign(Vector2(1085,-104),"1500 – 2500",136,GOLD)
	elif kind == Kind.ESCAPE:
		_track(Vector2(710,0),Vector2(1161,0))
		_track(Vector2(1209,0),Vector2(1350,0))
	if has_node("Deck"):
		var deck := $Deck.position as Vector2
		var half := $Deck/CollisionShape2D.shape.size.x * 0.5 as float
		for side in [-1,1]:
			var corner := deck + Vector2(side*(half-12),0)
			_beam(corner, Vector2(corner.x,0),8)
			_beam(corner+Vector2(0,35),corner-Vector2(side*34,0),6)
		_beam(deck-Vector2(half,0),deck+Vector2(half,0),12)
	var gx := 1060.0 if kind == Kind.TIMBER else gate.position.x
	if kind == Kind.TIMBER:
		_draw_tunnel(Vector2(1350,0))
		draw_set_transform(Vector2(gx,0),gate.rotation)
		_draw_tree()
		for i in 6:
			var d := -18.0-i*37
			draw_line(Vector2(-8,d),Vector2(-6,d-23),Color("#673225"),2,true)
			draw_circle(Vector2(6,d),4,Color("#693525"))
			draw_line(Vector2(-13,d-6),Vector2(-10,d-30),Color("#879245"),4,true)
		draw_set_transform(Vector2.ZERO)
	elif not solved:
		for i in 3:
			_beam(Vector2(gx-11+i*11,0),Vector2(gx-11+i*11,-244),9)
		for y in [-18,-112,-221]:
			draw_rect(Rect2(gx-22,y,44,10),INK)
			for offset in [-13,13]:
				draw_circle(Vector2(gx+offset,y+5),2.6,STEEL)
		_lantern(Vector2(gx,-195))
	elif elapsed < 0.8:
		for i in 14:
			var pos := Vector2(gx+elapsed*(i-6)*29,-20-i*15+elapsed*elapsed*490)
			_beam(pos,pos+Vector2.from_angle(i+elapsed*6)*20,5)
	if not solved:
		_sign(Vector2(gx-4,-265),"Momentum ≥ %d" % int(threshold),140,GOLD)
	if result != "":
		_sign(Vector2(gx-100,-167),result,228,Color("#8fefc7") if solved else GOLD)
	if failed:
		_sign(Vector2(gx-100,-130),"Press "Retry ↻" to try again",228,PAPER)


func _draw_tree() -> void:
	# Broken limbs point below the walking surface after the trunk tips.
	for start in [-75,-158,-203]:
		var base := Vector2(9,start)
		var tip := base + Vector2(30,-28)
		_beam(base,tip,8)
		_beam(tip,tip + Vector2(6,-20),4)
		_beam(tip,tip + Vector2(24,-7),4)
		for i in 6:
			var leaf := tip + Vector2(14,-14) + Vector2.from_angle(i*1.6)*12
			draw_circle(leaf,8+i%4,Color("#586036"))
			draw_circle(leaf-Vector2(0,4),7,Color("#959343"))
	var bark := PackedVector2Array([Vector2(-20,0),Vector2(-15,-55),Vector2(-17,-102),
		Vector2(-15,-168),Vector2(-14,-240),Vector2(-5,-235),Vector2(3,-245),
		Vector2(6,-236),Vector2(13,-241),Vector2(15,-130),Vector2(15,-58),Vector2(23,-1)])
	draw_colored_polygon(bark,Color("#83502e"))
	bark.append(bark[0])
	draw_polyline(bark,INK,2.8,true)
	for i in 15:
		var start := Vector2(-12+i%5*5, -10-i*14)
		draw_line(start,start+Vector2(2,-20),Color("#be793a"),2,true)
	draw_arc(Vector2(1,-107),7,0,TAU,18,Color("#522d24"),2,true)


func _draw_tunnel(center: Vector2) -> void:
	draw_set_transform(center)
	var rim := PackedVector2Array([Vector2(-60,0),Vector2(-56,-105),Vector2(-30,-148),
		Vector2(27,-151),Vector2(54,-115),Vector2(62,0)])
	draw_colored_polygon(rim,Color("#774238"))
	for i in 3:
		var span := 45.0-8*i
		var arch := PackedVector2Array([Vector2(-span,0),Vector2(-span,-span*1.9),
			Vector2(-span*0.6,-span*2.5),Vector2(span*0.55,-span*2.5),
			Vector2(span,-span*1.8),Vector2(span,0)])
		draw_colored_polygon(arch,Color("#462a31").darkened(0.22*i))
	_beam(Vector2(-45,-2),Vector2(-42,-110),10)
	_beam(Vector2(43,-2),Vector2(42,-110),10)
	_beam(Vector2(-53,-110),Vector2(54,-110),11)
	_beam(Vector2(-42,-70),Vector2(-12,-109),6)
	_beam(Vector2(42,-70),Vector2(12,-109),6)
	_lantern(Vector2(0,-79))
	draw_set_transform(Vector2.ZERO)
