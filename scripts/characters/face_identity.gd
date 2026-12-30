extends Resource
## Immutable facial identity. Pose and timing belong to each actor.
@export var brows: Texture2D
@export var eye_color := Color("57311b")
@export var brow_color := Color("96612b")
@export var nose_width := 0.057
@export var relief := 0.12
@export var eye_scale := Vector2.ONE
@export_range(-15,15,1) var eye_tilt_degrees := 0
@export var mouth_scale := Vector2.ONE
@export var markings: Texture2D
@export_range(0.4,2.0) var brow_thickness := 1.0
## Optional resting brow heights: outer end, middle, inner end. Larger is lower.
@export var neutral_brow := PackedInt32Array()
