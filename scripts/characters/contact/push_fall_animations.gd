extends RefCounted
## Builds immutable fall/get-up clips once, from the original rig animations.
const DURATION := 0.9
const FALL_END := 0.34
const JOIN_END := 0.42
const EXTRA_HOLDS := [0.0, 0.15, 0.30]

static func pose_time(elapsed: float, extra_hold: float) -> float:
	if elapsed <= FALL_END:
		return elapsed
	return maxf(FALL_END, elapsed - extra_hold)

static func clip_name(forward_clip: bool, variant: int) -> String:
	var base := "Push Fall Forward" if forward_clip else "Push Fall Back"
	return base if variant == 0 else base + " Hold %d" % variant

static func add_to(library: AnimationLibrary, source: AnimationPlayer) -> void:
	for variant in EXTRA_HOLDS.size():
		library.add_animation(clip_name(false, variant), compose(source, "Death 01", 1.55, "Lay To Idle", EXTRA_HOLDS[variant]))
		library.add_animation(clip_name(true, variant), compose(source, "Death 02", 1.60, "Crawl Exit", EXTRA_HOLDS[variant]))
	library.add_animation("Traffic Fall Back", crash_clip(source, "Death 01", 1.55))
	library.add_animation("Traffic Fall Forward", crash_clip(source, "Death 02", 1.60))

static func crash_clip(source: AnimationPlayer, falling: String, fall_end: float) -> Animation:
	# Only the fall and a floor hold: getting up is replaced by the later respawn.
	var fall := source.get_animation(falling)
	var idle := source.get_animation("Idle")
	var result := Animation.new()
	result.length = 1.2
	result.loop_mode = Animation.LOOP_NONE
	for track in fall.get_track_count():
		var type := fall.track_get_type(track)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var path := fall.track_get_path(track)
		var reference_track := idle.find_track(path, type)
		if reference_track < 0:
			continue
		var output := result.add_track(type)
		result.track_set_path(output, path)
		for sample in 109:
			var time := 1.2 * sample / 108.0
			var source_time := minf(time / 0.4, 1.0) * fall_end
			match type:
				Animation.TYPE_ROTATION_3D:
					result.rotation_track_insert_key(output, time, fall.rotation_track_interpolate(track, source_time))
				Animation.TYPE_POSITION_3D:
					var position := fall.position_track_interpolate(track, source_time)
					if path.get_subname_count() == 0 or path.get_subname(0) == "Hips":
						var reference := idle.position_track_interpolate(reference_track, 0)
						position.x = reference.x
						position.z = reference.z
					result.position_track_insert_key(output, time, position)
				Animation.TYPE_SCALE_3D:
					result.scale_track_insert_key(output, time, fall.scale_track_interpolate(track, source_time))
	return result

static func compose(source: AnimationPlayer, falling: String, fall_end: float, rising: String, extra_hold := 0.0) -> Animation:
	var fall := source.get_animation(falling)
	var rise := source.get_animation(rising)
	var idle := source.get_animation("Idle")
	var result := Animation.new()
	result.length = DURATION + extra_hold
	result.loop_mode = Animation.LOOP_NONE
	for track in fall.get_track_count():
		var type := fall.track_get_type(track)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var path := fall.track_get_path(track)
		var rise_track := rise.find_track(path, type)
		var idle_track := idle.find_track(path, type)
		if rise_track < 0 or idle_track < 0:
			continue
		var output := result.add_track(type)
		result.track_set_path(output, path)
		# 90 Hz authoring is setup-only. Runtime uses ordinary shared animation keys.
		var sample_count := ceili(result.length * 90.0)
		for sample in sample_count + 1:
			var time := result.length * sample / sample_count
			var pose := pose_time(time, extra_hold)
			var fall_time := minf(pose / FALL_END, 1.0) * fall_end
			var rise_time := clampf((pose - JOIN_END) / (DURATION - JOIN_END), 0, 1) * rise.length
			var blend := smoothstep(FALL_END, JOIN_END, pose)
			match type:
				Animation.TYPE_ROTATION_3D:
					var rotation := fall.rotation_track_interpolate(track, fall_time).slerp(rise.rotation_track_interpolate(rise_track, rise_time), blend)
					result.rotation_track_insert_key(output, time, rotation)
				Animation.TYPE_POSITION_3D:
					var position := fall.position_track_interpolate(track, fall_time).lerp(rise.position_track_interpolate(rise_track, rise_time), blend)
					# Root translation never moves the collider or duplicates knockback.
					if path.get_subname_count() == 0 or path.get_subname(0) == "Hips":
						var reference := idle.position_track_interpolate(idle_track, 0)
						position.x = reference.x
						position.z = reference.z
					result.position_track_insert_key(output, time, position)
				Animation.TYPE_SCALE_3D:
					result.scale_track_insert_key(output, time, fall.scale_track_interpolate(track, fall_time).lerp(rise.scale_track_interpolate(rise_track, rise_time), blend))
	return result
