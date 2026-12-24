shader_type spatial;

// Faces and hands. The pictures and shapes come from MakeHuman: see art/CREDITS.md.

uniform sampler2DArray skins : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float layer = 0.0;

void fragment() {
	vec3 color = texture(skins, vec3(UV, layer)).rgb;
	float dark = 1.0 - smoothstep(0.02, 0.25, color.g);
	ALBEDO = color * mix(0.86, 1.25, dark);
	// Light passes a little way into skin, and comes out redder.
	BACKLIGHT = color * vec3(0.14, 0.035, 0.02);
	ROUGHNESS = mix(0.56, 0.46, dark);
	SPECULAR = 0.38;
	RIM = 0.08;
	RIM_TINT = 0.6;
}
