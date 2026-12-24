shader_type sky;

uniform vec3 zenith : source_color = vec3(0.24, 0.43, 0.70);
uniform vec3 horizon : source_color = vec3(0.80, 0.82, 0.83);
uniform vec3 warm : source_color = vec3(1.0, 0.80, 0.54);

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

float cloud_noise(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 5; i++) {
		total += value_noise(p) * weight;
		p = p * 2.07 + 17.3;
		weight *= 0.5;
	}
	return total;
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(smoothstep(0.0, 0.75, up), 0.65));

	float toward_sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	color = mix(color, warm, pow(toward_sun, 5.0) * 0.55 * (1.0 - up));
	color += warm * pow(toward_sun, 900.0) * 6.0;

	if (EYEDIR.y > 0.015) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.16) * 1.5;
		float cover = cloud_noise(p * vec2(1.0, 1.7));
		float cloud = smoothstep(0.50, 0.78, cover) * smoothstep(0.015, 0.18, EYEDIR.y);
		vec3 lit = mix(vec3(0.72, 0.75, 0.82), vec3(1.0, 0.96, 0.90), smoothstep(0.9, 0.55, cover));
		color = mix(color, lit, cloud * 0.8);
	}
	COLOR = color;
}
