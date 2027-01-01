extends Node
## The authority and replicas use the same scenes. Only the authority advances gameplay.
const SCENES := ["res://scenes/japan_subway.tscn", "res://scenes/india.tscn", "res://scenes/kangaroo_course.tscn", "res://scenes/kangaroo_circuit.tscn", "res://scenes/street_crossing.tscn", "res://scenes/knife_step.tscn"]
signal presentation_event(kind: String, data: Array)
const KNIVES := 5
const KnifeSync = preload("res://scripts/multiplayer/knife_sync.gd")
const PROJECTILE = preload("res://scripts/projectile.gd")
var arena: Node3D
var game := 0
var authority := false
var knives: KnifeSync
var occupied: Array = []
var controls := {}
var charge_states := {}
var projectile_views := {}
var local_slot := 0
var local_yaw := 0.0
var local_pitch := -0.12
var finished := false
var initialized := false
var shared_props: Array = []
var shot_material: StandardMaterial3D
var snapshot_received := false
var local_capture_held := false
var local_capture_time := 0.0
var targets := []
var vehicle_targets := []

## The arena has "count" places. Those without a player stay empty.
func setup(selected: int, count: int, seats: Array, slot: int, server: bool, appearance_seed := 0) -> void:
	game = selected
	authority = server
	occupied = seats.duplicate()
	local_slot = slot
	arena = load(SCENES[game]).instantiate()
	arena.name = "Arena"
	arena.set_meta("online", true)
	arena.set_meta("local_slot", slot)
	if game == 4 or is_kangaroo():
		arena.team_size = ceili(count / 2.0)
	else:
		arena.participant_count = count
	if game == 4:
		arena.free_for_all = true
	if game in [0, KNIVES]:
		arena.appearance_seed = appearance_seed
	if game == 0:
		arena.occupied_seats = seats.duplicate()
		arena.local_slot = slot
	add_child(arena)
	if game == 1:
		arena.update_camera(0.0)
	if game == 1 or is_kangaroo():
		local_yaw = arena.yaw
		local_pitch = arena.pitch
	if game == KNIVES:
		knives = KnifeSync.new()
		knives.presentation_event.connect(func(kind: String, data: Array): presentation_event.emit(kind, data))
		knives.setup(arena, authority, occupied.duplicate(), slot)
		local_yaw = knives.start_view().x
		local_pitch = knives.start_view().y
	for i in occupied:
		controls[i] = {"move": Vector2.ZERO, "yaw": local_yaw, "pitch": -0.12, "held": 0, "edges": 0, "released": 0, "time": 0.0}
		if game == KNIVES:
			controls[i].yaw = arena.actors[i].rotation.y
			controls[i].pitch = 0.0
		charge_states[i] = {"charge": 0.0, "charging": false, "cooldown": 0.0}
	if game == 4:
		var dressing := arena.find_child("StreetDressing", true, false)
		if dressing != null:
			shared_props.assign(dressing.physics.bodies)
	if game != KNIVES:
		if authority:
			configure_authority()
		else:
			configure_replica()
		configure_vacant_slots()
		if is_kangaroo():
			arena.draw_grid(appearance_seed)
	initialized = true

func configure_vacant_slots() -> void:
	for i in arena.actors.size():
		if i not in occupied:
			empty_slot(i)

func empty_slot(slot: int) -> void:
	var actor: Node3D = arena.actors[slot]
	actor.set_meta("vacant", true)
	actor.hide()
	actor.set_physics_process(false)
	if game == 0:
		actor.eliminated = true
		actor.stop()
	else:
		actor.collision_layer = 0
		actor.collision_mask = 0
		if game == 1:
			actor.health = 0
		else:
			actor.active = false
		if is_kangaroo():
			actor.mounted_contact.collision_layer = 0
			actor.mounted_contact.collision_mask = 0

## Someone left the room. The match goes on without that character, which gives no points.
func vacate(slot: int) -> void:
	if slot not in occupied:
		return
	neutralize(slot)
	occupied.erase(slot)
	var actor: Node3D = arena.actors[slot]
	if game == KNIVES:
		arena.drop(actor)
		return
	if game == 4:
		actor.grab.interrupt()
		arena.crashes[actor].cancel()
	empty_slot(slot)
	if game == 0:
		arena.hud.route.remove(slot)
	elif game == 1 and authority:
		arena.check_standing()

