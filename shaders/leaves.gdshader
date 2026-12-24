shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

// Cards that each carry a sprig. Red is how much sky the card sees, green its
// own luck, and alpha how loosely it hangs. UV2.x picks the kind of leaf.
// Instance data: this tree's fall color, with a random number in alpha.

#include "foliage.gdshaderinc"

uniform sampler2D sprigs : filter_linear_mipmap_anisotropic, repeat_disable;
// Pines keep their needles all year.
uniform bool evergreen = false;

varying vec3 leaf_color;
varying vec3 crown;
varying float open_sky;

void vertex() {
	float luck = INSTANCE_CUSTOM.a;
	leaf_color = evergreen ? pow(INSTANCE_CUSTOM.rgb, vec3(2.2)) : season_color(INSTANCE_CUSTOM.rgb, luck);
	leaf_color *= mix(0.78, 1.22, COLOR.g);
	// Snow piles on the upper side of the crown.
	open_sky = COLOR.r;
	vec3 root = MODEL_MATRIX[3].xyz;
	mat3 turn = mat3(MODEL_MATRIX);
	vec2 push = sway(root, VERTEX, COLOR.a, TIME);
	VERTEX += (vec3(push.x, 0.0, push.y) * turn) / dot(turn[0], turn[0]);
	// Each sprig falls and grows back in its own time.
	if (!evergreen && season_leaves < 0.02 + 0.93 * fract(COLOR.g * 7.0 + luck * 5.0)) {
		VERTEX = vec3(0.0, 3.0, 0.0);
	}
	crown = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	UV = (UV * 0.985 + 0.0075 + vec2(mod(UV2.x, 2.0), floor(UV2.x * 0.5))) * 0.5;
}

void fragment() {
	float open = clamp(open_sky, 0.0, 1.0);
	vec3 leaf_tone = clamp(leaf_color, 0.0, 1.0);
	vec4 leaf = texture(sprigs, UV);
	// Small copies of a sprig lose their thin parts, so far leaves are thickened.
	float shrunk = max(textureQueryLod(sprigs, UV).x, 0.0);
	ALPHA = clamp(leaf.a * (1.0 + shrunk * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(sprigs, 0));

	vec3 color = leaf_tone * leaf.r * 2.0;
	color = mix(color, vec3(0.055, 0.038, 0.025), leaf.g * 0.8);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float held = smoothstep(0.1, 0.7, dot(crown, up)) * season_snow * (evergreen ? 0.75 : 0.5);
	ALBEDO = mix(color * open, SNOW, held * smoothstep(0.25, 0.6, leaf.r + 0.15));
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize(crown);
	BACKLIGHT = leaf_tone * (1.0 - held) * 0.55 * open;
	ROUGHNESS = 0.72;
	SPECULAR = 0.22;
}
