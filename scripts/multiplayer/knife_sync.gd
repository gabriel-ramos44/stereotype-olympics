extends RefCounted
## Online side of the knives. The server plays the arena; the other copies follow and present it.
signal presentation_event(kind: String, data: Array)

const CLIPS := ["Knife/Guard", "Walk Forward", "Walk Backward", "Walk Left", "Walk Right", "Jump Start", "Jump", "Jump Land", "Traffic Fall Forward", "Traffic Fall Back"]
## Values per fighter in a snapshot: position, yaw, pitch, pace, clip, clip speed and life.
const STRIDE := 9
## Life of a body that already reached the ground.
const LYING := -1
## A little over the time between snapshots, so the movement keeps an even speed.
const GLIDE := 0.07
const TELEPORT := 5.0
const JUMP := 1
const DASH := 2
const LIGHT := 64
const HEAVY := 128

var arena: Node3D
var slots: Array = []
var local := 0
## By slot, each with the values shown when the last snapshot arrived and the ones to reach.
var origins := {}
var targets := {}
var age := 0.0

func setup(scene: Node3D, authority: bool, occupied: Array, local_slot: int) -> void:
	arena = scene
	slots = occupied
	local = local_slot
	for index in arena.actors.size():
		var actor: CharacterBody3D = arena.actors[index]
		if index not in slots:
			arena.vacate(actor)
		actor.replicated = not authority
	arena.replica = not authority
	arena.play()
	if not authority:
		return
	arena.hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for index in slots:
		var actor: CharacterBody3D = arena.actors[index]
		actor.cut_started.connect(send_cut.bind(index))
		actor.stepped.connect(send_step.bind(index))
		actor.close_call.connect(send_near_miss)
	arena.life_taken.connect(send_hit)
	arena.blades_met.connect(send_clash)

func start_view() -> Vector2:
	var actor: CharacterBody3D = arena.actors[local]
	return Vector2(actor.rotation.y, actor.camera.rotation.x)

func apply_input(slot: int, state: Dictionary, _delta: float) -> void:
	var actor: CharacterBody3D = arena.actors[slot]
	if not arena.running or actor.life <= 0:
		neutralize(slot)
		return
	actor.aim(state.yaw, state.pitch)
	actor.move_input = state.move
	if state.edges & JUMP:
		actor.request_jump()
	# The dash comes first: an attack pressed with it becomes the special cut.
	if state.edges & DASH:
		actor.request_step(state.move)
	if state.edges & LIGHT:
		actor.request_cut()
	elif state.edges & HEAVY:
		actor.request_cut(true)

func neutralize(slot: int) -> void:
	var actor: CharacterBody3D = arena.actors[slot]
	actor.move_input = Vector2.ZERO
	actor.jump_buffer = 0
	actor.cut_queued = false

func snapshot() -> Dictionary:
	var values := PackedFloat32Array()
	for index in slots:
		var actor: CharacterBody3D = arena.actors[index]
		var at := actor.position
		var pace := minf(Vector2(actor.velocity.x, actor.velocity.z).length() / actor.WALK_SPEED, 1.0)
		var life: int = LYING if actor.life <= 0 and actor.landed_down else actor.life
		values.append_array([at.x, at.y, at.z, actor.rotation.y, actor.weapon.rotation.x, pace,
			CLIPS.find(actor.character.current_clip), actor.character.animator.speed_scale, life])
	return {"fighters": values}

func apply_snapshot(state: Dictionary, first: bool) -> void:
	var values: PackedFloat32Array = state.fighters
	if values.size() != slots.size() * STRIDE:
		return
	age = 0.0
	for order in slots.size():
		var index: int = slots[order]
		var actor: CharacterBody3D = arena.actors[index]
		var entry := values.slice(order * STRIDE, (order + 1) * STRIDE)
		var at := Vector3(entry[0], entry[1], entry[2])
		if first or actor.position.distance_to(at) > TELEPORT:
			actor.position = at
			if index != local:
				actor.aim(entry[3], entry[4])
		origins[index] = [actor.position, actor.rotation.y, actor.weapon.rotation.x]
		targets[index] = [at, entry[3], entry[4], entry[5], int(entry[8])]
		# Normally the hit event has already told this.
		arena.set_life(actor, maxi(0, int(entry[8])), actor)
		if actor.life <= 0 and entry[8] > 0:
			continue # Sent before the fall.
		var clip: String = CLIPS[int(entry[6])]
		if actor.character.current_clip != clip:
			actor.character.play_clip(clip, entry[7], 0.08)
		else:
			actor.character.animator.speed_scale = entry[7]

func process(delta: float, yaw: float, pitch: float) -> void:
	age += delta
	var weight := minf(age / GLIDE, 1.0)
	for index: int in targets:
		var actor: CharacterBody3D = arena.actors[index]
		var from: Array = origins[index]
		var to: Array = targets[index]
		actor.position = from[0].lerp(to[0], weight)
		if actor.life <= 0:
			if to[4] == LYING and not actor.landed_down and actor.position.distance_to(to[0]) < 0.02:
				actor.land()
			continue
		if index == local:
			actor.aim(yaw, pitch)
		else:
			actor.aim(lerp_angle(from[1], to[1], weight), lerpf(from[2], to[2], weight))
		actor.present(delta, to[3])

func send_cut(slot: int) -> void:
	var actor: CharacterBody3D = arena.actors[slot]
	presentation_event.emit("cut", [slot, actor.heavy, actor.cut_style, actor.attack])

func send_step(slot: int) -> void:
	presentation_event.emit("step", [slot, arena.actors[slot].step_input])

func send_near_miss(target: CharacterBody3D, point: Vector3) -> void:
	presentation_event.emit("near", [target.team_id, point])

func send_hit(source: CharacterBody3D, victim: CharacterBody3D) -> void:
	presentation_event.emit("hit", [source.team_id, victim.team_id, victim.life, source.visual_contact])

func send_clash(first: CharacterBody3D, second: CharacterBody3D, point: Vector3) -> void:
	presentation_event.emit("clash", [first.team_id, second.team_id, point])

func apply_event(kind: String, data: Array) -> void:
	var actor: CharacterBody3D = arena.actors[data[0]]
	match kind:
		"cut":
			if actor.life > 0:
				actor.begin_cut(data[1], data[2], data[3])
		"step":
			if actor.life > 0:
				actor.begin_step(data[1])
		"near":
			arena.near_miss(actor, data[1])
		"clash":
			arena.clash(actor, arena.actors[data[1]], data[2])
		"hit":
			actor.visual_contact = data[3]
			meet(actor)
			arena.present_hit(actor, arena.actors[data[1]], data[2])

## The blade is at the contact when the hit arrives, whatever the delay of each message.
func meet(actor: CharacterBody3D) -> void:
	actor.connected = true
	if actor.life <= 0 or actor.cut_time < 0:
		return
	if actor.cut_time < actor.windup:
		actor.swung.emit()
	actor.cut_time = actor.contact_time()
	actor.update_cut_pose(0, 0)
