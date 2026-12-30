extends Node3D
## Coastal return only. Each ring is perpendicular to the intended crossing.
const FRACTION := .30
const RADIUS := 1.55
const FLIGHT := .86
var gates: Dictionary = {}
var crossings: Array[Dictionary] = []
var race: RefCounted
var slot: int

func setup(route: Node, settings: Resource, state: RefCounted, local_slot: int) -> void:
	race = state
	slot = local_slot
	var gravity: float = settings.gravity*settings.METERS_PER_UNIT
	var jump: float = settings.jump_speed*settings.METERS_PER_UNIT
	var hoop := TorusMesh.new()
	hoop.inner_radius = RADIUS
	hoop.outer_radius = RADIUS+.105
	hoop.rings = 48
	hoop.ring_segments = 8
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ff831f")
	gold.emission_enabled = true
	gold.emission = Color("ffb224")
	gold.emission_energy_multiplier = .68
	hoop.material = gold
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.albedo_color = Color("fff5cd")
	var stripe := BoxMesh.new()
	stripe.size = Vector3(.51,.115,.12)
	stripe.material = flash
	for i in range(1,route.get_child_count()):
		var start: Vector3 = route.get_child(i).global_position
		var end: Vector3 = route.get_child(i-1).global_position
		var flat := (end-start)*Vector3(1,0,1)
		# Allow a small run-up on the launch deck before adding a ring.
		var fastest: float = (flat.length()-.45)/settings.speed_limit
		var t := maxf(fastest,jump/gravity)
		if jump*t-.5*gravity*t*t >= end.y-start.y: continue
		var direction := flat.normalized()
		var center := start+flat*FRACTION+Vector3.UP*2.22
		# Extra velocity acts only over the remaining portion of the flight.
		var lift := (end.y-start.y-jump*FLIGHT+.5*gravity*FLIGHT*FLIGHT)/(FLIGHT*(1.-FRACTION))
		gates[route.get_child(i).name] = {"center":center,"direction":direction,"lift":lift}
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.global_position = center
		pivot.rotation.y = atan2(-direction.x,-direction.z)
		var ring := MeshInstance3D.new()
		ring.mesh = hoop
		ring.rotation.x = PI*.5
		pivot.add_child(ring)
		for side in [-1,1]:
			for row in 2:
				var arrow := MeshInstance3D.new()
				arrow.mesh = stripe
				arrow.position = Vector3(side*.205,-1.16+row*.28,0)
				arrow.rotation.z = -side*.59
				pivot.add_child(arrow)
		crossings.append(gates[route.get_child(i).name])
	visible = false

func _process(_delta: float) -> void:
	var show_rings: bool = race.returning(slot)
	if visible != show_rings: visible = show_rings

func crossing(from: Vector3,to: Vector3) -> float:
	for gate in crossings:
		var dir: Vector3 = gate.direction
		var offset: Vector3 = from+Vector3.UP*.95-gate.center
		var before := offset.dot(dir)
		var travel := to-from
		var along := travel.dot(dir)
		if before>=0. or before+along<0.: continue
		if (offset-travel*(before/along)).length_squared() <= RADIUS*RADIUS:
			return gate.lift
	return 0.
