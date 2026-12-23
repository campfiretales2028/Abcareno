extends Node2D

# Shore line with fixed ends. Transverse motion follows a damped string
# under gravity, with a movable constraint where Ali grips the line.
const COUNT := 40
const CORD := Color("#dfa958")
const EDGE := Color("#492c21")
@export var raft_path: NodePath
@export var limit_x: float
@export var water_start: float
var left := Vector2(410,442)
var right := Vector2(832,442)
var stops: Array[float] = []
var points := PackedVector2Array()
var speeds := PackedFloat32Array()
var rider: AbqarenoPlayer
var first_raft: PhysicsCrate
var pulling := false
var show_grip := false
var pose_cycle := 0.0
var cycle := 0.0
var grip := Vector2.ZERO
var shoulder := Vector2.ZERO

func _ready() -> void:
	if not raft_path.is_empty():
		first_raft = get_node(raft_path)
		rider = get_node("../Player")
		stops.append(limit_x)
	speeds.resize(COUNT+1)
	for i in COUNT+1:
		var u := float(i)/COUNT
		points.append(left.lerp(right,u) + Vector2.DOWN*80*u*(1-u))
	z_index = 3

# Other crossings call this before the line's physics tick.
func pull(body: RigidBody2D, player: AbqarenoPlayer, end: float, enabled: bool) -> void:
	if not enabled:
		return
	if body.position.x >= end:
		body.linear_velocity.x = minf(0.0,body.linear_velocity.x)
		return
	if player._floor_body != body or player.is_dead or not player.is_crouching:
		return
	rider = player
	pulling = true
	# Alternate hands. A loaded stroke peaks mid-pull, then eases at handoff.
	var stroke := fmod(cycle,1.0)
	var effort := sin(PI*stroke)
	var origin := to_local(player.global_position)
	shoulder = origin + Vector2(-2,3)
	grip = origin + Vector2(22-16*stroke,10+2*effort)
	var tangent := (right-grip).normalized()
	var force := (1350.0+2100.0*effort)*clampf(1-body.linear_velocity.x/133.0,0,1)
	body.apply_central_force(tangent*force)
	var sprite := player._get_sprite()
	if sprite:
		sprite.flip_h = false
		sprite.rotation = 0.055*cos(PI*stroke)

func _physics_process(dt: float) -> void:
	if first_raft:
		var afloat := first_raft.position.x > water_start
		# Grabbing the line arrests the landing slide relative to the deck.
		if afloat and rider._floor_body == first_raft and rider.is_crouching and not rider.is_dead:
			rider.is_sliding = false
			rider.velocity.x = 0.0
		pull(first_raft,rider,limit_x,afloat)
		# The first ferry line brakes the raft when Ali releases his grip.
		if afloat and not pulling:
			first_raft.linear_velocity.x *= exp(-0.95 * dt)
	if pulling:
		pose_cycle = cycle
		cycle = fmod(cycle+dt*3.7,2.0)
	else:
		cycle = 0
	# Substep the wave equation to keep the fastest loaded wave stable.
	var k := 2100.0 if pulling else 970.0
	var steps := maxi(1,ceili(dt*sqrt(k)*1.4))
	var h := dt/steps
	var pin := clampi(roundi((grip.x-left.x)*COUNT/(right.x-left.x)),1,COUNT-1) if pulling else -1
	for step in steps:
		for i in range(1,COUNT):
			var curvature := points[i-1].y + points[i+1].y - 2*points[i].y
			speeds[i] += h*(98.0 + k*curvature - 5.0*speeds[i])
		for i in range(1,COUNT):
			if i == pin:
				points[i].y = grip.y
				speeds[i] = 0
			else:
				points[i].y += h*speeds[i]
	queue_redraw()
	# Drawing happens after physics. Keep the displayed grip until next tick.
	show_grip = pulling
	pulling = false

func _arm(hand: Vector2, near: bool) -> void:
	var base := shoulder + (Vector2.ZERO if near else Vector2(6,0))
	var elbow := base.lerp(hand,0.38) + Vector2(-1,7 if near else 5)
	var cuff := hand.move_toward(elbow,3)
	var sleeve := Color("#48787b") if near else Color("#314f56")
	var path := PackedVector2Array([base,elbow,cuff])
	for width in [6.2,4.9]:
		var fill := Color("#382729") if width > 5 else sleeve
		draw_polyline(path,fill,width,true)
		for p in path:
			draw_circle(p,width/2,fill,true,-1,true)
	var d := (hand-elbow).normalized()
	var edge := d.orthogonal()
	draw_line(elbow+edge*1.6,cuff+edge*1.6,sleeve.lightened(0.22),0.8,true)
	draw_line(cuff-edge*2.5,cuff+edge*2.5,Color("#26383c"),1,true)
	draw_circle(hand,2.9,EDGE,true,-1,true)
	draw_circle(hand,2.3,Color("#e29c75"),true,-1,true)
	for i in 3:
		var knuckle := hand+Vector2(i*1.25-1.25,-1)
		draw_line(knuckle,knuckle+Vector2(0.2,2),Color("#995f47"),1.3,true)
		draw_line(knuckle,knuckle+Vector2(0,1.5),Color("#ffce9c"),0.95,true)
	draw_circle(hand-Vector2(1.6,1.3),0.95,Color("#ffce9c"))

func _draw() -> void:
	for anchor in [left,right]:
		draw_line(anchor+Vector2(0,46),anchor-Vector2(0,14),EDGE,10)
		draw_line(anchor+Vector2(0,46),anchor-Vector2(0,14),Color("#986037"),6)
	draw_polyline(points,EDGE,4,true)
	draw_polyline(points,CORD,2,true)
	for i in range(1,COUNT):
		draw_line(points[i]-Vector2(1,1),points[i]+Vector2(1,1),EDGE,1,true)
	for x in stops:
		var u := (x-left.x)*COUNT/(right.x-left.x)
		var knot := points[int(u)].lerp(points[int(u)+1],fmod(u,1.0))
		draw_circle(knot,5,EDGE)
		draw_circle(knot,3,CORD)
	if show_grip:
		var stroke := fmod(pose_cycle,1.0)
		var reach := shoulder + Vector2(8+16*stroke,7-6*sin(PI*stroke))
		# Cover the resting hands on the baked crouch pose with the bent knee.
		var knee := shoulder+Vector2(9,12)
		draw_circle(knee,3.6,Color("#492f30"),true,-1,true)
		draw_circle(knee,3.0,Color("#ae6d54"),true,-1,true)
		draw_circle(knee-Vector2(0.4,0.6),2.5,Color("#eeb38a"),true,-1,true)
		_arm(reach if pose_cycle < 1 else grip,false)
		_arm(grip if pose_cycle < 1 else reach,true)
	if not first_raft:
		return
	# The submerged pressure switch releases the gate's counterweight.
	var gate := get_node("../UnderwaterSwitchAndGate/GateBody") as Node2D
	var weight := Vector2(1112,180+369-gate.position.y)
	draw_polyline(PackedVector2Array([gate.position,Vector2(1055,118),Vector2(1112,118),weight]),Color("#583820"),4,true)
	for x in [1055,1112]:
		draw_circle(Vector2(x,118),13,Color("#53362b"))
		draw_circle(Vector2(x,118),8,Color("#dd9a48"))
	draw_rect(Rect2(weight-Vector2(16,0),Vector2(32,44)),Color("#23393b"))
	draw_rect(Rect2(weight-Vector2(13,-3),Vector2(26,34)),Color("#778586"))