func is_kangaroo() -> bool:
	return game == 2 or game == 3

func configure_authority() -> void:
	if game == 1:
		arena.impact_occurred.connect(func(point: Vector3, normal: Vector3, target: Object):
			var path := arena.get_path_to(target) if target is StaticBody3D else NodePath("")
			presentation_event.emit("impact", [point, normal, path]))
	elif game == 0:
		for i in arena.actors.size():
			arena.actors[i].focus_missed.connect(func(): presentation_event.emit("miss", [i]))
	if game == 0 or game == 4:
		for bot in arena.bots.duplicate():
			arena.bots.erase(bot)
			if game == 4:
				bot.queue_free()
	if game == 1:
		for i in occupied:
			arena.actors[i].network_controlled = true
	if is_kangaroo():
		for i in occupied:
			var actor: Node3D = arena.actors[i]
			actor.presentation_reset.connect(func(): presentation_event.emit("mount_reset", [i, actor.view_yaw, actor.position]))
			if arena.race:
				arena.contacts[i].contact.connect(func(point: Vector3, landing: bool, timber: bool, strength: float):
					presentation_event.emit("outback_contact", [i, point, landing, timber, strength]))
	if game == 0:
		arena.start_round()
	elif game == 4:
		arena.start()
	if game in [0, 1, 4]:
		arena.hud.hide()
	if game == 2:
		arena.spider.looks = controls
		arena.spider.roll()
		arena.spider.animal.show()
	if is_kangaroo():
		arena.hud.hide()
		arena.race_hud.hide()
		arena.race_hud.set_process(false)
	for actor in arena.actors:
		actor.is_player = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func configure_replica() -> void:
	if game == 2:
		arena.spider.replica = true
	arena.set_physics_process(game == 1)
	if game == 0:
		arena.start_round()
		arena.set_physics_process(false)
	elif game == 4:
		arena.start()
		arena.traffic.set_physics_process(false)
		for body in shared_props:
			body.freeze = true
		for bot in arena.bots:
			bot.set_physics_process(false)
		for crash in arena.crashes.values():
			crash.set_physics_process(false)
		arena.hud.ready_requested.disconnect(arena.start)
		arena.hud.bots_toggled.disconnect(arena.set_bots_enabled)
	elif game == 1:
		arena.clock_replica = true
		arena.get_node("AmmoDirector").set_physics_process(false)
		for pickup in arena.pickups:
			pickup.set_physics_process(false)
			pickup.monitoring = false
	for i in arena.actors.size():
		var actor: Node3D = arena.actors[i]
		actor.set_physics_process(false)
		if actor is CharacterBody3D:
			actor.collision_layer = 0
			actor.collision_mask = 0
		if is_kangaroo():
			actor.mounted_contact.collision_layer = 0
			actor.mounted_contact.collision_mask = 0
			actor.network_replica = true
			actor.visible = i in occupied
	if game == 0:
		arena.hud.replay_pressed.disconnect(arena.start_round)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if game == 1 or is_kangaroo() else Input.MOUSE_MODE_VISIBLE

func receive_input(slot: int, move: Vector2, yaw: float, pitch: float, held: int) -> void:
	if not controls.has(slot) or not move.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var state: Dictionary = controls[slot]
	if held & 256:
		neutralize(slot)
		state.time = 0.0
		return
	held &= 255
	state.observing = true
	state.edges |= held & ~int(state.held)
	state.released |= int(state.held) & ~held
	state.held = held
	state.move = move.limit_length()
	state.yaw = wrapf(yaw, -PI, PI)
	state.pitch = clampf(pitch, -1.2, 1.1)
	state.time = 0.0

func neutralize(slot: int) -> void:
	if controls.has(slot):
		var state: Dictionary = controls[slot]
		state.observing = false
		state.move = Vector2.ZERO
		state.held = 0
		state.edges = 0
		state.released = 0
		if charge_states[slot].charging and game == 1:
			arena.actors[slot].focus_changed.emit(false)
		charge_states[slot].charging = false
		if game == KNIVES:
			knives.neutralize(slot)
		elif game == 0:
			arena.actors[slot].cancel_capture()
		elif game == 4:
			arena.actors[slot].grab.release()

func _ready() -> void:
	process_physics_priority = -20

