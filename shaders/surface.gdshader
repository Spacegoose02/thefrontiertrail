shader_type spatial;

// Everything that people build, wear or carry. MeshKit gives each vertex a color,
// the number of a picture and its polish in UV2, and where on the picture it lies.
// Vertex alpha below 1 marks what snow settles on, such as a roof.

#include "season.gdshaderinc"
#include "relief.gdshaderinc"

uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray details : filter_linear_mipmap_anisotropic, repeat_enable;

const float WOOD = 0.0;
const float RUBBLE = 5.0;
const float SHINGLE = 6.0;
const float CLOTH = 9.0;
const float SMOOTH = 13.0;
const float EARTH = 14.0;

varying float upward;

void vertex() {
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	float layer = floor(UV2.x + 0.5);
	// At the rim of a triangle these can run past its corners. A color below
	// zero has no power, and one such dot would glow as a ball of light.
	vec3 paint = clamp(COLOR.rgb, 0.0, 1.0);
	float polish = clamp(UV2.y, 0.0, 1.0);
	vec3 picture = texture(colors, vec3(UV, layer)).rgb / PICTURE_MEAN;
	// A much larger copy breaks up the repeats.
	// The stones of one wall, the grain of one board and one coat of paint are much alike.
	picture = mix(picture, vec3(1.0), max(polish, layer == RUBBLE ? 0.45 : (layer == WOOD || layer == SHINGLE || layer == SMOOTH ? 0.35 : 0.0)));
	picture *= mix(1.0, texture(colors, vec3(UV * 0.137 + 0.31, layer)).g / PICTURE_MEAN, 0.30);
	vec3 detail = texture(details, vec3(UV, layer)).rgb;
	float outside = step(COLOR.a, 0.9);

	vec3 color = pow(paint, vec3(2.2)) * picture;
	if (layer == CLOTH) {
		// Plant dyes are never bright.
		color = mix(vec3(dot(color, vec3(0.25, 0.65, 0.10))), color, 0.66) * 0.80;
	}
	float rough = mix(detail.b, 0.16, polish);
	float wet = season_wet * outside * smoothstep(-0.2, 0.5, upward);
	bool earth = layer == EARTH;
	color *= 1.0 - (earth ? 0.22 : 0.45) * wet;
	rough = mix(rough, earth ? 0.6 : 0.28, wet * 0.8);

	float settled = outside * smoothstep(0.30, 0.55, upward + (detail.g - 0.5) * 0.4);
	settled *= smoothstep(0.03, 0.35, season_snow - 0.12 * (1.0 - min(picture.g, 1.0)));
	ALBEDO = mix(color, SNOW * mix(0.92, 1.0, picture.g), settled);
	ROUGHNESS = mix(rough, 0.75, settled);
	SPECULAR = mix(0.4, 0.7, polish);
	NORMAL = relief(NORMAL, VERTEX, UV, (detail.rg * 2.0 - 1.0) * (1.0 - 0.75 * settled) * (1.0 - polish));
}
