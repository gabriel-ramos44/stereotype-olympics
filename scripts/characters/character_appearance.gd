extends Resource

enum FaceExpression { NEUTRAL, BLINK, IMPACT, FOCUSED, HAPPY, ANGRY, SURPRISED, WORRIED }
enum Mouth { CLOSED, SOFT, OPEN, WIDE, ROUND, TEETH }

@export var skin_texture: Texture2D
@export var head_accessory: PackedScene
# Optional RGBA clothing over the body base. Null preserves legacy complete skins.
@export var clothing_texture: Texture2D
@export var clean_face_texture: Texture2D
@export var expression_atlas: Texture2D
# Normalized UVs, independent of texture resolution. All skins use the same model layout.
@export var face_region := Rect2(0.2490234375, 0.177734375, 0.12890625, 0.1015625)
@export var atlas_columns := 4
@export var neutral_frame := 0
@export var blink_frame := 1
@export var impact_frame := 2
@export var focused_frame := 3
# Defaults also remain valid for legacy four-frame, full-face atlases.
@export var happy_frame := 0
@export var angry_frame := 3
@export var surprised_frame := 0
@export var worried_frame := 0
@export var mouth_atlas: Texture2D
@export var mouth_columns := 6
@export var mouth_frames := PackedInt32Array([0, 1, 2, 3, 4, 5])
# Semantic mouth shapes indexed by physical expression-atlas frame.
@export var default_mouth_shapes := PackedInt32Array([Mouth.CLOSED, Mouth.CLOSED, Mouth.WIDE, Mouth.TEETH])

func expression_frame_for(state: FaceExpression) -> int:
	return [neutral_frame, blink_frame, impact_frame, focused_frame, happy_frame, angry_frame, surprised_frame, worried_frame][state]

func default_mouth_for(frame: int) -> int:
	return default_mouth_shapes[frame] if frame >= 0 and frame < default_mouth_shapes.size() else Mouth.CLOSED
