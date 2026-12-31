extends SceneTree
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const FacialPose = preload("res://scripts/characters/facial_pose.gd")
func _initialize():
	call_deferred("run")
func capture(file: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/" + file + ".png")

func check_extended(a, b):
	a.face.set_expression(Appearance.FaceExpression.HAPPY)
	b.face.set_expression(Appearance.FaceExpression.ANGRY)
	await capture("face-happy-angry")
	a.face.set_expression(Appearance.FaceExpression.SURPRISED)
	b.face.set_expression(Appearance.FaceExpression.WORRIED)
	await capture("face-surprised-worried")
	a.face.set_expression(Appearance.FaceExpression.HAPPY)
	var eyes: int = a.face.material.get_shader_parameter("expression_frame")
	var other_eyes: int = b.face.material.get_shader_parameter("expression_frame")
	for pair in [[Appearance.Mouth.CLOSED, Appearance.Mouth.SOFT], [Appearance.Mouth.OPEN, Appearance.Mouth.WIDE], [Appearance.Mouth.ROUND, Appearance.Mouth.TEETH]]:
		a.face.set_mouth(pair[0])
		b.face.set_mouth(pair[1])
		assert(a.face.material.get_shader_parameter("mouth_frame") == a.appearance.mouth_frames[pair[0]])
		assert(b.face.material.get_shader_parameter("mouth_frame") == b.appearance.mouth_frames[pair[1]])
		assert(a.face.material.get_shader_parameter("expression_frame") == eyes)
		assert(b.face.material.get_shader_parameter("expression_frame") == other_eyes)
		await capture("face-mouth-%d-%d" % [pair[0], pair[1]])
	# Mouth motion cannot erase the emotion and blinking cannot interrupt the mouth.
	a.face.blink()
	assert(a.face.material.get_shader_parameter("blinking"))
	assert(a.face.expression == Appearance.FaceExpression.HAPPY)
	assert(a.face.pose.mouth_shape == Appearance.Mouth.ROUND)
	await create_timer(0.16).timeout
	assert(a.face.expression == Appearance.FaceExpression.HAPPY and a.face.pose.mouth_shape == Appearance.Mouth.ROUND)
	a.face.clear_mouth()
	assert(a.face.pose.mouth_shape == a.appearance.default_mouth_for(a.appearance.happy_frame))
	b.face.clear_mouth()
	a.face.set_expression(Appearance.FaceExpression.NEUTRAL)
	b.face.set_expression(Appearance.FaceExpression.NEUTRAL)
	# A resource with an old full-face atlas and no mouth layer remains supported.
	var legacy := Appearance.new()
	legacy.skin_texture = a.appearance.skin_texture
	legacy.clean_face_texture = a.appearance.clean_face_texture
	legacy.expression_atlas = load("res://assets/characters/faces/coordinated-expressions.svg")
	var old_pose := FacialPose.new(legacy)
	old_pose.set_frame(legacy.impact_frame)
	assert(not old_pose.material.get_shader_parameter("use_mouth_atlas"))
	assert(not old_pose.material.get_shader_parameter("use_clothing"), "Complete legacy skins need no clothing layer")
	var expanded: Resource = a.appearance.duplicate()
	expanded.mouth_frames = PackedInt32Array([5, 4, 3, 2, 1, 0])
	var remapped := FacialPose.new(expanded)
	remapped.set_mouth(Appearance.Mouth.OPEN)
	assert(remapped.material.get_shader_parameter("mouth_frame") == 3)
	assert(a.appearance.mouth_frames[Appearance.Mouth.OPEN] == 2, "Skin mapping must remain independent")
func check_outfit_combinations(arena, a, japanese, clothing_override: Texture2D = null, capture_prefix := "face-outfits-swapped-"):
	var actors := []
	for pair in [[a, japanese], [japanese, a]]:
		var identity = pair[0]
		var outfit = pair[1]
		var variant = arena.Actor.new()
		variant.arena = arena
		variant.appearance = identity.appearance.duplicate()
		variant.appearance.clothing_texture = clothing_override if clothing_override != null else outfit.appearance.clothing_texture
		arena.add_child(variant)
		variant.position = identity.position
		variant.set_physics_process(false)
		variant.face.automatic_blink = false
		variant.face.blink_timer.stop()
		variant.animator.play("Idle")
		variant.animator.advance(0.0)
		variant.animator.active = false
		variant.visual.rotation = Vector3.ZERO
		assert(variant.face.material.get_shader_parameter("skin_texture") == identity.appearance.skin_texture)
		assert(variant.face.material.get_shader_parameter("clothing_texture") == variant.appearance.clothing_texture)
		assert(variant.appearance.expression_atlas == identity.appearance.expression_atlas)
		assert(identity.appearance.clothing_texture != variant.appearance.clothing_texture)
		actors.append(variant)
	a.hide()
	japanese.hide()
	await create_timer(0.05).timeout
	for view in [["front", 0.0], ["side", PI * 0.5], ["back", PI]]:
		for actor in actors:
			actor.visual.rotation.y = view[1]
		await create_timer(0.05).timeout
		await capture(capture_prefix + view[0])
	var indian_clothing: Image = a.appearance.clothing_texture.get_image()
	var chest := Vector2i(indian_clothing.get_width() * 0.315, indian_clothing.get_height() * 0.77)
	assert(indian_clothing.get_pixelv(chest).a == 0.0, "Open collar reveals the wearer's body, not the outfit author's skin")
	for actor in actors:
		actor.queue_free()
	a.show()
	japanese.show()

func check_japanese(arena, a, b):
	var japanese = arena.Actor.new()
	japanese.arena = arena
	japanese.appearance = load("res://assets/characters/appearances/japanese_male.tres")
	arena.add_child(japanese)
	japanese.set_physics_process(false)
	japanese.face.automatic_blink = false
	japanese.face.blink_timer.stop()
	japanese.animator.play("Idle")
	japanese.animator.advance(0.0)
	japanese.animator.active = false
	japanese.visual.rotation = Vector3.ZERO
	japanese.position = b.position
	b.hide()
	# Publish the newly applied skeleton pose before the first capture.
	await create_timer(0.05).timeout
	assert(japanese.face.material != a.face.material)
	assert(japanese.face.material.shader == a.face.material.shader)
	assert(japanese.appearance.expression_atlas != a.appearance.expression_atlas)
	assert(japanese.appearance.mouth_atlas == a.appearance.mouth_atlas)
	assert(japanese.face.material.get_shader_parameter("skin_texture") == japanese.appearance.skin_texture)
	for state in range(8):
		a.face.set_expression(state)
		japanese.face.set_expression(state)
		assert(japanese.face.pose.frame == japanese.appearance.expression_frame_for(state))
		await capture("face-japanese-expression-%d" % state)
	a.face.set_expression(Appearance.FaceExpression.NEUTRAL)
	japanese.face.set_expression(Appearance.FaceExpression.HAPPY)
	for shape in range(6):
		japanese.face.set_mouth(shape)
		assert(japanese.face.pose.mouth_shape == shape)
		assert(a.face.pose.mouth_override == -1)
		await capture("face-japanese-mouth-%d" % shape)
	japanese.face.clear_mouth()
	assert(japanese.face.pose.mouth_shape == Appearance.Mouth.TEETH)
	japanese.face.set_expression(Appearance.FaceExpression.NEUTRAL)
	var previous_camera: Transform3D = arena.camera.global_transform
	var previous_fov: float = arena.camera.fov
	arena.camera.position = Vector3(0, 0.95, 3.4)
	arena.camera.fov = 52
	arena.camera.look_at(Vector3(0, 0.85, 0))
	for view in [["front", 0.0], ["side", PI * 0.5], ["back", PI]]:
		japanese.visual.rotation.y = view[1]
		await capture("face-japanese-outfit-" + view[0])
	await check_outfit_combinations(arena, a, japanese)
	var shirt_appearance = load("res://assets/characters/appearances/japanese_male_shirt.tres")
	assert(shirt_appearance.skin_texture == japanese.appearance.skin_texture)
	await check_outfit_combinations(arena, a, japanese, shirt_appearance.clothing_texture, "face-formal-shirt-")
	arena.camera.global_transform = previous_camera
	arena.camera.fov = previous_fov
	japanese.queue_free()
	b.show()

func check_female(arena, a, b):
	var female = arena.Actor.new()
	female.arena = arena
	female.appearance = load("res://assets/characters/appearances/japanese_female.tres")
	arena.add_child(female)
	female.position = b.position
	female.set_physics_process(false)
	female.face.automatic_blink = false
	female.face.blink_timer.stop()
	female.animator.play("Idle")
	female.animator.advance(0.0)
	female.animator.active = false
	female.visual.rotation = Vector3.ZERO
	b.hide()
	await create_timer(0.05).timeout
	assert(female.face.material != a.face.material)
	assert(female.appearance.expression_atlas != a.appearance.expression_atlas)
	assert(female.appearance.mouth_atlas == a.appearance.mouth_atlas)
	for state in range(8):
		female.face.set_expression(state)
		assert(female.face.pose.frame == female.appearance.expression_frame_for(state))
		await capture("face-japanese-female-expression-%d" % state)
	female.face.set_expression(Appearance.FaceExpression.NEUTRAL)
	for shape in range(6):
		female.face.set_mouth(shape)
		assert(female.face.pose.mouth_shape == shape)
		assert(a.face.pose.mouth_override == -1)
	female.face.clear_mouth()
	female.visual.rotation.y = PI
	await capture("face-japanese-female-back")
	female.queue_free()
	b.show()

func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.25).timeout
	arena.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	arena.hud.hide()
	var a = arena.player
	var b = arena.opponent
	for actor in [a,b]:
		actor.set_physics_process(false)
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.play("Idle")
		actor.animator.advance(0.0)
		actor.animator.active = false
		actor.visual.rotation = Vector3.ZERO
	a.position = Vector3(-0.65,0,0)
	b.position = Vector3(0.65,0,0)
	var head: Vector3 = (a.skeleton.global_transform * a.skeleton.get_bone_global_pose(a.skeleton.find_bone("Head"))).origin
	print("HEAD ",head)
	arena.camera.position = Vector3(0,head.y,2.8)
	arena.camera.fov = 42
	arena.camera.look_at(Vector3(0,head.y,0))
	assert(a.face.material != b.face.material)
	assert(a.appearance == preload("res://assets/characters/appearances/indiawhite15.res"))
	assert(a.face.material.shader == b.face.material.shader)
	assert(b.face.material.shader == preload("res://scripts/characters/base15_skin.gdshader"))
	assert(a.face.material.get_shader_parameter("skin_texture") == a.appearance.skin_texture)
	assert(b.face.material.get_shader_parameter("skin_texture") == b.appearance.skin_texture)
	for actor in [a,b]:
		assert(actor.skeleton.get_node("Body").material_override == actor.face.material)
		var parts = actor.appearance.parts()
		for label in parts:
			assert(actor.skeleton.get_node(label).mesh == parts[label])
	arena.charging = true
	arena.charge = 0.6
	assert(arena.player.face.expression == Appearance.FaceExpression.EFFORT)
	arena.charge = 1.0
	assert(arena.player.face.pose.mouth_shape == Appearance.Mouth.WIDE)
	arena.charging = false
	assert(arena.player.face.pose.mouth_override == -1)
	b.face.set_expression(1)
	await create_timer(0.05).timeout
	await capture("face-neutral-blink")
	a.face.set_expression(2)
	b.face.set_expression(0)
	await capture("face-impact-neutral")
	a.face.set_expression(0)
	a.focus_changed.emit(true)
	assert(a.face.expression == 3 and b.face.expression == 0)
	await capture("face-focused-neutral")
	a.face.blink()
	await create_timer(0.16).timeout
	assert(a.face.expression == 3, "Blink must restore focus")
	a.focus_changed.emit(false)
	a.face.blink()
	assert(a.face.material.get_shader_parameter("blinking"))
	assert(not b.face.material.get_shader_parameter("blinking"))
	assert(a.face.expression == 0 and b.face.expression == 0)
	await create_timer(0.16).timeout
	assert(not a.face.material.get_shader_parameter("blinking"))
	assert(a.face.expression == 0)
	await check_extended(a, b)
	# The legacy clothing swap tests require matching texture layouts.
	var legacy = arena.Actor.new()
	legacy.arena = arena
	legacy.appearance = preload("res://assets/characters/appearances/indian_male.tres")
	arena.add_child(legacy)
	legacy.position = a.position
	legacy.set_physics_process(false)
	legacy.face.automatic_blink = false
	legacy.face.blink_timer.stop()
	legacy.animator.advance(0.0)
	legacy.animator.pause()
	a.hide()
	await check_japanese(arena, legacy, b)
	await check_female(arena, legacy, b)
	legacy.free()
	a.show()
	a.face.set_mouth(Appearance.Mouth.OPEN)
	a.take_hit(true)
	assert(a.face.expression == 2)
	assert(a.face.pose.mouth_override == -1 and a.face.pose.mouth_shape == Appearance.Mouth.WIDE, "Impact overrides a speaking mouth")
	a.face.blink()
	assert(a.face.expression == 2, "Blink cannot interrupt impact")
	await create_timer(0.4).timeout
	assert(a.face.expression == 0)
	a.health = 1
	a.take_hit()
	await create_timer(0.4).timeout
	assert(a.face.expression == 2, "Defeated actors must not resume blinking")
	a.face.set_mouth(Appearance.Mouth.TEETH)
	assert(a.face.pose.mouth_override == -1, "A speaking request cannot override defeat")
	var variant: Resource = a.appearance.duplicate()
	variant.neutral_frame = variant.focused_frame
	var extra = arena.Actor.new()
	extra.arena = arena
	extra.appearance = variant
	arena.add_child(extra)
	extra.set_physics_process(false)
	extra.hide()
	assert(extra.face.material.get_shader_parameter("expression_frame") == variant.focused_frame)
	assert(b.appearance.neutral_frame == 0, "Preset changes cannot mutate shared defaults")
	assert(extra.face.material.get_shader_parameter("clean_face_texture") == a.face.material.get_shader_parameter("clean_face_texture"))
	print("PASS: independent expressions, shared assets, blink recovery, impact priority and death")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
