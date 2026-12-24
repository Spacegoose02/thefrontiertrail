shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, shadows_disabled;

// A picture of a whole tree on a card that turns to you, for the distance. It
// takes no shadows, because a flat card would show them as straight cuts.
// tools/picture_trees.gd takes the pictures: red is brightness, green how much
// is wood, blue which way it faces, with each kind in leaf on the top row and bare on the bottom one.

#include "foliage.gdshaderinc"

const float KINDS = 5.0;

uniform sampler2D pictures : filter_linear_mipmap, repeat_disable;
uniform float kind = 0.0;
uniform bool evergreen = false;
uniform bool pictured = true;

varying vec3 leaf_color;
varying float tree_luck;
varying vec3 crown;
varying vec3 across;
varying float away;

void vertex() {
	tree_luck = INSTANCE_CUSTOM.a;
	leaf_color = evergreen ? pow(INSTANCE_CUSTOM.rgb, vec3(2.2)) : season_color(INSTANCE_CUSTOM.rgb, tree_luck);
	// Turned toward the eye around its trunk, so one card is enough.
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - root;
	away = length(to_eye);
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x));
	float size = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	float flip = tree_luck > 0.5 ? 1.0 : -1.0;
	vec3 at = side * VERTEX.x * flip * size + vec3(0.0, VERTEX.y * tall, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(root + at, 1.0)).xyz;
	vec3 out_way = normalize(side * (UV.x - 0.5) * flip * 1.7 + vec3(0.0, 0.75 - UV.y * 1.1, 0.0) + normalize(to_eye) * 0.75);
	across = (VIEW_MATRIX * vec4(side * flip, 0.0)).xyz;
	crown = normalize((VIEW_MATRIX * vec4(out_way, 0.0)).xyz);
}

void fragment() {
	vec3 leaf_tone = clamp(leaf_color, 0.0, 1.0);
	vec2 cell = vec2(1.0 / KINDS, 0.5);
	vec2 at = (clamp(UV, 0.004, 0.996) + vec2(kind, 0.0)) * cell;
	vec4 leafy = texture(pictures, at);
	vec4 bare = texture(pictures, at + vec2(0.0, 0.5));
	// Leaves go a clump at a time.
	vec2 clump = floor(UV * 22.0);
	float luck = fract(sin(dot(clump, vec2(12.99, 78.23)) + tree_luck * 40.0) * 43758.5);
	bool gone = !evergreen && season_leaves < 0.02 + 0.96 * luck;
	vec4 seen = gone ? bare : leafy;
	float shrunk = max(textureQueryLod(pictures, at).x, 0.0);
	ALPHA = clamp(seen.a * (1.0 + shrunk * (gone ? 0.15 : 0.3)), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = gone ? 0.30 : 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = at * vec2(textureSize(pictures, 0));

	vec3 color = mix(leaf_tone * seen.r * 1.32 * mix(1.15, 0.55, UV.y), vec3(0.105, 0.088, 0.075) * (0.5 + seen.r), seen.g);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float held = smoothstep(-0.1, 0.8, dot(crown, up)) * season_snow * (evergreen ? 0.6 : 0.35);
	// It lies on the boughs, not in the hollows under them.
	held *= mix(0.25, 1.5, smoothstep(0.20, 0.40, seen.r));
	ALBEDO = mix(color, SNOW, clamp(held, 0.0, 1.0));
	NORMAL = normalize(crown + across * (seen.b - 0.5) * 2.2);
	BACKLIGHT = leaf_tone * (1.0 - seen.g) * clamp(1.0 - held, 0.0, 1.0) * 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
