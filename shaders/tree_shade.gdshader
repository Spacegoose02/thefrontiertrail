shader_type spatial;
render_mode cull_disabled;

// Leaves that are never seen and only cast shadows. They are plain shapes with
// no holes to look up, because the holes made shadows the slowest part of a wood.
// Vertices move as they do in leaves.gdshader.

#include "foliage.gdshaderinc"

uniform bool evergreen = false;

void vertex() {
	float luck = INSTANCE_CUSTOM.a;
	mat3 turn = mat3(MODEL_MATRIX);
	vec2 push = sway(MODEL_MATRIX[3].xyz, VERTEX, COLOR.a, TIME);
	VERTEX += (vec3(push.x, 0.0, push.y) * turn) / dot(turn[0], turn[0]);
	if (!evergreen && season_leaves < 0.02 + 0.93 * fract(COLOR.g * 7.0 + luck * 5.0)) {
		VERTEX = vec3(0.0, 3.0, 0.0);
	}
}
