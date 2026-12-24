shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;

// Rings that spread over the water from one spot. Age runs from 0 to 1.

instance uniform float age = 0.0;
instance uniform float strong = 1.0;

void fragment() {
	float out_from = length(UV - 0.5) * 2.0;
	float ring = 0.0;
	for (int i = 0; i < 3; i++) {
		float at = age - float(i) * 0.16;
		if (at > 0.0) {
			ring += (1.0 - smoothstep(0.0, 0.045, abs(out_from - at))) * (1.0 - at) * (1.0 - 0.28 * float(i));
		}
	}
	ALBEDO = vec3(0.72, 0.78, 0.80);
	ROUGHNESS = 0.3;
	ALPHA = clamp(ring * strong * (1.0 - age), 0.0, 1.0) * 0.75;
}
