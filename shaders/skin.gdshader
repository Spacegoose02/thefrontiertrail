shader_type spatial;
render_mode cull_disabled;

// Faces, necks and hands. tools/make_people.py makes the two pictures of each face.
// Vertex red is where hair grows on the head, green where a beard would, blue is
// lips, and alpha is skin that has no picture.

#include "relief.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Red and green tilt the surface, and blue is how much sky a spot sees.
uniform sampler2D shape : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tone : source_color = vec3(0.72, 0.53, 0.44);
uniform vec3 hair : source_color = vec3(0.24, 0.17, 0.12);
// How well the hair of the head hides the skin below it, and how long ago they shaved.
uniform float rooted = 0.0;
uniform float stubble = 0.0;
// Hands take their color from the tone alone.
uniform bool plain = false;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float luck(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

void fragment() {
	vec4 mark = plain ? vec4(0.0, 0.0, 0.0, 1.0) : clamp(COLOR, 0.0, 1.0);
	vec3 color = mix(texture(skin, UV).rgb, tone, mark.a);
	vec3 relief_here = plain ? vec3(0.5, 0.5, 1.0) : texture(shape, UV).rgb;
	float open = mix(relief_here.b, 1.0, mark.a);
	float dark = 1.0 - smoothstep(0.02, 0.25, color.g);

	// Hair about to come through, as specks close up and as a shadow from afar.
	vec2 speck = UV * vec2(520.0, 420.0);
	float near = clamp(1.3 - fwidth(speck.x) * 1.4, 0.0, 1.0);
	float specks = mix(0.42, step(0.60, luck(floor(speck))), near * 0.7);
	float shaved = mark.g * stubble * specks * (1.0 - mark.a);
	color = mix(color, hair * 0.55 + vec3(0.012, 0.016, 0.020), shaved * 0.50);
	float covered = smoothstep(0.35, 1.0, mark.r) * rooted;
	color = mix(color, hair * 0.45, covered);

	// In the folds light comes back redder, having passed through skin.
	vec3 shade = pow(vec3(clamp(open, 0.05, 1.0)), vec3(0.62, 0.95, 1.05));
	ALBEDO = color * mix(0.80, 1.20, dark) * mix(vec3(1.0), shade, 0.75);
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = relief(NORMAL, VERTEX, UV, (relief_here.rg * 2.0 - 1.0) * 0.9 * (1.0 - mark.a));
	SSS_STRENGTH = 0.16;
	float lips = mark.b;
	ROUGHNESS = mix(mix(0.52, 0.45, dark), 0.36, lips);
	SPECULAR = mix(0.40, 0.45, lips) * open * (1.0 - 0.8 * covered);
	RIM = 0.06;
	RIM_TINT = 0.6;
	if (!FRONT_FACING && mark.a < 0.5) {
		// Between the lips you look into a dark mouth, not through the head.
		ALBEDO = vec3(0.020, 0.008, 0.007);
		SPECULAR = 0.0;
		RIM = 0.0;
	}
}
