shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, unshaded;

// A raindrop drawn out by its speed, or a soft flake of snow.

uniform bool snow = false;

varying float away;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 up = snow ? INV_VIEW_MATRIX[1].xyz : normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(up, to_eye));
	vec3 at = middle + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	away = length(CAMERA_POSITION_WORLD - middle);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float near = smoothstep(0.4, 1.4, away);
	if (snow) {
		ALBEDO = vec3(0.80, 0.84, 0.90);
		ALPHA = smoothstep(1.0, 0.25, length(p)) * 0.9 * near;
	} else {
		ALBEDO = vec3(0.55, 0.61, 0.68);
		ALPHA = (1.0 - p.x * p.x) * (1.0 - p.y * p.y) * 0.20 * near;
	}
}