func _physics_process(delta: float) -> void:
	if not authority or not initialized:
		return
	for slot in occupied:
		var state: Dictionary = controls[slot]
		state.time += delta
		if state.time > 0.6 and state.time - delta <= 0.6:
			neutralize(slot)
		var actor: Node3D = arena.actors[slot]
		match game:
			0:
				if arena.started and not arena.finished:
					if state.edges & 65:
						actor.request_capture(true, arena.passenger.phase == 0)
					if not state.held & 65 and state.released & 65:
						actor.request_capture(false, arena.passenger.phase == 0)
			1:
				apply_india(actor, state, charge_states[slot], delta)
			2, 3:
				actor.move_input = Vector2(state.move.x, -state.move.y)
				actor.jump_held = bool(state.held & 1)
				actor.view_yaw = state.yaw
			4:
				if arena.can_control(actor):
					var direction: Vector3 = arena.camera.ground_direction(state.move)
					if direction.length_squared() > 0.001:
						actor.view_yaw = atan2(-direction.x, -direction.z)
					actor.move_input = Vector2(0, -direction.length())
					actor.wants_sprint = bool(state.held & 2)
					actor.wants_crouch = bool(state.held & 4)
					if state.edges & 1:
						actor.jump_buffer = 0.12
					if state.edges & 64:
						arena.request_street_push(actor)
					if state.held & 128 and not actor.grab.busy() and actor.grab.cooldown <= 0:
						actor.grab.request()
					if state.released & 128:
						actor.grab.release()
			KNIVES:
				knives.apply_input(slot, state, delta)
		state.edges = 0
		state.released = 0

func apply_india(actor: Node3D, state: Dictionary, power: Dictionary, delta: float) -> void:
	if arena.countdown_left > 0:
		return
	actor.net_move = state.move
	actor.net_yaw = state.yaw
	actor.net_pressed = state.edges
	actor.net_held = state.held
	power.cooldown = maxf(0, power.cooldown - delta)
	if actor.health <= 0 or arena.finished:
		power.charging = false
	elif state.edges & 64 and power.cooldown <= 0 and actor.can_throw():
		power.charging = true
		power.charge = 0.0
		actor.focus_changed.emit(true)
	if power.charging:
		power.charge = minf(1, power.charge + delta / 1.15)
		if state.released & 64:
			var elevation := clampf(0.38 + state.pitch, 0.14, 1.1)
			var direction := Vector3(-sin(state.yaw) * cos(elevation), sin(elevation), -cos(state.yaw) * cos(elevation))
			arena.launch(direction * lerpf(9, 23, power.charge), actor)
			power.charging = false
			power.cooldown = 0.95
	actor.net_charging = power.charging

func snapshot() -> Dictionary:
	var state := {"actors": [], "finished": arena.finished, "match": arena.match_state()}
	if game == KNIVES:
		state["knives"] = knives.snapshot()
		return state
	for actor in arena.actors:
		var entry := {"p": actor.position}
		if game == 0:
			entry.merge({"photos": actor.photos, "raised": actor.raised, "progress": actor.progress, "eliminated": actor.eliminated})
		else:
			entry.merge({"v": actor.velocity, "y": actor.visual.rotation.y})
			if is_kangaroo():
				entry.merge({"ground": actor.is_on_floor(), "yaw": actor.view_yaw})
			if not is_kangaroo():
				entry.merge({"clip": actor.current_clip, "speed": actor.animator.speed_scale})
			if game == 1:
				entry.merge({"health": actor.health, "ammo": actor.ammo, "empty": actor.empty_time, "power": charge_states.get(arena.actors.find(actor), {}), "throw": actor.throw_delay})
			elif game == 4:
				entry.merge({"action": actor.action_time, "release": actor.release_time, "direction": actor.push_direction, "knock": actor.knockdown_time, "duration": actor.knockdown_duration, "extra": actor.knockdown_extra_hold, "fall": actor.push_pose.fall_yaw, "crash": arena.crashes[actor].active, "elapsed": arena.crashes[actor].elapsed, "grab_target": arena.actors.find(actor.grab.target), "grab_holder": arena.actors.find(actor.grab.holder), "grab_visual": arena.actors.find(actor.grab.visual_target.get_ref()) if actor.grab.visual_target != null else -1, "grab_windup": actor.grab.windup_time, "grab_fade": actor.grab.fade_time, "grab_weight": actor.grab.fade_weight, "grab_direction": actor.grab.direction, "push_target": arena.actors.find(actor.push_pose.target.get_ref()) if actor.push_pose.target != null else -1})
		state.actors.append(entry)
	if game == 0:
		state.merge({"countdown": arena.countdown_left, "time": arena.time_left, "phase": arena.passenger.phase, "sector": arena.passenger.sector, "remaining": arena.passenger.remaining, "warning": arena.passenger.warning_active})
	elif game == 1:
		state.merge({"countdown": arena.countdown_left, "time": arena.time_left})
		state["pickups"] = []
		state["projectiles"] = []
		for pickup in arena.pickups:
			state.pickups.append([pickup.position, pickup.cooldown, pickup.display.visible])
		for child in arena.get_children():
			if child.get_script() == PROJECTILE:
				state.projectiles.append([child.get_instance_id(), child.position])
	elif is_kangaroo():
		if arena.spider: state["spider"] = arena.spider.snapshot()
		state["race"] = [arena.race.countdown,arena.race.progress,arena.race.places,arena.race.total,arena.race.stages]
	elif game == 4:
		state["vehicles"] = []
		for vehicle in arena.traffic.vehicles:
			state.vehicles.append([vehicle.position, vehicle.model.rotation.y, vehicle.visible])
		state["props"] = []
		for body in shared_props:
			state.props.append(body.transform)
	return state

