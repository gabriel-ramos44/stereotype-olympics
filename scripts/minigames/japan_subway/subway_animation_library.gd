extends RefCounted
## Builds the subway clips once; runtime presentation only selects shared animations.

const PhoneAnimation = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")
const PassengerAnimation = preload("res://scripts/minigames/japan_subway/subway_passenger_animation.gd")
const PepperAnimation = preload("res://scripts/minigames/japan_subway/subway_pepper_animation.gd")
const FaintAnimation = preload("res://scripts/minigames/japan_subway/subway_faint_animation.gd")
const SEATED_VARIANTS := [
	"Sitting Idle", "Anrico Sitting 03", "Anrico Sitting 04",
	"Anrico Sitting 07", "Anrico Sitting 10", "Anrico Sitting 02",
	"Sitting Idle 02", "Sitting Idle 03", "Sitting Nodding", "Sitting Talking",
]

static var library: AnimationLibrary
static var base15_library: AnimationLibrary

static func get_library(animator: AnimationPlayer, skeleton: Skeleton3D) -> AnimationLibrary:
	if library == null:
		library = build_library(animator, skeleton)
	return library

static func for_base15(model: PackedScene, animator: AnimationPlayer, rig: Skeleton3D) -> AnimationLibrary:
	if not base15_library:
		# Bake phone IK with Base15 limb lengths and the original seated clips.
		var donor := model.instantiate()
		var source: AnimationPlayer = donor.get_node("AnimationPlayer")
		for key in animator.get_animation_library_list():
			animator.remove_animation_library(key)
		animator.add_animation_library("", source.get_animation_library(""))
		donor.free()
		base15_library = build_library(animator, rig, true)
	return base15_library

static func build_library(animator: AnimationPlayer, skeleton: Skeleton3D, modular := false) -> AnimationLibrary:
	var clips := AnimationLibrary.new()
	for key in ["Idle", "Hit Head", "Celebration"]:
		var animation: Animation = animator.get_animation(key).duplicate()
		animation.loop_mode = Animation.LOOP_LINEAR if key == "Idle" else Animation.LOOP_NONE
		clips.add_animation(key, animation)
	var standing_hold := PhoneAnimation.build(animator, skeleton, "Idle", false, {}, modular)
	clips.add_animation("PhoneHold", standing_hold)
	clips.add_animation("PhoneRaise", PhoneAnimation.transition(animator, skeleton, "Idle", standing_hold, true))
	clips.add_animation("PhoneLower", PhoneAnimation.transition(animator, skeleton, "Idle", standing_hold, false))
	PassengerAnimation.add_clips(animator, skeleton, clips, modular)
	PepperAnimation.add_clip(animator, skeleton, clips)
	for index in range(SEATED_VARIANTS.size()):
		var base: Animation = animator.get_animation(SEATED_VARIANTS[index])
		var idle: Animation = base.duplicate()
		idle.loop_mode = Animation.LOOP_LINEAR
		clips.add_animation("Seat%dIdle" % index, idle)
		clips.add_animation("Seat%dFaint" % index, FaintAnimation.build(animator, skeleton, SEATED_VARIANTS[index]))
		var hold := PhoneAnimation.build(animator, skeleton, SEATED_VARIANTS[index], true, {}, modular)
		clips.add_animation("Seat%dCapture" % index, hold)
		clips.add_animation("Seat%dRaise" % index, PhoneAnimation.transition(animator, skeleton, SEATED_VARIANTS[index], hold, true))
		clips.add_animation("Seat%dLower" % index, PhoneAnimation.transition(animator, skeleton, SEATED_VARIANTS[index], hold, false))
		clips.add_animation("Seat%dReact" % index, FaintAnimation.build(animator, skeleton, SEATED_VARIANTS[index], true))
		var celebration := seated_action(base, animator.get_animation("Celebration"), skeleton)
		celebration.loop_mode = Animation.LOOP_NONE
		clips.add_animation("Seat%dCelebrate" % index, celebration)
	for key in clips.get_animation_list():
		preload("res://scripts/character_animations.gd").limit_finger_curl(clips.get_animation(key), skeleton)
	return clips

static func seated_action(base: Animation, upper: Animation, skeleton: Skeleton3D) -> Animation:
	var combined: Animation = base.duplicate()
	combined.length = upper.length
	for track in range(combined.get_track_count() - 1, -1, -1):
		if is_upper_rotation(combined, track, skeleton):
			combined.remove_track(track)
	for track in range(upper.get_track_count()):
		if is_upper_rotation(upper, track, skeleton):
			upper.copy_track(track, combined)
	return combined

static func is_upper_rotation(animation: Animation, track: int, skeleton: Skeleton3D) -> bool:
	if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
		return false
	var path := animation.track_get_path(track)
	if path.get_subname_count() == 0:
		return false
	var bone := skeleton.find_bone(path.get_subname(0))
	var spine := skeleton.find_bone("Spine")
	while bone >= 0:
		if bone == spine:
			return true
		bone = skeleton.get_bone_parent(bone)
	return false
