shader_type spatial;

// Vertex color: surface color, with alpha 1 on leaves and 0 on bark.
// Instance data: this tree's leaf color, with a random number in alpha.

varying vec3 leaf_color;

void vertex() {
	leaf_color = INSTANCE_CUSTOM.rgb;
	float phase = INSTANCE_CUSTOM.a * 6.28;
	float sway = sin(TIME * 0.9 + phase + VERTEX.y * 0.3) * 0.05
			+ sin(TIME * 2.3 + phase * 3.0 + VERTEX.x) * 0.02;
	VERTEX.xz += sway * COLOR.a * vec2(1.0, 0.5);
}

void fragment() {
	vec3 color = mix(COLOR.rgb, COLOR.rgb * leaf_color, COLOR.a);
	ALBEDO = pow(color, vec3(2.2));
	BACKLIGHT = ALBEDO * COLOR.a * 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