func apply_snapshot(state: Dictionary) -> void:
	if not initialized or authority:
		return
	if game == KNIVES:
		knives.apply_snapshot(state.knives, not snapshot_received)
		conclude(state)
		return
	if state.actors.size() != arena.actors.size():
		return
	if is_kangaroo():
		if arena.spider: arena.spider.sync(state.spider)
		arena.race.countdown = state.race[0]
		arena.race.progress = state.race[1]
		arena.race.places = state.race[2]
		arena.race.total = state.race[3]
		arena.race.stages = state.race[4]
	for i in arena.actors.size():
		var actor: Node3D = arena.actors[i]
		var entry: Dictionary = state.actors[i]
		if game == 0:
			var photo_changed: bool = actor.photos < entry.photos
			var caught: bool = not actor.eliminated and entry.eliminated
			actor.photos = entry.photos
			actor.eliminated = entry.eliminated
			actor.set_raised(entry.raised)
			actor.set_progress(entry.progress)
			if photo_changed:
				actor.photo_taken.emit()
			if caught:
				actor.caught.emit()
		else:
			if not snapshot_received or actor.position.distance_to(entry.p) > 5:
				actor.position = entry.p
			actor.velocity = entry.v
			actor.visual.rotation.y = entry.y
			if is_kangaroo():
				if actor.replicated_grounded != entry.ground:
					if entry.ground:
						actor.landed.emit()
					elif actor.velocity.y > 0:
						actor.jumped.emit()
				actor.replicated_grounded = entry.ground
				actor.view_yaw = entry.yaw
			if not is_kangaroo():
				actor.play_clip(entry.clip, entry.speed)
			if game == 1:
				if actor.health != entry.health:
					actor.health = entry.health
					actor.health_changed.emit(actor.health)
					actor.hit_received.emit(entry.clip == "Hit Head")
				actor.ammo = entry.ammo
				actor.empty_time = entry.empty
				actor.throw_delay = entry.throw
				if i == local_slot and not entry.power.is_empty():
					arena.charging = entry.power.charging
					arena.charge = entry.power.charge
			elif game == 4:
				actor.action_time = entry.action
				actor.release_time = entry.release
				actor.push_pose.direction = entry.direction
				actor.knockdown_time = entry.knock
				actor.knockdown_duration = entry.duration
				actor.knockdown_extra_hold = entry.extra
				actor.push_pose.fall_yaw = entry.fall
				actor.push_pose.crash_fall = entry.crash
				actor.push_pose.crash_elapsed = entry.elapsed
				arena.refresh_marker(actor)
				actor.grab.target = arena.actors[entry.grab_target] if entry.grab_target >= 0 else null
				actor.grab.holder = arena.actors[entry.grab_holder] if entry.grab_holder >= 0 else null
				actor.grab.visual_target = weakref(arena.actors[entry.grab_visual]) if entry.grab_visual >= 0 else null
				actor.grab.windup_time = entry.grab_windup
				actor.grab.fade_time = entry.grab_fade
				actor.grab.fade_weight = entry.grab_weight
				actor.grab.direction = entry.grab_direction
				actor.push_pose.set_target(arena.actors[entry.push_target] if entry.push_target >= 0 else null)
	targets = state.actors
	if game == 0:
		var passenger: Node3D = arena.passenger
		if passenger.phase != state.phase or passenger.sector != state.sector:
			passenger.phase = state.phase
			passenger.sector = state.sector
			arena.refresh_passenger(state.phase, state.sector)
		if state.warning and not passenger.warning_active:
			passenger.distraction_ending.emit(maxf(0.001, state.remaining))
		passenger.warning_active = state.warning
		passenger.remaining = state.remaining
		arena.sync_countdown(state.get("countdown",0.0))
		arena.time_left = state.time
		arena.publish_time()
	elif game == 1:
		arena.countdown_left = state.countdown
		arena.time_left = state.time
		for i in arena.pickups.size():
			var pickup: Node3D = arena.pickups[i]
			var item: Array = state.pickups[i]
			pickup.position = item[0]
			pickup.cooldown = item[1]
			if pickup.was_available != (pickup.cooldown <= 0):
				pickup.update_availability()
			pickup.display.visible = item[2]
		update_projectiles(state.projectiles)
	elif game == 4:
		vehicle_targets = state.vehicles
		for i in mini(shared_props.size(), state.props.size()):
			shared_props[i].transform = state.props[i]
	conclude(state)

