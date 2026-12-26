shader_type spatial;

// The coat of a horse or an ox. The picture from tools/make_beasts.py tilts the
// surface with its red and green, and its blue says how much sky a spot sees.
// Vertex red is where the legs and muzzle turn dark, green is the pale underside,
// and alpha is hoof or horn. UV2 is where on the animal a spot lies, in meters.

uniform sampler2D shape : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D coat : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.36, 0.20, 0.11);
uniform vec3 points : source_color = vec3(0.07, 0.055, 0.05);
uniform vec3 pale : source_color = vec3(0.45, 0.32, 0.22);
// How much of it is broken by white patches, and which pattern they take.
uniform float pied = 0.0;
uniform float luck = 0.0;

const vec3 HORN = vec3(0.44, 0.36, 0.25);
const vec3 HOOF = vec3(0.030, 0.024, 0.020);

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

float blot(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(cell), dice(cell + vec2(1, 0)), f.x), mix(dice(cell + vec2(0, 1)), dice(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec4 mark = clamp(COLOR, 0.0, 1.0);
	vec3 picture = texture(shape, UV).rgb;
	vec3 hairs = texture(coat, UV2 * vec2(3.2, 4.0)).rgb;
	float broad = texture(coat, UV2 * vec2(0.55, 0.45) + 0.3).b;
	float soft = 1.0 - mark.a;

	vec3 hide = mix(color, pale, mark.g * 0.75);
	hide *= mix(1.0, 0.72 + 0.56 * hairs.b, 0.8) * (0.86 + 0.28 * broad);
	if (pied > 0.0) {
		vec2 at = UV2 * vec2(2.1, 2.6) + luck * 7.3;
		float patch_of = blot(at) * 0.62 + blot(at * 2.3 + 4.0) * 0.28 + blot(at * 9.0) * 0.10 + mark.g * 0.12;
		hide = mix(hide, vec3(0.52, 0.47, 0.38) * (0.8 + 0.4 * hairs.b), smoothstep(0.80 - pied, 0.83 - pied, patch_of));
	}
	hide = mix(hide, points * (0.7 + 0.6 * hairs.b), mark.r);
	vec3 hard = mix(HORN, HOOF, mark.r) * (0.85 + 0.3 * blot(UV2 * vec2(30.0, 8.0)));
	float open = mix(0.35, 1.0, picture.b);
	ALBEDO = mix(hide, hard, mark.a) * mix(1.0, open, 0.6);
	AO = open;
	AO_LIGHT_AFFECT = 0.25;
	vec2 slope = picture.rg * 2.0 - 1.0 + (hairs.rg * 2.0 - 1.0) * 0.30 * soft;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	ROUGHNESS = mix(mix(0.62, 0.50, hairs.b), 0.42, mark.a);
	SPECULAR = 0.32;
	// Short hair catches the light along the edge of the body.
	RIM = 0.10 * soft;
	RIM_TINT = 0.7;
}
