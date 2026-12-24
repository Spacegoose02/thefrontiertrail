shader_type spatial;

#include "foliage.gdshaderinc"
#include "relief.gdshaderinc"

uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray slopes : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.0;

varying float upward;

void vertex() {
	mat3 turn = mat3(MODEL_MATRIX);
	vec2 push = sway(MODEL_MATRIX[3].xyz, VERTEX, 0.0, TIME);
	VERTEX += (vec3(push.x, 0.0, push.y) * turn) / dot(turn[0], turn[0]);
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	UV.y *= -0.55;
}

void fragment() {
	vec3 bark = texture(colors, vec3(UV, layer)).rgb;
	vec2 slope = texture(slopes, vec3(UV, layer)).rg * 2.0 - 1.0;
	float held = smoothstep(0.35, 0.8, upward) * season_snow * 0.8;
	// Less green than a wet northern wood.
	bark = mix(vec3(dot(bark, vec3(0.3, 0.59, 0.11))) * vec3(1.06, 1.0, 0.93), bark, 0.45);
	ALBEDO = mix(bark * clamp(COLOR.r, 0.0, 1.0) * (1.0 - 0.35 * season_wet), SNOW, held);
	NORMAL = relief(NORMAL, VERTEX, UV, slope);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
