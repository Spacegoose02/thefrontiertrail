shader_type spatial;
render_mode cull_back;

// Short hair such as a beard, drawn as thin layers one above another. Vertex
// alpha says how far out a layer is, from 0 at the skin to 1 at the tips.

// How many hairs to a meter.
uniform float fine = 900.0;
uniform float curl = 0.0;

varying vec3 at;
varying float out_way;

void vertex() {
	at = VERTEX;
	out_way = COLOR.a;
}

float luck(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	// Hairs hang, and curl a little on the way out.
	vec3 p = at * fine;
	p.y = p.y * mix(0.16, 0.7, curl) + out_way * mix(2.5, 0.5, curl);
	p.xz += vec2(sin(at.y * 400.0), cos(at.y * 400.0)) * out_way * mix(0.3, 1.4, curl);
	float hair = luck(floor(p) + 100.0);
	if (hair < out_way * 0.86 + 0.05) {
		discard;
	}
	vec3 color = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	ALBEDO = color * mix(0.45, 1.25, clamp(out_way, 0.0, 1.0)) * mix(0.7, 1.35, hair);
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
