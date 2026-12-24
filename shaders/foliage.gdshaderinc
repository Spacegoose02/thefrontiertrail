// The color of leaves through the year, shared by near and far trees.

#include "season.gdshaderinc"

vec3 season_color(vec3 fall, float luck) {
	vec3 summer = mix(vec3(0.24, 0.33, 0.13), vec3(0.36, 0.43, 0.18), luck);
	vec3 fresh = mix(vec3(0.42, 0.52, 0.20), vec3(0.55, 0.60, 0.28), luck);
	// A few dogwoods and redbuds bloom before they leaf.
	if (luck > 0.92) {
		fresh = luck > 0.96 ? vec3(0.88, 0.86, 0.82) : vec3(0.68, 0.38, 0.54);
	}
	vec3 grown = mix(summer, fresh, season_fresh);
	// Some trees turn weeks before others.
	vec3 now = mix(grown, fall, smoothstep(0.0, 0.55, season_autumn * 1.35 - luck * 0.8));
	return pow(now, vec3(2.2));
}

vec2 sway(vec3 root, vec3 at, float loose, float time) {
	float strong = length(season_wind);
	float roll = sin(time * (0.7 + 0.35 * strong) + root.x * 0.05 + root.z * 0.04);
	float gust = 0.5 + 0.5 * roll;
	float high = at.y * at.y * 0.0011;
	vec2 bend = season_wind * high * (0.35 + 0.65 * gust);
	float flutter = sin(time * (2.6 + strong) + at.x * 1.9 + at.z * 2.3 + root.x) * 0.035 * loose * (0.5 + strong);
	return bend + vec2(flutter, flutter * 0.7);
}
