extends Node3D
## One receiver per mount. Dust stays at the surface when the mount moves.
signal contact(point: Vector3, landing: bool, timber: bool, strength: float)
const HOP = preload("res://assets/kangaroo/audio/hop.wav")
const WOOD = preload("res://assets/kangaroo/audio/wood.wav")
const SAND = preload("res://assets/kangaroo/audio/sand.wav")
static var puff: QuadMesh
var wooden_course := false
var actor: CharacterBody3D
var airborne := false
var descent := 0.0
var stride := 0.0
var step: AudioStreamPlayer3D
var rng := RandomNumberGenerator.new()

func bind(mount: CharacterBody3D) -> void:
	actor = mount
	actor.jumped.connect(_jump)
	actor.landed.connect(_land)
	actor.presentation_reset.connect(_reset)
	# Headless hosts still relay contact events without allocating playback resources.
	if DisplayServer.get_name() == "headless":
		return
	contact.connect(play)
	step = AudioStreamPlayer3D.new()
	step.volume_db = -21 if actor.is_player else -25
	step.unit_size = 2.0
	step.max_distance = 14.
	add_child(step)
	if not puff:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color("ffe2ad"),Color("eab57900")])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5,.5)
		texture.fill_to = Vector2(1,.5)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = texture
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		puff = QuadMesh.new()
		puff.material = mat

func _reset() -> void:
	if step != null:
		step.stop()
	airborne = false
	descent = 0.
	stride = 0.

func _physics_process(delta: float) -> void:
	if step != null and actor.active and actor.presentation_grounded() and not actor.jump_held:
		var speed := Vector2(actor.velocity.x,actor.velocity.z).length()
		if speed <= .45:
			stride = 0.
		else:
			stride += minf(speed,7.)*delta
			if stride >= 1.72:
				stride -= 1.72
				step.global_position = actor.global_position
				var query := PhysicsRayQueryParameters3D.create(step.global_position+Vector3.UP*.16,step.global_position-Vector3.UP*.32,1)
				var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
				if not floor_hit.is_empty():
					step.stream = WOOD if wooden_course or floor_hit.collider.is_in_group("outback_timber") else SAND
					step.pitch_scale = rng.randf_range(1.23,1.47)
					step.play()
	else:
		stride = 0.
	if actor.network_replica: return
	descent = maxf(descent,-actor.velocity.y)
	if descent > 2.0:
		airborne = true

func _jump() -> void:
	if step != null:
		step.stop()
	stride = 0.
	if actor.network_replica: return
	airborne = true
	_emit(false,.65)

func _land() -> void:
	if actor.network_replica: return
	if airborne:
		_emit(true,clampf(descent/8.,.52,1.2))
	_reset()

func _emit(landing: bool, strength: float) -> void:
	var timber := false
	for i in actor.get_slide_collision_count():
		var hit := actor.get_slide_collision(i)
		if hit.get_normal().y > .7:
			var body := hit.get_collider() as Node
			timber = wooden_course or (body != null and body.is_in_group("outback_timber"))
			break
	contact.emit(actor.global_position,landing,timber,strength)

func play(point: Vector3, landing: bool, timber: bool, strength: float) -> void:
	if puff == null:
		return
	var local: bool = actor.is_player
	if not local and point.distance_squared_to(get_viewport().get_camera_3d().global_position)>1600:
		return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = (WOOD if timber else SAND) if landing else HOP
	sound.pitch_scale = rng.randf_range(.94,1.06) * (1. if landing else 1.09)
	sound.unit_size = 2.0
	sound.max_distance = 34.
	sound.volume_db = (-5. if local else -9.) + linear_to_db(strength)
	add_child(sound)
	sound.global_position = point
	sound.finished.connect(sound.queue_free)
	sound.play()
	_dust(point,strength,timber,Vector3.UP)
	if local and landing:
		for side in [-1,1]:
			var forward := Basis(Vector3.UP,actor.view_yaw)
			var direction := forward*Vector3(side*.68,.91,-1.)
			_dust(point+forward*Vector3(side*.31,0,-.19),strength,timber,direction.normalized(),true)

func _dust(point: Vector3, strength: float, timber: bool, direction: Vector3, spray := false) -> void:
	var cloud := CPUParticles3D.new()
	cloud.emitting = false
	cloud.one_shot = true
	cloud.amount = 5 if spray or timber else 10
	cloud.mesh = puff
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.lifetime = .34 if timber else .49
	cloud.explosiveness = .95
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(.19,.025,.19)
	cloud.direction = direction
	cloud.spread = 12. if spray else 78.
	cloud.gravity = Vector3.DOWN*2.4
	cloud.initial_velocity_min = (3.8 if spray else .85)*strength
	cloud.initial_velocity_max = (5.4 if spray else 2.25)*strength
	cloud.scale_amount_min = .16
	cloud.scale_amount_max = .53 if spray else .71
	cloud.color = Color(1,.88,.71,.25 if timber else .44)
	add_child(cloud)
	cloud.global_position = point+Vector3.UP*.09
	cloud.finished.connect(cloud.queue_free)
	cloud.emitting = true
	cloud.create_tween().tween_property(cloud,"color:a",0.,cloud.lifetime)
