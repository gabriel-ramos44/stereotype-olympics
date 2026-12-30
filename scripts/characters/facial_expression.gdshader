shader_type spatial;
#include "appearance_layers.gdshaderinc"

void fragment() {
	float cloth, features;
	ALBEDO = appearance_color(UV, cloth, features) * body_exposure;
	ROUGHNESS = 0.92;
}
