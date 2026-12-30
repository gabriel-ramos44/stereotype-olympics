extends RefCounted
## Reading variants belong to the passenger's presentation, not its attention rules.

const PhoneAnimation = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")
const Attention = preload("res://scripts/minigames/japan_subway/subway_passenger.gd")
const Turns = preload("res://scripts/minigames/japan_subway/subway_passenger_turn.gd")
const WATCH_IDLES := ["Idle", "Idle Fold Arms", "Idle Look Around", "Idle No"]
const PROFILES := [
	{"source": "Idle", "wrist": Vector3(0, -0.12, 0.40), "tilt": 0.22},
	{"source": "Idle", "wrist": Vector3(0, -0.30, 0.32), "tilt": 0.65},
	{"source": "Idle Fold Arms", "wrist": Vector3(-0.04, -0.20, 0.37), "tilt": 0.40},
	{"source": "Idle Look Around", "wrist": Vector3(0.05, -0.27, 0.34), "tilt": 0.55},
]

static func add_clips(animator: AnimationPlayer, skeleton: Skeleton3D, library: AnimationLibrary, modular := false) -> void:
	Turns.add_clips(animator, skeleton, library)
	for index in range(WATCH_IDLES.size()):
		var idle: Animation = animator.get_animation(WATCH_IDLES[index]).duplicate()
		idle.loop_mode = Animation.LOOP_LINEAR
		library.add_animation("PassengerWatch%d" % index, idle)
	for index in range(PROFILES.size()):
		var profile: Dictionary = PROFILES[index]
		var hold := PhoneAnimation.build(animator, skeleton, profile["source"], false, profile, modular)
		library.add_animation("Passenger%dCapture" % index, hold)
		library.add_animation("Passenger%dRaise" % index, PhoneAnimation.transition(animator, skeleton, profile["source"], hold, true))
		library.add_animation("Passenger%dLower" % index, PhoneAnimation.transition(animator, skeleton, profile["source"], hold, false))
		library.add_animation("Passenger%dCue" % index, make_cue(skeleton, hold))

static func make_cue(skeleton: Skeleton3D, hold: Animation) -> Animation:
	var result: Animation = hold.duplicate()
	result.length = Attention.MAX_CUE_DURATION
	result.loop_mode = Animation.LOOP_NONE
	var head := skeleton.find_bone("Head")
	for track in range(result.get_track_count()):
		var path := result.track_get_path(track)
		if result.track_get_type(track) != Animation.TYPE_ROTATION_3D or path.get_subname_count() == 0 or path.get_subname(0) != "Head":
			continue
		var reading := hold.rotation_track_interpolate(track, 0.0)
		PhoneAnimation.set_global_basis(skeleton, head, Basis.IDENTITY)
		var alert := skeleton.get_bone_pose_rotation(head)
		result.remove_track(track)
		var next := result.add_track(Animation.TYPE_ROTATION_3D)
		result.track_set_path(next, path)
		result.rotation_track_insert_key(next, 0.0, reading)
		result.rotation_track_insert_key(next, result.length * 0.7, alert)
		result.rotation_track_insert_key(next, result.length, alert)
		break
	return result
