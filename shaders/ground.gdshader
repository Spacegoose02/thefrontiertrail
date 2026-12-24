shader_type spatial;

#include "land.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float away = length(p);
	float fine = value_noise(p * 2.3) * 0.6 + value_noise(p * 7.0) * 0.4;

	vec3 color = meadow_color(p) * mix(0.62, 0.95, fine);

	// Leaf litter under the trees.
	vec3 litter = mix(vec3(0.15, 0.075, 0.03), vec3(0.27, 0.13, 0.045), fine);
	float edge = forest_start + (value_noise(p * 0.03) - 0.5) * 50.0;
	color = mix(color, litter, max(smoothstep(edge - 8.0, edge + 22.0, away), ridge_woods(p)));

	// Distant slopes read as unbroken fall woods.
	float crowns = value_noise(p * 0.085) * 0.55 + value_noise(p * 0.021) * 0.45;
	vec3 canopy = mix(vec3(0.075, 0.095, 0.035), vec3(0.32, 0.14, 0.04), smoothstep(0.2, 0.8, crowns));
	vec3 summer_canopy = mix(vec3(0.035, 0.085, 0.022), vec3(0.075, 0.15, 0.035), crowns);
	vec3 bare_canopy = mix(vec3(0.10, 0.085, 0.07), vec3(0.19, 0.155, 0.13), crowns);
	canopy = mix(summer_canopy, canopy, season_autumn);
	canopy = mix(bare_canopy, canopy, season_leaves);
	color = mix(color, canopy, smoothstep(330.0, 560.0, away));

	// Wet gravel along a river, and trampled yards.
	vec3 gravel = mix(vec3(0.13, 0.11, 0.09), vec3(0.30, 0.27, 0.22), value_noise(p * 5.0));
	color = mix(color, gravel, 1.0 - smoothstep(0.5, 4.5, river_distance(p) + (fine - 0.5) * 2.0));
	vec3 trampled = mix(vec3(0.13, 0.085, 0.05), vec3(0.24, 0.165, 0.10), fine);
	color = mix(color, trampled, max(bareness(p), river_path(p) * 0.85));

	// The wagon road: worn dirt, two wheel ruts, and grass left down the middle.
	float across = abs(road_offset(p)) / road_spread + (value_noise(p * 0.9) - 0.5) * 0.7;
	float road = (1.0 - smoothstep(1.3, 2.2, across)) * road_strength(p);
	vec3 dirt = mix(vec3(0.20, 0.125, 0.07), vec3(0.34, 0.225, 0.13), fine);
	float rut = 1.0 - smoothstep(0.12, 0.34, abs(abs(road_offset(p)) - 0.78));
	dirt *= 1.0 - 0.38 * rut;
	float crown = (1.0 - smoothstep(0.15, 0.45, across)) * 0.55 * step(road_spread, 1.5);
	color = mix(color, mix(dirt, meadow_color(p) * 0.8, crown), road);

	// Snow lies thinner on the road and under the far woods.
	float cover = smoothstep(0.0, 0.55, season_snow * 1.25 - value_noise(p * 0.35) * 0.45 - 0.12 * fine);
	cover *= 1.0 - 0.45 * road - 0.45 * smoothstep(200.0, 560.0, away);
	color = mix(color, SNOW * mix(0.86, 1.0, fine), cover);

	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
