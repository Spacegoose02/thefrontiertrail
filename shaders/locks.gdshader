shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

// Hair and beards, combed by tools/make_hair.py. The picture tells how light a hair is
// (red), tells hairs apart (green) and how deep in the lock it lies (blue). The vertex
// color tells how near the outside a lock is (red), tells locks apart (green) and runs
// from root to tip (blue). Tangents run along the hair.

uniform sampler2D locks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 color : source_color = vec3(0.24, 0.17, 0.12);
// Hair that lies past this plane is under a hat, so it is not drawn.
uniform vec4 hidden = vec4(0.0, 1.0, 0.0, 10.0);

varying vec3 at;
varying vec3 along;
varying float bright;

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (dot(at, hidden.xyz) > hidden.w) {
		discard;
	}
	vec4 lock = texture(locks, UV);
	float deep = mix(0.42, 1.0, COLOR.r) * mix(0.45, 1.0, lock.b) * mix(0.55, 1.0, smoothstep(0.0, 0.25, COLOR.b));
	// No two hairs are quite the same color, and the ends have seen more sun.
	float tone = mix(0.72, 1.28, lock.g) * mix(0.82, 1.18, COLOR.g) * mix(0.92, 1.15, COLOR.b);
	ALBEDO = mix(vec3(dot(color, vec3(0.30, 0.59, 0.11))), color, 0.78) * 0.85 * tone * mix(0.35, 1.15, lock.r) * deep;
	// Far off the picture shrinks, and the hair would thin with it.
	vec2 texels = UV * vec2(textureSize(locks, 0));
	float shrunk = max(0.0, 0.5 * log2(min(dot(dFdx(texels), dFdx(texels)), dot(dFdy(texels), dFdy(texels)))));
	ALPHA = clamp(lock.a * (1.0 + shrunk * 0.25), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = texels;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	along = normalize(TANGENT);
	bright = deep * mix(0.4, 1.0, lock.r);
	AO = deep;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
}

float gleam(vec3 way, vec3 half_way, float power) {
	float c = dot(way, half_way);
	return smoothstep(-1.0, 0.0, c) * pow(sqrt(max(1.0 - c * c, 0.0)), power);
}

void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.30) / 1.30, 0.0, 1.0);
	vec3 half_way = normalize(LIGHT + VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * facing / PI;
	// Two gleams: one off the hair, and a wider one that has been through it.
	float first = gleam(normalize(along + NORMAL * 0.10), half_way, 90.0) * 0.055;
	float second = gleam(normalize(along - NORMAL * 0.12), half_way, 22.0);
	vec3 through = ALBEDO * 0.32 + vec3(0.005);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * facing * bright * (vec3(first) + through * second) / PI;
}
