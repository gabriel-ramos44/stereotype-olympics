extends Node
## Adapters translate gameplay events into resting states and transient reactions.
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const FaceState = Appearance.FaceExpression
const FacialPose = preload("res://scripts/characters/facial_pose.gd")
var pose: FacialPose
var material: ShaderMaterial
var expression := FaceState.NEUTRAL
var resting_expression := FaceState.NEUTRAL
var automatic_blink := true
var blink_timer: Timer
var recovery_timer: Timer
var priority := 0
var blinking := false
var double_pending := false
var transition: Tween
var modular := false
var gaze := Vector2.ZERO
var brow_adjustment := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func setup(value: FacialPose) -> void:
	pose = value
	material = pose.material
	var identity := pose.appearance.face_identity
	modular = identity != null
	if modular:
		material.set_shader_parameter("modular_face",true)
		material.set_shader_parameter("blink_index",pose.appearance.blink_frame)
		material.set_shader_parameter("brow_atlas",identity.brows)
		material.set_shader_parameter("brow_color",identity.brow_color*pose.appearance.brow_tint)
		material.set_shader_parameter("eye_color",identity.eye_color)
		if identity.markings:
			material.set_shader_parameter("markings",identity.markings)
			material.set_shader_parameter("use_markings",true)
		material.set_shader_parameter("nose_width",identity.nose_width)
		material.set_shader_parameter("relief",identity.relief)
		material.set_shader_parameter("eye_scale",identity.eye_scale)
		material.set_shader_parameter("mouth_scale",identity.mouth_scale)
	blink_timer = Timer.new()
	recovery_timer = Timer.new()
	for timer in [blink_timer,recovery_timer]:
		timer.one_shot = true
		add_child(timer)
	blink_timer.timeout.connect(_blink_tick)
	recovery_timer.timeout.connect(recover)
	schedule_blink()

func schedule_blink() -> void:
	blink_timer.stop()
	if automatic_blink and priority < 80 and expression not in [FaceState.IMPACT,FaceState.DEFEAT]:
		blink_timer.start(rng.randf_range(2.5,5.0))

func _blink_tick() -> void:
	if blinking:
		end_blink()
	elif automatic_blink:
		blink()

func blink() -> void:
	if blinking or priority >= 80 or expression in [FaceState.IMPACT,FaceState.DEFEAT]:
		return
	blinking = true
	if modular:
		material.set_shader_parameter("blinking",true)
	else:
		expression = FaceState.BLINK
		pose.set_frame(pose.appearance.blink_frame)
	blink_timer.start(0.12)

func end_blink() -> void:
	if not blinking:
		return
	blinking = false
	if modular:
		material.set_shader_parameter("blinking",false)
	else:
		_show(resting_expression,true)
	if automatic_blink and not double_pending and rng.randf()<0.08:
		double_pending = true
		blink_timer.start(0.15)
	else:
		double_pending = false
		schedule_blink()

func _blend(amount: float) -> void:
	material.set_shader_parameter("face_blend",amount)

func _show(state: FaceState, instant := false) -> void:
	expression = state
	if modular:
		material.set_shader_parameter("breathing",state == FaceState.TIRED)
	var frame := pose.appearance.expression_frame_for(state)
	if frame == pose.frame and not instant:
		return
	if modular:
		if transition and transition.is_valid():
			transition.kill()
		material.set_shader_parameter("previous_expression",pose.frame)
		material.set_shader_parameter("previous_mouth",pose.appearance.mouth_frames[pose.mouth_shape])
		if instant or state in [FaceState.BLINK,FaceState.IMPACT,FaceState.DEFEAT]:
			_blend(1.0)
		else:
			_blend(0.0)
			transition = create_tween()
			transition.tween_method(_blend,0.0,1.0,0.12)
	pose.set_frame(frame)

func set_expression(state: FaceState, instant := false) -> void:
	resting_expression = state
	if priority > 0:
		return
	if blinking:
		if not modular:
			return
		end_blink()
	if state == FaceState.IMPACT:
		clear_mouth()
	_show(state,instant)
	if blink_timer.is_stopped() or state in [FaceState.IMPACT,FaceState.DEFEAT]:
		schedule_blink()

func react(state: FaceState, duration: float) -> void:
	var rank := 60
	match state:
		FaceState.DEFEAT: rank = 100
		FaceState.IMPACT: rank = 90
		FaceState.VICTORY: rank = 80
		FaceState.EFFORT,FaceState.FOCUSED: rank = 40
	if priority > rank:
		return
	end_blink()
	priority = rank
	blink_timer.stop()
	recovery_timer.stop()
	if rank >= 90:
		set_brows(0.0,0.0)
		clear_mouth()
		set_gaze(Vector2.ZERO)
	_show(state)
	if duration > 0.0:
		recovery_timer.start(duration)

func recover() -> void:
	recovery_timer.stop()
	priority = 0
	_show(resting_expression)
	schedule_blink()

func reset() -> void:
	end_blink()
	clear_mouth()
	set_gaze(Vector2.ZERO)
	set_brows(0.0,0.0)
	resting_expression = FaceState.NEUTRAL
	recover()
	_show(resting_expression,true)

func set_gaze(direction: Vector2) -> void:
	var target := direction.limit_length(1.0)
	if modular and gaze != target:
		gaze = target
		material.set_shader_parameter("gaze",gaze)

func set_mouth(shape: Appearance.Mouth) -> void:
	if priority < 90 and expression != FaceState.IMPACT:
		pose.set_mouth(shape)

func clear_mouth() -> void:
	pose.clear_mouth()

func set_brows(lift: float, tilt: float) -> void:
	var value := Vector2(clampf(lift,-1,1),clampf(tilt,-1,1))
	if modular and value != brow_adjustment:
		brow_adjustment = value
		material.set_shader_parameter("brow_adjustment",value)
