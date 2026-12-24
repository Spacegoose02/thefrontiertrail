// Every picture made by tools/make_textures.py has this average brightness.
const float PICTURE_MEAN = 0.22;

// Tilts a surface by the slope in a picture. It works out which way the picture
// lies from the screen, so meshes do not have to store it.
vec3 relief(vec3 normal, vec3 at, vec2 uv, vec2 slope) {
	vec3 across = dFdx(at);
	vec3 down = dFdy(at);
	vec2 uv_across = dFdx(uv);
	vec2 uv_down = dFdy(uv);
	vec3 side = cross(down, normal);
	vec3 other = cross(normal, across);
	vec3 tangent = side * uv_across.x + other * uv_down.x;
	vec3 bitangent = side * uv_across.y + other * uv_down.y;
	float most = max(dot(tangent, tangent), dot(bitangent, bitangent));
	if (!(most > 1e-20)) {
		return normal;
	}
	float scale = inversesqrt(most);
	float up = sqrt(max(1.0 - dot(slope, slope), 0.05));
	// Pictures count downward, and the slope is stored with up as positive.
	return normalize(tangent * scale * slope.x + bitangent * scale * slope.y + normal * up);
}
