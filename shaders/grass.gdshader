shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "land.gdshaderinc"

uniform sampler2D ground_height : filter_linear, repeat_disable;
uniform float inner;
uniform float step_size;
uniform float tile;
// White where nothing should grow, such as under a floor.
uniform sampler2D mown : filter_linear, repeat_disable;

varying vec3 tint;

float ground_at(vec2 p) {
	float side = inner * 2.0 / step_size + 1.0;
	return textureLod(ground_height, ((p + inner) / step_size + 0.5) / side, 0.0).r;
}

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	vec2 blade = VERTEX.xz - root;
	float tall = VERTEX.y - MODEL_MATRIX[3].y;

	// Move this tuft to whichever copy of the patch is nearest the camera.
	root += tile * round((CAMERA_POSITION_WORLD.xz - root) / tile);

	float reach = length(CAMERA_POSITION_WORLD.xz - root);
	float size = 1.0 - smoothstep(tile * 0.34, tile * 0.5, reach);
	float across = abs(road_offset(root)) / road_spread;
	float on_road = smoothstep(1.5, 2.9, across);
	float middle = (1.0 - smoothstep(0.1, 0.4, across)) * 0.35 * step(road_spread, 1.5);
	size *= mix(1.0, max(on_road, middle), road_strength(root));
	size *= 1.0 - 0.75 * smoothstep(forest_start - 15.0, forest_start + 20.0, length(root));
	size *= smoothstep(1.0, 5.0, river_distance(root)) * (1.0 - bareness(root));
	size *= (1.0 - 0.75 * ridge_woods(root)) * (1.0 - river_path(root));
	size *= 1.0 - textureLod(mown, (root + inner) / (inner * 2.0), 0.0).r;
	size *= mix(0.65, 1.3, value_noise(root * 0.11));
	size *= mix(1.0, 1.2, season_green) * mix(1.0, 0.6, season_dead) * (1.0 - 0.7 * season_snow);

	float gust = sin(TIME * 1.3 + root.x * 0.09 + root.y * 0.06) * 0.6
			+ sin(TIME * 3.1 + root.x * 0.5 + INSTANCE_CUSTOM.x * 6.0) * 0.25;
	vec2 wind = vec2(0.9, 0.35) * gust * 0.16 * UV.y * UV.y;

	VERTEX = vec3(root.x, ground_at(root), root.y)
			+ vec3(blade.x + wind.x, tall, blade.y + wind.y) * size;
	NORMAL = vec3(0.0, 1.0, 0.0);

	tint = meadow_color(root) * mix(0.8, 1.25, INSTANCE_CUSTOM.y) * mix(0.55, 1.35, UV.y);
	tint = mix(tint, SNOW, season_snow * mix(0.85, 0.35, UV.y));
}

void fragment() {
	// Light both sides of a blade the same way, as if it were part of the ground.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = tint;
	BACKLIGHT = tint * 0.45;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