func conclude(state: Dictionary) -> void:
	arena.apply_match_state(state.match)
	if state.finished and not finished:
		finished = true
		arena.finish_replica()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	snapshot_received = true

func apply_presentation_event(kind: String, data: Array) -> void:
	if game == KNIVES:
		knives.apply_event(kind, data)
	elif kind == "impact" and game == 1:
		var target: Node = arena.get_node_or_null(data[2]) if not data[2].is_empty() else null
		arena.effects.play(data[0], data[1], target)
	elif kind == "miss" and game == 0:
		arena.actors[data[0]].focus_missed.emit()
	elif kind == "outback_contact" and is_kangaroo():
		arena.contacts[data[0]].play(data[1],data[2],data[3],data[4])
	elif kind == "mount_reset" and is_kangaroo():
		var actor: Node3D = arena.actors[data[0]]
		actor.position = data[2]
		actor.presentation_reset.emit()
		if data[0] == local_slot:
			local_yaw = data[1]

func update_projectiles(items: Array) -> void:
	var present := {}
	for item in items:
		var id: int = item[0]
		present[id] = true
		if not projectile_views.has(id):
			if shot_material == null:
				shot_material = StandardMaterial3D.new()
				shot_material.albedo_color = Color("754329")
			var visual := preload("res://scripts/projectile_visual.gd").create(shot_material)
			arena.add_child(visual)
			projectile_views[id] = visual
		projectile_views[id].position = item[1]
	for id in projectile_views.keys():
		if not present.has(id):
			projectile_views[id].queue_free()
			projectile_views.erase(id)

func preview_buttons(buttons: int) -> void:
	if game == 0:
		var held: bool = bool(buttons & 65) and not arena.player.eliminated and not finished
		if held and not local_capture_held:
			local_capture_time = 0.0
		local_capture_held = held

func _process(delta: float) -> void:
	if authority or not initialized:
		return
	if game == KNIVES:
		knives.process(delta, local_yaw, local_pitch)
		return
	if game == 0:
		if local_capture_held:
			local_capture_time += delta
		arena.hud.focus_ring.preview_capture(local_capture_held and arena.passenger.phase == 0, local_capture_time)
	if game == 1 or is_kangaroo():
		arena.yaw = local_yaw
		arena.pitch = local_pitch
	if game != 0 and not targets.is_empty():
		var weight := 1.0 - exp(-24.0 * delta)
		for i in targets.size():
			arena.actors[i].position = arena.actors[i].position.lerp(targets[i].p, weight)
	if game == 4:
		for i in vehicle_targets.size():
			var vehicle: Node3D = arena.traffic.vehicles[i]
			var target: Array = vehicle_targets[i]
			vehicle.position = target[0] if vehicle.position.distance_to(target[0]) > 5 else vehicle.position.lerp(target[0], 1.0 - exp(-24 * delta))
			vehicle.model.rotation.y = target[1]
			vehicle.visible = target[2]
