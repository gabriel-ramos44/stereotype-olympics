extends Node
## Animated impact with physical body motion, then a respawn request to the match.
signal respawn_requested(actor: CharacterBody3D)
var actor: CharacterBody3D
var arena: Node3D
var active := false
var elapsed := 0.0
var marker: MeshInstance3D
var original_layer := 2
var original_mask := 3

func _ready() -> void:
	marker = actor.get_node_or_null("RunnerMarker")
	original_layer = actor.collision_layer
	original_mask = actor.collision_mask

func begin(direction: Vector3, speed: float) -> void:
	if active:
		return
	active = true
	elapsed = 0.0
	actor.grab.interrupt()
	actor.active = false
	actor.action_time = 0.0
	actor.release_time = -1.0
	actor.stagger_time = 0.0
	actor.knockdown_time = 0.0
	actor.jump_buffer = 0.0
	actor.move_input = Vector2.ZERO
	actor.wants_sprint = false
	actor.wants_crouch = false
	actor.crouching = false
	actor.collision_layer = 0
	actor.collision_mask = 1
	actor.body_shape.shape.height = 0.95
	actor.body_shape.position.y = 0.475
	var impact := Vector3(direction.x, 0, direction.z).normalized()
	if impact.length_squared() < 0.01:
		impact = Vector3.RIGHT
	actor.velocity = actor.velocity * 0.25 + impact * clampf(speed * 0.35, 1.5, 5.5)
	actor.velocity.y = 1.5 if speed > 5 else 0.6
	actor.push_pose.clear()
	actor.push_pose.react(impact)
	var forward: Vector3 = actor.visual.global_basis.z.normalized()
	var forward_clip := forward.dot(impact) > 0
	actor.push_pose.begin_fall(impact, forward_clip)
	actor.push_pose.crash_fall = true
	actor.push_pose.crash_elapsed = 0.0
	actor.play_clip("Traffic Fall Forward" if forward_clip else "Traffic Fall Back", 1.0, 0.06)
	actor.hit_received.emit(false)
	if marker != null:
		marker.hide()

func _physics_process(delta: float) -> void:
	if not active or not arena.running:
		return
	elapsed += delta
	actor.push_pose.crash_elapsed = elapsed
	actor.velocity.x = move_toward(actor.velocity.x, 0.0, 8.0 * delta)
	actor.velocity.z = move_toward(actor.velocity.z, 0.0, 8.0 * delta)
	if actor.is_on_floor() and actor.velocity.y <= 0:
		actor.velocity.y = -0.5
	else:
		actor.velocity.y -= 22.0 * delta
	actor.move_and_slide()
	if elapsed >= arena.crash_duration:
		respawn_requested.emit(actor)

func cancel() -> void:
	active = false
	elapsed = 0.0
	actor.push_pose.clear()
	actor.collision_layer = original_layer
	actor.collision_mask = original_mask
	actor.velocity = Vector3.ZERO
	if marker != null:
		arena.refresh_marker(actor)
