extends RefCounted
const SECTION_LENGTH := 23.5
const START_Z := 10.0

static func finish_z(count: int) -> float:
	return START_Z - SECTION_LENGTH * count

static func crossing_leg(z: float, count: int) -> Vector2:
	for section in count:
		var offset := -SECTION_LENGTH * section
		if z > -1.5 + offset:
			return Vector2(8.0 + offset, -2.0 + offset)
		if z > -13.2 + offset or section == count - 1:
			return Vector2(-2.0 + offset, -13.5 + offset - (0.6 if section == count - 1 else 0.0))
	return Vector2(finish_z(count), finish_z(count))
