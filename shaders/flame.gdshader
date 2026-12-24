shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Tongues of fire on a card that turns to face you. The card stands on its lower edge.

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0;
// So that no two fires, or cards of one fire, move alike.
uniform float luck = 0.0;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - root;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	vec3 at = side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	at += normalize(to_eye) * 0.02 * luck;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(root + at, 1.0);
}

void fragment() {
	float high = 1.0 - UV.y;
	float slow = TIME * 0.55 + luck * 7.3;
	float big = texture(ripples, vec2(UV.x * 0.35 + luck, UV.y * 0.30 + slow)).r - 0.5;
	float small = texture(ripples, vec2(UV.x * 0.9 - luck, UV.y * 0.55 + slow * 1.9)).g - 0.5;
	float across = (UV.x - 0.5) * 2.0 + (big * 0.9 + small * 0.6) * high;
	// Three tongues, the middle one tallest.
	float tongue = 0.0;
	for (int i = -1; i <= 1; i++) {
		float middle = float(i) * 0.42;
		float beat = 0.80 + 0.20 * sin(TIME * (5.0 + float(i)) + luck * 9.0 + float(i) * 2.0);
		float tall = (i == 0 ? 0.95 : 0.62) * beat;
		float part = high / tall;
		float wide = 0.36 * pow(max(1.0 - part, 0.0), 0.7) * smoothstep(-0.15, 0.18, part + 0.05);
		tongue = max(tongue, smoothstep(0.0, 0.30, wide - abs(across - middle * (1.0 - part * 0.5))) * step(part, 1.0));
	}
	float heat = clamp(tongue * (1.25 - high * 0.75) + small * 0.5 * tongue, 0.0, 1.4);
	vec3 color = mix(vec3(0.85, 0.10, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.1, 0.6, heat));
	color = mix(color, vec3(1.0, 0.80, 0.38), smoothstep(0.65, 1.25, heat));
	ALBEDO = color * heat * heat * 3.2 * strength;
}
