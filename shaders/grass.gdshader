shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "land.gdshaderinc"

uniform sampler2D ground_height : filter_linear, repeat_disable;
uniform vec2 inner;
uniform float step_size;
uniform float tile;
// Closer than this another, finer patch takes over.
uniform float from_reach = 0.0;
// White where nothing should grow, such as under a floor.
uniform sampler2D mown : filter_linear, repeat_disable;

varying vec3 tint;
varying vec3 facing;
varying float height_up;

float ground_at(vec2 p) {
	vec2 side = inner * 2.0 / step_size + 1.0;
	return textureLod(ground_height, ((p + inner) / step_size + 0.5) / side, 0.0).r;
}

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	vec2 blade = VERTEX.xz - root;
	float tall = VERTEX.y - MODEL_MATRIX[3].y;

	// Move this tuft to whichever copy of the patch is nearest the camera.
	root += tile * round((CAMERA_POSITION_WORLD.xz - root) / tile);

	float reach = length(CAMERA_POSITION_WORLD.xz - root);
	float size = 1.0 - smoothstep(tile * 0.36, tile * 0.5, reach);
	size *= smoothstep(from_reach * 0.7, from_reach, reach + 0.001);
	float across = abs(road_offset(root)) / road_spread;
	float on_road = smoothstep(1.5, 2.9, across);
	float middle = (1.0 - smoothstep(0.1, 0.4, across)) * 0.30 * step(road_spread, 1.5);
	size *= mix(1.0, max(on_road, middle), road_strength(root));
	size *= 1.0 - 0.75 * smoothstep(forest_edge(root) - 15.0, forest_edge(root) + 20.0, from_middle(root));
	size *= smoothstep(1.0, 5.0, river_distance(root)) * (1.0 - bareness(root));
	size *= (1.0 - 0.75 * ridge_woods(root)) * (1.0 - river_path(root));
	size *= 1.0 - textureLod(mown, (root + inner) / (inner * 2.0), 0.0).r;
	// It grows in patches, some long and some grazed.
	float patches = value_noise(root * 0.09) * 0.6 + value_noise(root * 0.45) * 0.4;
	size *= mix(0.40, 1.35, smoothstep(0.2, 0.8, patches));
	size *= mix(1.0, 1.1, season_green) * mix(1.0, 0.65, season_dead) * (1.0 - 0.75 * season_snow);

	float strong = length(season_wind);
	float gust = sin(TIME * (0.9 + 0.4 * strong) + root.x * 0.09 + root.y * 0.06) * 0.6 + 0.4
			+ sin(TIME * 3.1 + root.x * 0.5 + INSTANCE_CUSTOM.x * 6.0) * 0.22;
	vec2 wind = season_wind * gust * 0.15 * UV.y * UV.y;
	// Rain and snow lie heavy on the tips.
	float bowed = 0.22 * (season_wet + season_snow) * UV.y * UV.y;

	VERTEX = vec3(root.x, ground_at(root) - 0.02, root.y)
			+ vec3(blade.x * (1.0 + bowed) + wind.x, tall * (1.0 - bowed), blade.y + wind.y) * size;
	facing = NORMAL;
	NORMAL = vec3(0.0, 1.0, 0.0);
	height_up = UV.y;

	float own = INSTANCE_CUSTOM.y;
	tint = meadow_color(root) * mix(0.75, 1.30, own);
	// Some blades have already dried, and some stay green.
	vec3 dry = vec3(0.30, 0.235, 0.125);
	vec3 live = vec3(0.075, 0.115, 0.030);
	float part = fract(INSTANCE_CUSTOM.x * 13.0 + UV.x);
	tint = mix(tint, dry, step(0.80, part) * (0.60 - 0.45 * season_green));
	tint = mix(tint, live, step(part, 0.22) * (0.65 - 0.55 * season_dead));
	tint *= mix(0.36, 1.18, UV.y);
	tint = mix(tint, SNOW, season_snow * mix(0.85, 0.30, UV.y));
}

void fragment() {
	// Mostly lit like the ground it stands on, with a little of its own shape.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 own = (VIEW_MATRIX * vec4(facing, 0.0)).xyz;
	NORMAL = normalize(up + own * 0.45);
	vec3 blade = clamp(tint, 0.0, 1.0);
	ALBEDO = blade * (1.0 - 0.3 * season_wet);
	BACKLIGHT = blade * 0.55 * clamp(height_up, 0.0, 1.0);
	AO = mix(0.45, 1.0, clamp(height_up, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = mix(0.80, 0.45, season_wet);
	SPECULAR = 0.18;
}
