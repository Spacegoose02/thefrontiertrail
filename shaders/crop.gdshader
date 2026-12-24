shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

// Everything that grows in the field and the garden. See scripts/crops.gd.
// The vertex color is the plant's own, with how loosely it hangs in alpha.
// UV2.x is -1 for a blade, or picks a sprig of leaves as in leaves.gdshader.

#include "foliage.gdshaderinc"

uniform sampler2D sprigs : filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 tone;
varying float sprig;
varying float high;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	mat3 turn = mat3(MODEL_MATRIX);
	float size = dot(turn[1], turn[1]);
	high = VERTEX.y;
	float gust = 0.5 + 0.5 * sin(TIME * 1.5 + root.x * 0.35 + root.z * 0.28);
	vec2 push = season_wind * (0.02 + 0.045 * gust) * high * high * 0.6;
	float strong = length(season_wind);
	push += vec2(sin(TIME * (2.4 + strong) + VERTEX.x * 7.0 + root.x * 3.0) * 0.022 * COLOR.a * (0.4 + strong));
	VERTEX += (vec3(push.x, 0.0, push.y) * turn) / size;
	// No two plants are quite the same green.
	float luck = fract(sin(dot(root.xz, vec2(12.99, 78.23))) * 43758.5);
	tone = pow(COLOR.rgb, vec3(2.2)) * mix(0.72, 1.2, luck);
	sprig = UV2.x;
	if (sprig > -0.5) {
		UV = (UV * 0.985 + 0.0075 + vec2(mod(UV2.x, 2.0), floor(UV2.x * 0.5))) * 0.5;
	}
}

void fragment() {
	vec3 shade = clamp(tone, 0.0, 1.0);
	vec3 color = shade;
	float cover = 1.0;
	if (sprig > -0.5) {
		vec4 leaf = texture(sprigs, UV);
		cover = leaf.a;
		color = mix(shade * leaf.r * 2.0, shade * 0.6, leaf.g * 0.8);
	} else {
		// A pale rib down the middle, fine veins beside it, and a dry tip.
		float across = abs(UV.x - 0.5) * 2.0;
		color *= 0.88 + 0.16 * sin(UV.x * 75.0) * smoothstep(0.0, 0.004, 0.01 - fwidth(UV.x));
		color = mix(color, color * 1.5 + 0.02, (1.0 - smoothstep(0.05, 0.16, across)) * 0.7);
		color = mix(color, vec3(0.24, 0.17, 0.07), smoothstep(0.86, 1.0, UV.y) * 0.6);
	}
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(sprigs, 0));
	// Darker down among the stems.
	color *= mix(0.45, 1.0, smoothstep(0.0, 0.7, high));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(normal + up * 0.45);
	ALBEDO = mix(color, SNOW, season_snow * smoothstep(0.4, 0.9, dot(NORMAL, up)) * 0.7);
	BACKLIGHT = color * 0.7;
	ROUGHNESS = mix(0.62, 0.35, season_wet);
	SPECULAR = 0.3;
}
