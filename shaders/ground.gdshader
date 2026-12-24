shader_type spatial;

#include "land.gdshaderinc"
#include "relief.gdshaderinc"

// The order of the pictures, as tools/make_textures.py lays them out.
const float GRASS = 0.0;
const float DIRT = 1.0;
const float LITTER = 2.0;
const float GRAVEL = 3.0;
const float ROCK = 4.0;
const float DRIFT = 5.0;

uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray details : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world;
varying float level;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	level = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

// One material: its color, and its slope and roughness.
void lay(vec2 p, float layer, float span, vec3 tint, float much, float sharp, inout vec3 color, inout vec3 detail) {
	if (much < 0.004) {
		return;
	}
	vec2 uv = p / span;
	vec3 picture = texture(colors, vec3(uv, layer)).rgb / PICTURE_MEAN;
	// A larger copy, turned a little, hides that the picture repeats.
	vec2 turned = vec2(uv.x * 0.8 - uv.y * 0.6, uv.x * 0.6 + uv.y * 0.8) * 0.21;
	picture *= mix(1.0, texture(colors, vec3(turned, layer)).g / PICTURE_MEAN, 0.45);
	vec3 slope = texture(details, vec3(uv, layer)).rgb;
	// Bright, raised bits show through first where two materials meet.
	float edge = clamp(much + (picture.g - 1.0) * sharp * much * (1.0 - much) * 2.0, 0.0, 1.0);
	color = mix(color, tint * picture, edge);
	detail = mix(detail, slope, edge);
}

// Unlike hash(), this shows no streaks across a whole mountain.
float scattered(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// A hillside of tree tops seen from far off, each with its own color. The lean
// is which way the top of each one faces.
vec3 crowns(vec2 p, float away, out float shade, out vec2 lean) {
	p += (vec2(value_noise(p * 0.45), value_noise(p * 0.45 + 40.0)) - 0.5) * 4.0;
	vec2 cell = floor(p / 7.0);
	float nearest = 9.0;
	float luck = 0.5;
	lean = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 here = cell + vec2(float(x), float(y));
			float own = scattered(here);
			vec2 middle = here + 0.5 + (vec2(own, scattered(here + 17.0)) - 0.5) * 0.9;
			vec2 out_way = p / 7.0 - middle;
			float d = length(out_way) * mix(0.85, 1.25, own);
			if (d < nearest) {
				nearest = d;
				lean = out_way;
				luck = scattered(here + 5.0);
			}
		}
	}
	// Single trees melt together with distance.
	float plain = smoothstep(600.0, 1500.0, away);
	float clumps = value_noise(p * 0.9) * 0.6 + value_noise(p * 2.1) * 0.4;
	shade = mix((1.0 - nearest * nearest * 1.3) * mix(0.55, 1.35, clumps), 0.62, plain * 0.8);
	lean *= 1.0 - plain * 0.6;
	float patches = value_noise(p * 0.011) * 0.6 + value_noise(p * 0.05) * 0.4;
	float pick = clamp(mix(luck, 0.5, plain * 0.6) * 0.55 + patches * 0.6 - 0.08, 0.0, 1.0);
	vec3 fall = mix(vec3(0.060, 0.066, 0.030), vec3(0.150, 0.070, 0.022), smoothstep(0.22, 0.60, pick));
	fall = mix(fall, vec3(0.200, 0.122, 0.028), smoothstep(0.62, 0.95, pick));
	vec3 summer = mix(vec3(0.026, 0.052, 0.016), vec3(0.062, 0.098, 0.028), pick);
	summer = mix(summer, summer * 1.5 + vec3(0.02, 0.02, 0.0), season_fresh);
	vec3 bare_woods = mix(vec3(0.075, 0.066, 0.060), vec3(0.135, 0.115, 0.10), pick);
	vec3 color = mix(summer, fall, season_autumn);
	// About a quarter are pines.
	vec3 pine = vec3(0.024, 0.038, 0.022);
	color = mix(bare_woods, color, smoothstep(0.0, 0.7, season_leaves));
	return mix(color, pine, step(0.76, fract(luck * 7.3)) * (1.0 - plain * 0.6)) * (0.35 + shade);
}

