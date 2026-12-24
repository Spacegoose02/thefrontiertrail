shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

// Locks of hair, eyebrows and lashes: grey pictures given a color.

uniform sampler2D locks : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 color : source_color = vec3(0.24, 0.17, 0.12);
// Hair that lies past this plane is under a hat, so it is not drawn.
uniform vec4 hidden = vec4(0.0, 1.0, 0.0, 10.0);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 lock = texture(locks, UV);
	if (dot(at, hidden.xyz) > hidden.w) {
		discard;
	}
	float shine = lock.g;
	ALBEDO = color * mix(0.20, 0.95, shine);
	ALPHA = lock.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(locks, 0));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = mix(0.85, 0.62, shine);
	SPECULAR = 0.25;
	BACKLIGHT = color * 0.12;
}
