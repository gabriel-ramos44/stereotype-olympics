extends RefCounted
## Small groups share a pace; followers recover spacing after traffic interruptions.
const MAX_MEMBERS := 3
const PER_CORRIDOR := 6
var traffic: Node3D
var groups: Array[Dictionary] = []
var membership := {}

func reset(rng: RandomNumberGenerator) -> void:
	groups.clear()
	membership.clear()
	for corridor in traffic.CORRIDORS.size():
		var phase := rng.randf_range(-traffic.LIMIT, traffic.LIMIT)
		# Shared corridor pace keeps random crossing gaps from immediately collapsing.
		var pace: float = (12.0 + corridor) * rng.randf_range(0.95, 1.05)
		var corridor_groups := []
		var assigned := 0
		var internal_length := 0.0
		var weight_total := 0.0
		while assigned < PER_CORRIDOR:
			var count := rng.randi_range(1, mini(MAX_MEMBERS, PER_CORRIDOR - assigned))
			var group := {"members": [], "pace": pace, "spacings": [0.0], "weight": rng.randf_range(0.5, 1.8)}
			weight_total += group.weight
			for slot in count:
				var bike = traffic.vehicles[24 + corridor * PER_CORRIDOR + assigned + slot]
				if slot > 0:
					var spacing := rng.randf_range(2.6, 5.5)
					group.spacings.append(spacing)
					internal_length += spacing
				bike.cruise_speed = pace
				group.members.append(bike)
				membership[bike] = {"group": group, "slot": slot}
			assigned += count
			corridor_groups.append(group)
			groups.append(group)
		# Allocate the remaining road length as unequal gaps between groups, including
		# the seam at the recycling boundary. No random placement into occupied space.
		var extra: float = traffic.LIMIT * 2.0 - internal_length - corridor_groups.size() * 8.0
		var offset := 0.0
		for group in corridor_groups:
			for slot in group.members.size():
				var bike: AnimatableBody3D = group.members[slot]
				offset += group.spacings[slot]
				bike.initial_x = wrapf(phase - bike.direction * offset, -traffic.LIMIT, traffic.LIMIT)
			offset += 8.0 + extra * group.weight / weight_total

func desired_speed(bike: AnimatableBody3D) -> float:
	if not membership.has(bike):
		return bike.cruise_speed
	var entry: Dictionary = membership[bike]
	if entry.slot == 0:
		return bike.cruise_speed
	var group: Dictionary = entry.group
	var ahead: AnimatableBody3D = group.members[entry.slot - 1]
	var gap: float = (ahead.position.x - bike.position.x) * bike.direction
	# Follow across the offscreen recycling boundary without teleporting the group.
	if gap < -traffic.LIMIT:
		gap += traffic.LIMIT * 2.0 + bike.dimensions.x
	return clampf(ahead.speed + (gap - group.spacings[entry.slot]) * 1.4, 0, bike.cruise_speed + 2.0)
