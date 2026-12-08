extends Resource

@export var skin_texture: Texture2D
@export var clean_face_texture: Texture2D
@export var expression_atlas: Texture2D
# Normalized UVs, independent of texture resolution. All skins use the same model layout.
@export var face_region := Rect2(0.2490234375, 0.177734375, 0.12890625, 0.1015625)
@export var atlas_columns := 4
@export var neutral_frame := 0
@export var blink_frame := 1
@export var impact_frame := 2
@export var focused_frame := 3
