shader_type spatial;

// Your own hands, close up. tools/make_hands.py cuts the picture out of a photograph
// of skin, and vertex red is how much sky each spot sees.

#include "relief.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Out of doors all day.
uniform vec3 weathered : source_color = vec3(0.92, 0.84, 0.80);

void fragment() {
	vec3 color = texture(skin, UV).rgb;
	float open = clamp(COLOR.r, 0.0, 1.0);
	// In the folds light comes back redder, having passed through skin.
	vec3 shade = pow(vec3(clamp(open, 0.05, 1.0)), vec3(0.70, 1.15, 1.25));
	ALBEDO = color * weathered * mix(vec3(1.0), shade, 0.85);
	AO = open;
	AO_LIGHT_AFFECT = 0.4;
	// Creases and knuckles show in the picture as darker lines.
	vec2 step_out = vec2(1.0 / 1024.0, 1.0 / 512.0) * 1.5;
	float here = color.g;
	vec2 slope = vec2(here - texture(skin, UV + vec2(step_out.x, 0.0)).g, here - texture(skin, UV + vec2(0.0, step_out.y)).g);
	NORMAL = relief(NORMAL, VERTEX, UV, clamp(slope * 5.0, -0.8, 0.8));
	SSS_STRENGTH = 0.12;
	ROUGHNESS = 0.56;
	SPECULAR = 0.35 * open;
}
