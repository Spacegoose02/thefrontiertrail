shader_type spatial;

// An eyeball, drawn from the way each spot faces, so that it can look about.
// UV.x is 0 for one eye and 1 for the other.

uniform vec3 iris : source_color = vec3(0.23, 0.13, 0.06);
// Where they look, across and up, in radians.
uniform vec2 gaze = vec2(0.0);

// The lids open a little below the middle of the ball.
const float REST = 0.25;

varying vec3 way;

void vertex() {
	way = NORMAL;
}

float luck(float p) {
	return fract(sin(p * 91.7) * 43758.5);
}

float threads(float a) {
	float cell = floor(a);
	return mix(luck(cell), luck(cell + 1.0), smoothstep(0.0, 1.0, fract(a)));
}

void fragment() {
	vec3 toward = normalize(vec3(sin(gaze.x), tan(gaze.y - REST), -cos(gaze.x)));
	vec3 d = normalize(way);
	float off = acos(clamp(dot(d, toward), -1.0, 1.0));
	// Across and down the front of the eye, for the threads of the iris.
	vec2 flat_at = vec2(dot(d, normalize(cross(toward, vec3(0.0, 1.0, 0.0)))), d.y - toward.y);
	float round_about = atan(flat_at.y, flat_at.x);
	const float WIDE = 0.50;
	float edge = fwidth(off) + 0.015;
	float in_iris = smoothstep(WIDE + edge, WIDE - edge - 0.03, off);
	float in_pupil = smoothstep(0.185 + edge, 0.185 - edge, off);

	float t = off / WIDE;
	float thread = threads(round_about * 14.0 + 40.0) * 0.6 + threads(round_about * 31.0 + 90.0) * 0.4;
	vec3 color = iris * (0.40 + 0.75 * thread) * mix(0.85, 0.45, smoothstep(0.45, 0.95, t));
	// Paler where light through the cornea gathers, across from the sky.
	color *= 1.0 + 0.55 * smoothstep(0.25, -0.45, flat_at.y);
	color *= 1.0 - 0.80 * smoothstep(0.80, 1.0, t);
	color = mix(color, vec3(0.004), in_pupil);

	vec3 white = mix(vec3(0.27, 0.235, 0.205), vec3(0.25, 0.135, 0.105), smoothstep(0.62, 1.15, off) * 0.75);
	color = mix(white, color, in_iris);
	// The lids and lashes keep the light off the upper half.
	float lid = mix(1.0, 0.34, smoothstep(-0.02, 0.36, d.y)) * mix(1.0, 0.62, smoothstep(0.45, 0.95, abs(d.x)));
	ALBEDO = color * lid;
	AO = lid;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.10;
	// Any more, and the whole eye turns the color of the sky.
	SPECULAR = 0.16 * lid;
}
