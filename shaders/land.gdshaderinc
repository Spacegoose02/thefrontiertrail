// Shared by the ground and the grass so that both agree on where the road is.

#include "season.gdshaderinc"

uniform vec4 road_waves;
uniform float road_end;
uniform float forest_start;
// Wider than 1 for a town street.
uniform float road_spread = 1.0;
// 0 when there is no river.
uniform float river_offset = 0.0;
uniform float river_width = 18.0;
uniform bool river_crosses = false;
// How far along the road a river crosses it.
uniform float river_at = 0.0;
// Half the length of a stretch of country along the road. 0 for a round place.
uniform float place_long = 0.0;
// How far the woods draw back along the road, how often, and from where.
uniform vec3 glades = vec3(0.0);
// A patch of bare earth: x, z and radius.
uniform vec3 bare = vec3(0.0);

// Valley sides: distance from the road to the near ridge (0 for no valley), and
// the width of level ground on the far bank.
uniform float ridge_start = 0.0;
uniform float bench = 17.0;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 41.0);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// Signed distance across the road from its middle, in meters.
float road_offset(vec2 p) {
	return p.x - (road_waves.x * sin(p.y * road_waves.y) + road_waves.z * sin(p.y * road_waves.w));
}

// Distance from the middle of a round place, or from the road in a long one.
float from_middle(vec2 p) {
	if (place_long == 0.0) {
		return length(p);
	}
	return length(vec2(road_offset(p), max(abs(p.y) - place_long, 0.0)));
}

// Where the open ground ends, measured the same way.
float forest_edge(vec2 p) {
	return forest_start + glades.x * sin(p.y * glades.y + glades.z);
}

// Distance from the water's edge. Large when there is no river.
float river_distance(vec2 p) {
	if (river_crosses) {
		return abs(p.y - river_at - 9.0 * sin(p.x * 0.009)) - river_width * 0.5;
	}
	return river_offset == 0.0 ? 1000.0 : abs(road_offset(p) - river_offset) - river_width * 0.5;
}

// How deep in the woods this is, on the slopes either side of a valley.
float ridge_woods(vec2 p) {
	if (ridge_start == 0.0) {
		return 0.0;
	}
	float near = smoothstep(ridge_start, ridge_start + 12.0, -road_offset(p));
	float far = road_offset(p) > river_offset
			? smoothstep(bench, bench + 10.0, river_distance(p)) : 0.0;
	return max(near, far);
}

// The level path along the far bank.
float river_path(vec2 p) {
	if (ridge_start == 0.0 || road_offset(p) < river_offset) {
		return 0.0;
	}
	return 1.0 - smoothstep(0.8, 1.7, abs(river_distance(p) - 5.0));
}

float bareness(vec2 p) {
	return bare.z == 0.0 ? 0.0 : 1.0 - smoothstep(bare.z * 0.7, bare.z, length(p - bare.xy));
}

float road_strength(vec2 p) {
	return 1.0 - smoothstep(road_end - 80.0, road_end, from_middle(p));
}

vec3 meadow_color(vec2 p) {
	vec3 gold = vec3(0.30, 0.225, 0.10);
	vec3 green = vec3(0.115, 0.125, 0.045);
	float patches = value_noise(p * 0.045) * 0.65 + value_noise(p * 0.19) * 0.35;
	vec3 fall = mix(green, gold, smoothstep(0.25, 0.72, patches));
	vec3 summer = mix(vec3(0.055, 0.098, 0.022), vec3(0.120, 0.160, 0.042), patches);
	vec3 winter = mix(vec3(0.185, 0.145, 0.088), vec3(0.27, 0.215, 0.135), patches);
	return mix(mix(fall, summer, season_green), winter, season_dead);
}
