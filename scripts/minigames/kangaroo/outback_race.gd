extends RefCounted
## Distances along both branches share the same start and merge offsets.
var main := Curve3D.new()
var inner := Curve3D.new()
var split := 0.0
var merge := 0.0
signal recovery_changed(actor: CharacterBody3D, origin: Vector3, yaw: float)
signal arrived(index: int)
enum Stage { OUT, CHECKED, RETURN, BACK_CHECKED, DONE, SECOND_CHECKED, BACK_SECOND }
var circuit := false
var second_checkpoint: Node3D
var milestones := PackedFloat32Array()
var stages := PackedInt32Array()
var turn: Node3D
var home: Node3D
var checkpoint: Node3D
var turn_origin: Vector3
var turn_yaw: float
var countdown := 0.0
var progress := PackedFloat32Array()
var places := PackedInt32Array()
var arrivals: Array[int] = []
## Seconds taken by each arrival, in the same order.
var finish_times: Array[float] = []
var elapsed := 0.0
var total := 0
var sections := PackedFloat32Array()

func _init(course: Node3D, count: int) -> void:
	circuit = course.has_node("Route/Landing5")
	turn = course.get_node("PrecisionFinale/Finish" if circuit else "Finish")
	home = course.get_node("Start")
	checkpoint = course.get_node("TowerClimb/Landing2" if circuit else "Landing3")
	if circuit:
		second_checkpoint = course.get_node("Spiral/Landing4")
	stages.resize(count)
	turn_origin = course.get_node("Route/Finish").global_position
	var towards: Vector3 = course.get_node("Route").get_child(-2).global_position-turn_origin
	turn_yaw = atan2(-towards.x,-towards.z)
	main.add_point(course.spawn_position())
	for marker in course.get_node("Route").get_children():
		main.add_point(marker.global_position)
	var entry: Vector3 = course.get_node("Route/Landing2").global_position
	var exit_point: Vector3 = course.get_node("Route/Landing3").global_position
	split = main.get_closest_offset(entry)
	merge = main.get_closest_offset(exit_point)
	for i in range(1,6 if circuit else 5):
		var landing: Node3D = course.get_node("Route/Landing%d" % i)
		sections.append(main.get_closest_offset(landing.global_position)/main.get_baked_length())
	if circuit:
		milestones = PackedFloat32Array([sections[1]*.5,sections[3]*.5,.5,1.-sections[3]*.5,1.-sections[1]*.5])
	else:
		milestones = PackedFloat32Array([sections[2]*.5,.5,1.-sections[2]*.5])
	inner.add_point(entry)
	for marker in course.get_node("InnerRoute").get_children():
		inner.add_point(marker.global_position)
	inner.add_point(exit_point)
	progress.resize(count)
	places.resize(count)

func restart(seconds: float) -> void:
	countdown = seconds
	elapsed = 0.0
	arrivals.clear()
	finish_times.clear()
	stages.fill(Stage.OUT)
	progress.fill(0)
	places.fill(1)

func distance_fraction(point: Vector3) -> float:
	var distance := main.get_closest_offset(point)
	if distance >= split-5.0 and distance <= merge+5.0:
		var short := inner.get_closest_offset(point)
		if point.distance_squared_to(inner.sample_baked(short)) < point.distance_squared_to(main.sample_baked(distance)):
			distance = lerpf(split,merge,short/inner.get_baked_length())
	return minf(.999,distance/main.get_baked_length())

func returning(i: int) -> bool:
	return stages[i] in [Stage.RETURN,Stage.BACK_SECOND,Stage.BACK_CHECKED]

