shader_type spatial;

// Painted things that stand outdoors. Vertex alpha below 1 marks what snow
// settles on, such as a roof.

#include "season.gdshaderinc"

varying float upward;

void vertex() {
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	float settled = step(COLOR.a, 0.9) * smoothstep(0.35, 0.6, upward);
	ALBEDO = mix(color, SNOW, settled * smoothstep(0.05, 0.4, season_snow));
	ROUGHNESS = 0.95;
}