void fragment() {
	vec2 p = world.xz;
	float away = from_middle(p);
	float seen = length(VERTEX);
	float fine = value_noise(p * 2.3) * 0.6 + value_noise(p * 7.0) * 0.4;

	// Under the meadow lies old thatch and a little earth.
	vec3 meadow = meadow_color(p);
	vec3 color = vec3(0.0);
	vec3 detail = vec3(0.5, 0.5, 0.95);
	lay(p, GRASS, 2.6, meadow * 0.95, 1.0, 0.0, color, detail);
	lay(p, DIRT, 2.3, vec3(0.105, 0.075, 0.048), smoothstep(0.62, 0.95, value_noise(p * 0.55) * 0.6 + fine * 0.4) * 0.6, 1.5, color, detail);

	// Fallen leaves under the trees.
	float edge = forest_edge(p) + (value_noise(p * 0.03) - 0.5) * 50.0;
	float woods = max(smoothstep(edge - 10.0, edge + 16.0, away + (fine - 0.5) * 10.0), ridge_woods(p));
	vec3 leaves = mix(vec3(0.115, 0.066, 0.034), vec3(0.165, 0.088, 0.036), season_autumn * season_leaves);
	leaves = mix(leaves, vec3(0.075, 0.066, 0.034), 0.5 * season_green);
	lay(p, LITTER, 2.7, leaves, woods, 0.8, color, detail);
	// From far off, the brush between the trees hides the leaves on the ground.
	float brush = woods * smoothstep(50.0, 130.0, seen) * season_leaves;
	vec3 thicket = mix(vec3(0.030, 0.046, 0.018), vec3(0.088, 0.042, 0.018), season_autumn);
	color = mix(color, thicket * (0.6 + 0.8 * value_noise(p * 0.7 + world.y * 0.5)), brush * 0.8);

	// Rock where it is too steep for anything else.
	// Woods hold their soil and leaves on all but the steepest slopes.
	float steep = smoothstep(0.80, 0.62, level + (fine - 0.5) * 0.12 + 0.30 * woods);
	lay(p + world.y * 0.7, ROCK, 4.0, vec3(0.155, 0.145, 0.125), steep * smoothstep(420.0, 250.0, away), 1.0, color, detail);

	// Wet gravel along a river, and trampled yards.
	float bank = 1.0 - smoothstep(0.5, 4.5, river_distance(p) + (fine - 0.5) * 2.0);
	float soaked = 1.0 - smoothstep(-0.5, 1.3, river_distance(p));
	lay(p, GRAVEL, 1.7, mix(vec3(0.20, 0.18, 0.15), vec3(0.085, 0.078, 0.062), soaked), bank, 0.8, color, detail);
	lay(p, DIRT, 2.1, vec3(0.135, 0.095, 0.060), max(bareness(p), river_path(p) * 0.85), 1.4, color, detail);

	// The wagon road: worn dirt, two wheel ruts, and grass left down the middle.
	float across = abs(road_offset(p)) / road_spread + (value_noise(p * 0.9) - 0.5) * 0.7;
	float road = (1.0 - smoothstep(1.3, 2.2, across)) * road_strength(p);
	float rut_line = abs(abs(road_offset(p) + (value_noise(vec2(p.y * 0.35, 3.0)) - 0.5) * 0.25) - 0.78);
	float rut = (1.0 - smoothstep(0.09, 0.30, rut_line)) * road_strength(p);
	float crown = (1.0 - smoothstep(0.15, 0.45, across)) * 0.6 * step(road_spread, 1.5);
	lay(p, DIRT, 2.4, mix(vec3(0.17, 0.118, 0.075), vec3(0.235, 0.17, 0.11), value_noise(p * 0.4)), road * (1.0 - crown), 1.6, color, detail);
	color *= 1.0 - 0.38 * rut * road;
	// The rut has two banks, which catch the light.
	float bank_side = sign(abs(road_offset(p)) - 0.78) * sign(road_offset(p));
	detail.r += bank_side * rut * (1.0 - rut) * 1.3 * road * smoothstep(60.0, 20.0, seen);

	// Distant slopes are unbroken woods.
	float shade = 1.0;
	vec2 lean = vec2(0.0);
	float distant = smoothstep(380.0, 520.0, away);
	if (distant > 0.0) {
		// Far hills are always seen from the valley, so their trees are spaced the way
		// they look from there. Otherwise the slope squeezes them into stripes.
		vec2 hillside = p;
		if (level < 0.97) {
			hillside = place_long == 0.0
					? vec2(atan(p.y, p.x), world.y / away) * 760.0 : vec2(p.y, world.y / away * 760.0);
		}
		color = mix(color, crowns(hillside, away, shade, lean), distant);
		detail = mix(detail, vec3(0.5, 0.5, 1.0), distant);
	}

	// Rain darkens the earth and stands in the ruts.
	float wet = season_wet * (1.0 - distant);
	color *= 1.0 - 0.42 * wet;
	float rough = mix(detail.b, 0.45, wet * 0.6);
	float puddle = smoothstep(0.55, 0.80, value_noise(p * 0.55 + 9.0) * 0.55 + rut * 0.5) * road * smoothstep(0.35, 0.9, season_wet);
	color = mix(color, vec3(0.030, 0.025, 0.018), puddle * 0.8);
	rough = mix(rough, 0.12, puddle);

	// Snow lies thinner on the road and under the far woods.
	float cover = smoothstep(0.0, 0.55, season_snow * 1.25 - value_noise(p * 0.35) * 0.45 - 0.12 * fine);
	cover *= 1.0 - 0.45 * road - 0.28 * woods * (1.0 - distant) - distant * (0.45 + 0.35 * (1.0 - shade));
	cover *= 1.0 - 0.8 * steep;
	lay(p, DRIFT, 3.1, SNOW, cover, 0.6, color, detail);

	ALBEDO = clamp(color, 0.0, 1.0);
	ROUGHNESS = mix(rough, 0.7, cover);
	SPECULAR = 0.35;
	vec2 slope = (detail.rg * 2.0 - 1.0) * smoothstep(120.0, 30.0, seen) * (1.0 - puddle);
	// The pictures lie flat on the land: across is east, and down is south.
	slope += lean * vec2(1.0, -1.0) * distant * 0.9;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, -slope.y, 0.0)).xyz * 0.9);
}
