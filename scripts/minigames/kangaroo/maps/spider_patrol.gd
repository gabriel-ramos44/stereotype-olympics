extends RefCounted
## Authority-only attention and movement. All positions are local to the patrol path.
enum Mode { WALK, WATCH, WARN, DASH, RETURN, REST }
const SAMPLE := .2
var mode := Mode.WALK
var target := -1
var gaze := PackedFloat32Array()
var sample_time := 0.
var elapsed := 0.
var lost := 0.
var destination := Vector3.ZERO
var anchor := Vector3.ZERO
var distance := 0.
var position := Vector3.ZERO
var yaw := 0.
var gait := 0.
var raised := 0.
var path: Path3D

func _init(owner: Path3D) -> void:
	path = owner
	position = path.curve.sample_baked(0)
	anchor = position
	gaze.resize(6)

func change(next: int) -> void:
	mode = next
	elapsed = 0.
	if next == Mode.REST:
		target = -1
		gaze.fill(0.)
		lost = 0.

func fall(slot: int, point: Vector3) -> void:
	if mode in [Mode.DASH, Mode.RETURN, Mode.REST]: return
	var local := path.to_local(point)
	local.y = position.y
	if position.distance_to(local) <= 14.:
		target = slot
		destination = local
		change(Mode.DASH)

func scan(actors: Array[CharacterBody3D], looks: Dictionary, local_camera: Camera3D, height: float) -> void:
	if mode not in [Mode.WALK,Mode.WATCH,Mode.WARN]: return
	var focus := path.to_global(position+Vector3.UP*height)
	var best := -1
	var nearest := INF
	for i in actors.size():
		var actor := actors[i]
		var eye := actor.global_position+Vector3.UP*1.86
		var forward := Vector3.ZERO
		if actor.active and looks.has(i):
			var state: Dictionary = looks[i]
			if state.time < .6 and state.get("observing",false):
				forward = -Basis.from_euler(Vector3(state.pitch,state.yaw,0)).z
		elif actor.active and actor.is_player and looks.is_empty():
			eye = local_camera.global_position
			forward = -local_camera.global_basis.z
		var gap := focus-eye
		var seen := gap.length_squared()<32.*32. and forward.dot(gap.normalized())>cos(deg_to_rad(9.))
		if seen:
			var ray := PhysicsRayQueryParameters3D.create(eye,focus,1)
			seen = path.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		gaze[i] = gaze[i]+SAMPLE if seen else 0.
		if gaze[i] < .59: continue
		if best < 0 or gaze[i]>gaze[best] or (gaze[i]==gaze[best] and gap.length_squared()<nearest):
			best = i
			nearest = gap.length_squared()
	if mode == Mode.WALK and best >= 0:
		target = best
		change(Mode.WATCH)
	if target < 0: return
	if gaze[target] == 0:
		lost += SAMPLE
		if lost >= .6: change(Mode.REST)
		return
	lost = 0.
	destination = path.to_local(actors[target].global_position)
	if gaze[target] >= 2.99:
		change(Mode.DASH)
	elif gaze[target] >= 1.49 and mode == Mode.WATCH:
		change(Mode.WARN)

static func bed_height(point: Vector3) -> float:
	var x := point.x
	var z := point.z
	return -8.8+sin(x*.095+sin(z*.08))+.72*cos(z*.12+x*.036)+.25*sin(x*.34-z*.23)

func advance(delta: float, speed: float) -> void:
	elapsed += delta
	var old := position
	var facing := destination-position
	match mode:
		Mode.WALK, Mode.REST:
			distance = fmod(distance+delta*speed,path.curve.get_baked_length())
			position = path.curve.sample_baked(distance)
			anchor = position
			facing = path.curve.sample_baked(fmod(distance+.12,path.curve.get_baked_length()))-position
			if mode == Mode.REST and elapsed >= 5.: change(Mode.WALK)
		Mode.DASH, Mode.RETURN:
			var goal := destination if mode == Mode.DASH else anchor
			goal.y = position.y
			facing = goal-position
			position = position.move_toward(goal,delta*(6.8 if mode == Mode.DASH else 2.7))
			position.y = bed_height(position)
			if mode == Mode.DASH and (elapsed >= .85 or facing.length()<.3):
				change(Mode.RETURN)
			elif mode == Mode.RETURN and facing.length()<.07:
				position = anchor
				change(Mode.REST)
	if absf(facing.x)+absf(facing.z)>.001:
		yaw = lerp_angle(yaw,atan2(-facing.x,-facing.z),1.-exp(-delta*12.))
	gait += old.distance_to(position)*8.
	raised = move_toward(raised,1. if mode==Mode.WARN else 0.,delta*4.)
