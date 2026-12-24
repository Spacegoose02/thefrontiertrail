shader_type spatial;

#include "season.gdshaderinc"

// Vertex color: surface color, with alpha 1 on leaves and 0 on bark.
// Instance data: this tree's fall color, with a random number in alpha.

// Pines keep their needles all year.
uniform bool evergreen = false;
// Far trees are one round shape, so they turn to a haze of twigs instead.
uniform bool far = false;

varying vec3 leaf_color;
varying float upward;
varying vec3 at;

vec3 season_color(vec3 fall, float luck) {
	vec3 summer = mix(vec3(0.27, 0.40, 0.17), vec3(0.42, 0.52, 0.22), luck);
	vec3 fresh = mix(vec3(0.52, 0.64, 0.26), vec3(0.68, 0.72, 0.36), luck);
	// A few dogwoods and redbuds bloom before they leaf.
	if (luck > 0.90) {
		fresh = luck > 0.95 ? vec3(0.95, 0.93, 0.90) : vec3(0.80, 0.42, 0.62);
	}
	vec3 grown = mix(summer, fresh, season_fresh);
	// Some trees turn weeks before others.
	return mix(grown, fall, smoothstep(0.0, 0.55, season_autumn * 1.35 - luck * 0.8));
}

void vertex() {
	at = VERTEX;
	float luck = INSTANCE_CUSTOM.a;
	leaf_color = evergreen ? INSTANCE_CUSTOM.rgb : season_color(INSTANCE_CUSTOM.rgb, luck);
	float phase = luck * 6.28;
	float sway = sin(TIME * 0.9 + phase + VERTEX.y * 0.3) * 0.05
			+ sin(TIME * 2.3 + phase * 3.0 + VERTEX.x) * 0.02;
	VERTEX.xz += sway * COLOR.a * vec2(1.0, 0.5);
	if (!evergreen && far) {
		vec3 twigs = mix(vec3(0.40, 0.35, 0.32), vec3(0.50, 0.44, 0.40), luck);
		leaf_color = mix(twigs, leaf_color, smoothstep(0.1, 0.8, season_leaves));
	} else if (!evergreen && COLOR.a > 0.5) {
		// Each clump of leaves falls and grows back in its own time.
		if (season_leaves < 0.02 + 0.93 * fract(COLOR.r * 37.0 + luck * 5.0)) {
			VERTEX = vec3(0.0, 3.5, 0.0);
		}
	}
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	if (far && !evergreen && COLOR.a > 0.5) {
		// A bare crown lets the hillside show between its twigs.
		vec3 cell = floor(at * vec3(5.0, 2.2, 5.0));
		float twig = fract(sin(dot(cell, vec3(12.99, 78.23, 37.72))) * 43758.5);
		if (twig > 0.3 + 0.9 * season_leaves) {
			discard;
		}
	}
	vec3 color = mix(COLOR.rgb, COLOR.rgb * leaf_color, COLOR.a);
	ALBEDO = pow(color, vec3(2.2));
	float held = smoothstep(0.25, 0.7, upward) * season_snow * (evergreen ? 0.85 : 0.6);
	ALBEDO = mix(ALBEDO, SNOW, held);
	BACKLIGHT = ALBEDO * COLOR.a * 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
