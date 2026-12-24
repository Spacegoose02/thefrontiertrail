shader_type spatial;

// UV is meters across from the middle of the river, and meters along it.

uniform float half_width = 9.0;
// Where along the river the shallow bar lies, and how much the water breaks on it.
uniform bool creek = false;
uniform float ford_at = 100000.0;
uniform float ford_strength = 0.0;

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

float ripples(vec2 p) {
	return value_noise(p * vec2(0.9, 0.35) + vec2(0.0, TIME * 0.55)) * 0.6
			+ value_noise(p * vec2(2.3, 0.9) + vec2(4.0, TIME * 1.4)) * 0.4;
}

void fragment() {
	float here = ripples(UV);
	vec2 slope = vec2(ripples(UV + vec2(0.15, 0.0)) - here, ripples(UV + vec2(0.0, 0.15)) - here);
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x * 1.6, 1.0, -slope.y * 1.6, 0.0)).xyz);

	vec3 deep = vec3(0.035, 0.075, 0.07);
	vec3 shallow = vec3(0.13, 0.15, 0.09);
	vec3 color = mix(deep, shallow, smoothstep(half_width - 5.0, half_width + 2.0, abs(UV.x)));
	if (creek) {
		color = shallow * 1.3;
	}
	// Broken water where the river runs over stones.
	float riffle = smoothstep(0.55, 0.8, value_noise(vec2(UV.x * 0.12, UV.y * 0.035)));
	float bar = (1.0 - smoothstep(6.0, 13.0, abs(UV.y - ford_at))) * ford_strength;
	color = mix(color, shallow * 1.5, bar * 0.8);
	riffle = max(riffle, bar);
	color = mix(color, vec3(0.62, 0.66, 0.64), riffle * smoothstep(0.62, 0.80, here));
	ALBEDO = color;
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
