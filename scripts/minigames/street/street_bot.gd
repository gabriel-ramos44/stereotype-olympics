extends Node
## Cross a road half without stopping in motorcycle corridors.
var actor: CharacterBody3D
var arena: Node3D
var enabled := true
var prefer_grab := false
var committed_exit := INF
const ROUTE_INTERVAL := 0.15
const INTERACTION_INTERVAL := 0.12
var route_wait := 0.0
var interaction_wait := 0.0

func _ready() -> void:
	reset_decisions()

func reset_decisions() -> void:
	committed_exit = INF
	var index: int = arena.actors.find(actor)
	# Different runners do not all perform their expensive queries on the same tick.
	route_wait = fposmod(index * 0.027, ROUTE_INTERVAL)
	interaction_wait = fposmod(index * 0.023, INTERACTION_INTERVAL)

func route_is_clear(exit: float) -> bool:
	return arena.traffic.can_cross_route(actor.position.x, actor.position.z, exit)

func _physics_process(delta: float) -> void:
	if not enabled or not arena.running or not actor.active or arena.has_arrived(actor):
		actor.move_input = Vector2.ZERO
		return
	interaction_wait = maxf(0, interaction_wait - delta)
	if committed_exit != INF and actor.position.z <= committed_exit + 0.04 and absf(actor.velocity.z) < 0.5:
		committed_exit = INF
	var goal_z: float = committed_exit
	if committed_exit == INF:
		goal_z = arena.FINISH_Z - 0.6
		var leg: Vector2 = arena.crossing_leg(actor.position.z)
		var entry := leg.x
		var exit := leg.y
		if actor.position.z > entry + 0.05:
			goal_z = entry
		elif actor.position.z < entry - 0.3:
			committed_exit = exit
			goal_z = exit
		else:
			goal_z = actor.position.z
			route_wait -= delta
			if route_wait <= 0:
				route_wait += ROUTE_INTERVAL
				# A successful query is used immediately, never saved for a later frame.
				if route_is_clear(exit):
					committed_exit = exit
					goal_z = exit
	actor.view_yaw = 0.0
	# Brake before the safe point; crossing its centre at full speed enters the next lane.
	var remaining := maxf(0, actor.position.z - goal_z - 0.01)
	var speed := minf(5.0, sqrt(2.0 * 18.0 * remaining))
	actor.move_input = Vector2(0, -speed / 5.0)
	actor.wants_sprint = false
	actor.wants_crouch = false
	if actor.grab.busy() or interaction_wait > 0:
		return
	interaction_wait = INTERACTION_INTERVAL
	# Interfere only with an opponent already ahead, without leaving the crossing.
	var ahead: CharacterBody3D = arena.find_push_target(actor, Vector3.FORWARD)
	if ahead == null:
		return
	if prefer_grab:
		if actor.position.distance_to(ahead.position) <= actor.grab.REACH and ahead.grab.can_be_held() and actor.grab.request():
			prefer_grab = false
	elif arena.request_street_push(actor):
		prefer_grab = true
