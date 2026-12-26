shader_type spatial;

// What people wear. The picture from tools/make_clothes.py holds the folds: red and
// green tilt the surface, and blue is how much sky a spot sees. UV2 says which dye
// a part takes, and how many meters the picture spans there.

uniform sampler2D folds : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray details : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dyes[10] : source_color;
// Stripes or a small print on some of the cloth: which dye, and what kind.
uniform int printed = -1;
uniform int print_kind = 0;

#include "relief.gdshaderinc"

const float CLOTH = 9.0;
const int TIE = 4;
const int LEATHER = 5;
const int BRASS = 6;

void fragment() {
	int dye = clamp(int(UV2.x + 0.5), 0, 9);
	vec3 fold = texture(folds, UV).rgb;
	vec2 at = UV * UV2.y;
	vec2 weave = at * 4.5;
	vec3 picture = texture(colors, vec3(weave, CLOTH)).rgb / PICTURE_MEAN;
	vec3 detail = texture(details, vec3(weave, CLOTH)).rgb;
	float woven = dye == LEATHER || dye == BRASS ? 0.0 : (dye == TIE ? 0.4 : 1.0);

	vec3 color = dyes[dye];
	if (dye == printed) {
		if (print_kind == 1) {
			// Sprigs, in offset rows.
			vec2 grid = at / vec2(0.030, 0.026);
			grid.x += 0.5 * mod(floor(grid.y), 2.0);
			vec2 spot = fract(grid) - 0.5;
			float far = length(spot * vec2(1.0, 1.3)) + 0.05 * sin(atan(spot.y, spot.x) * 5.0);
			float soft = fwidth(grid.x) + 0.02;
			color = mix(color, mix(color, vec3(0.72, 0.66, 0.54), 0.55), smoothstep(0.17 + soft, 0.17 - soft, far) * clamp(1.4 - soft * 2.5, 0.25, 1.0));
		} else {
			float line = abs(fract(at.x / 0.022) - 0.5);
			float soft = fwidth(at.x / 0.022) + 0.02;
			color = mix(color, color * 0.55, smoothstep(0.13 + soft, 0.13 - soft, line) * clamp(1.4 - soft * 2.0, 0.2, 1.0));
		}
	}
	// Plant dyes are never bright, and cloth fades where it is rubbed.
	color = mix(color, vec3(dot(color, vec3(0.25, 0.65, 0.10))), dye == BRASS ? 0.0 : 0.25);
	color *= mix(vec3(1.0), picture, 0.45 * woven);
	color *= mix(1.0, texture(colors, vec3(at * 0.31 + 0.31, CLOTH)).g / PICTURE_MEAN, 0.25);
	float open = mix(0.30, 1.0, fold.b);
	ALBEDO = color * mix(1.0, open, 0.55);
	AO = open;
	AO_LIGHT_AFFECT = 0.2;
	vec2 slope = fold.rg * 2.0 - 1.0 + (detail.rg * 2.0 - 1.0) * 0.28 * woven;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	METALLIC = dye == BRASS ? 0.8 : 0.0;
	ROUGHNESS = dye == BRASS ? 0.38 : (dye == LEATHER ? 0.50 : (dye == TIE ? 0.55 : 0.88));
	SPECULAR = woven > 0.0 ? 0.25 : 0.45;
	// Loose threads catch the light along the edge.
	RIM = 0.12 * woven;
	RIM_TINT = 0.8;
	if (!FRONT_FACING) {
		ALBEDO *= 0.55;
	}
}
