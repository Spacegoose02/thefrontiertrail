shader_type sky;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
// From 0 for a clear sky to 1 for a heavy one, and from 0 for day to 1 for night.
uniform float gloom = 0.0;
uniform float night = 0.0;
// How much of the sky the heaped clouds cover.
uniform float cover = 0.35;
// How far the clouds have blown.
uniform vec2 drift = vec2(0.0);
// A stroke of lightning, and where it falls.
uniform float flash = 0.0;
uniform vec3 flash_at = vec3(0.0, 0.3, -1.0);
// The sun stays where it is even when the moon lights the land.
uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 41.0);
}

// The color of clear air: blue overhead, pale at the horizon, and warm around a low sun.
vec3 air(vec3 way, vec3 sun) {
	float up = max(way.y, 0.0);
	float low = 1.0 - smoothstep(0.0, 0.45, sun.y);
	float toward = dot(way, sun);
	vec3 overhead = mix(vec3(0.085, 0.215, 0.52), vec3(0.075, 0.125, 0.30), low);
	vec3 edge = mix(vec3(0.44, 0.58, 0.76), vec3(0.62, 0.42, 0.30), low * (0.45 + 0.55 * smoothstep(-0.6, 0.9, toward)));
	float thick = exp(-up * 4.2);
	vec3 color = mix(overhead, edge, thick);
	// Haze scatters light forward, in a wide glow and a narrow one.
	vec3 beam = mix(vec3(1.0, 0.93, 0.80), vec3(1.0, 0.50, 0.22), low);
	float ahead = max(toward, 0.0);
	color += beam * (pow(ahead, 6.0) * 0.13 + pow(ahead, 60.0) * 0.22) * (0.35 + 0.65 * thick + 0.3 * low);
	return color;
}

float heap(vec2 p, float level) {
	float shape = texture(clouds, p).r;
	float wisps = texture(clouds, p * 4.3 + 0.37).b;
	float body = shape - (1.0 - wisps) * 0.16;
	return smoothstep(level, level + 0.20, body);
}

void sky() {
	vec3 sun = normalize(sun_at);
	vec3 way = EYEDIR;
	vec3 color = air(way, sun);
	float low = 1.0 - smoothstep(0.0, 0.45, sun.y);
	vec3 sunlight = mix(vec3(1.0, 0.95, 0.87), vec3(1.0, 0.56, 0.30), low);
	float clear = 1.0 - gloom;

	// The sun itself, dimmed behind cloud.
	float disc = smoothstep(0.99985, 0.99996, dot(way, sun));
	float veil = 0.0;

	if (way.y > 0.0) {
		// Thin high streaks.
		vec2 high = way.xz / (way.y + 0.10) * 0.055 + drift * 0.4;
		float streak = smoothstep(0.50, 0.95, texture(clouds, high).g) * smoothstep(0.02, 0.25, way.y);
		color = mix(color, mix(vec3(0.80, 0.84, 0.90), sunlight, 0.4), streak * 0.42 * clear);

		// Under a full overcast no blue shows between the clouds.
		vec3 sheet = mix(vec3(0.62, 0.65, 0.69), vec3(0.34, 0.37, 0.41), gloom) * mix(1.0, 0.62, low);
		sheet *= 0.85 + 0.3 * texture(clouds, high * 0.7).r;
		color = mix(color, sheet, smoothstep(0.80, 0.97, cover));

		// Heaped clouds, lit from the sun's side and dark beneath.
		vec2 p = way.xz / (way.y + 0.075) * 0.085 + drift;
		float level = mix(0.82, 0.14, cover);
		float thick = heap(p, level);
		if (thick > 0.0) {
			vec2 to_sun = normalize(sun.xz + 0.0001) * 0.011;
			float shade = heap(p + to_sun, level - 0.05) * 0.5 + heap(p + to_sun * 2.4, level - 0.05) * 0.3
					+ heap(p + to_sun * 4.5, level) * 0.2;
			float light = exp(-shade * thick * mix(1.7, 2.6, gloom));
			vec3 dark = mix(vec3(0.36, 0.42, 0.52), vec3(0.33, 0.29, 0.34), low);
			vec3 lit = mix(dark, sunlight * 1.05, light);
			// Bright edges where the sun is behind.
			lit += sunlight * pow(max(dot(way, sun), 0.0), 12.0) * (1.0 - thick) * 0.7;
			vec3 heavy = mix(vec3(0.17, 0.19, 0.225), vec3(0.40, 0.43, 0.47), light * 0.75 + 0.25 * texture(clouds, p * 2.1).b);
			lit = mix(lit, heavy, smoothstep(0.3, 1.0, gloom));
			float seen = thick * smoothstep(0.0, 0.13, way.y);
			veil = seen;
			color = mix(color, lit, seen * mix(0.93, 1.0, gloom));
		}
	}
	// Rain and snow hide the horizon.
	color = mix(color, vec3(0.40, 0.44, 0.49), gloom * exp(-max(way.y, 0.0) * 5.0) * 0.85);
	color += sunlight * disc * 40.0 * clear * (1.0 - veil) * step(night, 0.6);

	if (night > 0.0) {
		vec3 dark = color * vec3(0.020, 0.030, 0.058);
		vec2 cell = way.xz / (abs(way.y) + 0.4) * 190.0;
		float luck = hash(floor(cell));
		float star = step(0.9955, luck) * smoothstep(0.42, 0.05, length(fract(cell) - 0.5));
		dark += star * vec3(0.8, 0.88, 1.0) * fract(luck * 713.0) * smoothstep(0.03, 0.3, way.y) * clear * (1.0 - veil);
		vec3 moon = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
		float face = smoothstep(0.99972, 0.99980, dot(way, moon));
		float marks = 0.75 + 0.35 * texture(clouds, way.xz * 14.0).r;
		dark += (vec3(0.95, 0.95, 0.88) * face * marks * 1.6 + vec3(0.3, 0.38, 0.55) * pow(max(dot(way, moon), 0.0), 90.0) * 0.16) * clear * (1.0 - veil * 0.9);
		color = mix(color, dark, night);
	}
	color += vec3(0.62, 0.70, 1.0) * flash * (0.35 + 1.5 * pow(max(dot(way, normalize(flash_at)), 0.0), 7.0));
	COLOR = color;
}
