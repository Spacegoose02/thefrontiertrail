shader_type spatial;
render_mode cull_disabled;

// UV is meters across from the middle of the river, and meters along it.

#include "season.gdshaderinc"

uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;

uniform float half_width = 9.0;
// Where along the river the shallow bar lies, and how much the water breaks on it.
uniform bool creek = false;
uniform float ford_at = 100000.0;
uniform float ford_strength = 0.0;

varying float away;

void vertex() {
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

vec3 moving(vec2 p, float speed) {
	// Two copies take turns, so the pattern flows without stretching.
	float beat = TIME * speed;
	float a = fract(beat);
	float b = fract(beat + 0.5);
	vec3 one = texture(ripples, p + vec2(0.0, a * 0.7)).rgb;
	vec3 two = texture(ripples, p + vec2(0.37, b * 0.7 + 0.21)).rgb;
	return mix(one, two, abs(a * 2.0 - 1.0));
}

void fragment() {
	float bar = (1.0 - smoothstep(6.0, 14.0, abs(UV.y - ford_at))) * ford_strength;
	float quick = creek ? 0.42 : 0.30;
	vec3 wide = moving(UV * vec2(0.13, 0.085), quick * 0.55);
	vec3 fine = moving(UV * vec2(0.42, 0.30) + 0.4, quick);
	vec2 slope = (wide.rg - 0.5) * 0.75 + (fine.rg - 0.5) * (creek ? 0.75 : 0.4);
	float rough_water = 0.50 + bar * 1.2 + (creek ? 0.45 : 0.0) + 0.5 * season_wet;
	slope *= rough_water * mix(1.0, 0.35, smoothstep(15.0, 160.0, away));
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);

	// Look through to the bed, bent a little by the ripples.
	vec2 bent = SCREEN_UV + slope * 0.05 / max(away * 0.12, 1.0);
	float bed = texture(depths, bent).r;
	vec4 there = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, bed, 1.0);
	float deep = VERTEX.z - there.z / there.w;
	if (deep < 0.0) {
		bent = SCREEN_UV;
		bed = texture(depths, bent).r;
		there = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, bed, 1.0);
		deep = VERTEX.z - there.z / there.w;
	}
	deep = max(deep, 0.0);
	vec3 floor_color = clamp(textureLod(behind, bent, 0.0).rgb, 0.0, 4.0);
	vec3 clear = exp(-deep * vec3(1.15, 0.62, 0.72));
	vec3 murk = vec3(0.020, 0.040, 0.032);

	// White water on the shallows, over stones and at the edge.
	float stones = smoothstep(0.55, 0.80, texture(ripples, UV * vec2(0.021, 0.008)).b) * (creek ? 1.0 : 0.0);
	float edge = 1.0 - smoothstep(0.0, 0.35, deep);
	float broken = clamp(bar * 0.75 + stones * 0.55 + edge * (creek ? 0.35 : 0.2), 0.0, 1.0);
	float foam = smoothstep(1.00 - broken * 0.6, 1.45 - broken * 0.6, wide.b * 0.8 + fine.b * 0.5);
	foam *= smoothstep(0.02, 0.3, broken) * mix(1.0, 0.7, smoothstep(10.0, 60.0, away));

	// Ice reaches out from the banks in deep winter.
	float rim = smoothstep(half_width - 4.5, half_width + 0.5, abs(UV.x) + (wide.b - 0.5) * 3.0);
	float ice = smoothstep(0.35, 0.8, season_snow) * rim;

	ALBEDO = mix(mix(murk, vec3(0.70, 0.74, 0.74), foam), SNOW * 0.9, ice);
	EMISSION = floor_color * clear * (1.0 - foam) * (1.0 - ice);
	ROUGHNESS = mix(mix(0.12, 0.6, foam), 0.5, ice);
	SPECULAR = 0.5;
	// Fades out where it meets the bank.
	ALPHA = clamp(deep * 9.0 + ice, 0.0, 1.0);
}