func _touch(i: int, actor: CharacterBody3D, body: Object) -> void:
	if circuit:
		if body == turn and stages[i] == Stage.SECOND_CHECKED:
			stages[i] = Stage.RETURN
			recovery_changed.emit(actor,turn_origin,turn_yaw)
		elif body == second_checkpoint and stages[i] == Stage.RETURN:
			stages[i] = Stage.BACK_SECOND
			_reverse_checkpoint(actor,second_checkpoint,31)
		elif body == checkpoint and stages[i] == Stage.BACK_SECOND:
			stages[i] = Stage.BACK_CHECKED
			_reverse_checkpoint(actor,checkpoint,15)
		elif body == home and stages[i] == Stage.BACK_CHECKED:
			stages[i] = Stage.DONE
			arrive(i,elapsed)
		elif (body == checkpoint and stages[i] == Stage.OUT) or (body == second_checkpoint and stages[i] in [Stage.OUT,Stage.CHECKED]):
			var pad := body as Node3D
			stages[i] = Stage.CHECKED if pad == checkpoint else Stage.SECOND_CHECKED
			recovery_changed.emit(actor,pad.to_global(pad.get_meta("checkpoint_origin")),pad.get_meta("checkpoint_yaw"))
		return
	if body == turn and stages[i] < Stage.RETURN:
		stages[i] = Stage.RETURN
		recovery_changed.emit(actor,turn_origin,turn_yaw)
	elif body == checkpoint and stages[i] in [Stage.OUT,Stage.RETURN]:
		var returning := stages[i] == Stage.RETURN
		stages[i] = Stage.BACK_CHECKED if returning else Stage.CHECKED
		var yaw: float = checkpoint.get_meta("checkpoint_yaw")
		recovery_changed.emit(actor,checkpoint.to_global(checkpoint.get_meta("checkpoint_origin")),yaw+(PI if returning else 0.))
	elif body == home and stages[i] >= Stage.RETURN:
		stages[i] = Stage.DONE
		arrive(i,elapsed)

## Online replicas also call this, with the time from the server.
func arrive(i: int, seconds: float) -> void:
	arrivals.append(i)
	finish_times.append(seconds)
	arrived.emit(i)

## Progress between the last checkpoint reached and the next one required.
func credited(i: int, value: float) -> float:
	var last := milestones.size()-1
	match stages[i]:
		Stage.OUT:
			return minf(value,milestones[1])
		Stage.CHECKED:
			return clampf(value,milestones[0],milestones[1])
		Stage.SECOND_CHECKED:
			return clampf(value,milestones[1],.5)
		Stage.RETURN:
			return clampf(value,.5,milestones[last-1] if circuit else .999)
		Stage.BACK_SECOND:
			return clampf(value,milestones[last-1],milestones[last])
	return clampf(value,milestones[last],.999)

func _reverse_checkpoint(actor: CharacterBody3D, pad: Node3D, previous: int) -> void:
	var origin := pad.to_global(pad.get_meta("checkpoint_origin"))
	var direction := main.get_point_position(previous+1)-origin
	recovery_changed.emit(actor,origin,atan2(-direction.x,-direction.z))

func update(actors: Array[CharacterBody3D]) -> void:
	total = 0
	for i in actors.size():
		var actor := actors[i]
		if not actor.active: continue
		total += 1
		if countdown > 0 or i in arrivals: continue
		if actor.is_on_floor() and not actor.reset_pending:
			for k in actor.get_slide_collision_count():
				var hit := actor.get_slide_collision(k)
				if hit.get_normal().y > .7:
					_touch(i,actor,hit.get_collider())
					if stages[i] == Stage.DONE: break
		var fraction := distance_fraction(actor.global_position)
		if stages[i] == Stage.DONE:
			progress[i] = 1.
		elif returning(i):
			progress[i] = credited(i,.5 if fraction >= .999 else 1.-fraction*.5)
		else:
			progress[i] = credited(i,fraction*.5)
	for i in actors.size():
		if not actors[i].active: continue
		if i in arrivals:
			places[i] = finish_times.bsearch(finish_times[arrivals.find(i)])+1
			continue
		places[i] = 1
		for j in actors.size():
			if actors[j].active and progress[j] > progress[i]+.00001:
				places[i] += 1
