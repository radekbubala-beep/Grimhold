shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D wear : repeat_disable, filter_linear;
uniform float span;

varying float tint;

void vertex() {
	tint = INSTANCE_CUSTOM.r;
	// All vertices read the same footprint, including tips outside a wall.
	vec2 root = MODEL_MATRIX[3].xz;
	float distance_to_eye = distance(root, CAMERA_POSITION_WORLD.xz);
	VERTEX *= 1.0 - smoothstep(62.0, 80.0, distance_to_eye);
	if (textureLod(wear, root / span + 0.5, 0.0).r > 7.0) {
		VERTEX = vec3(0.0);
	} else if (UV.x > 0.0) {
		float wave = dot(root, vec2(0.72, 0.31));
		float breeze = sin(wave - TIME * 1.65) + 0.38 * sin(wave * 2.3 - TIME * 2.9);
		vec3 drift = vec3(0.024, 0.0, 0.011) * breeze * UV.x;
		// Inverse yaw, leaving taller instances slightly more flexible.
		VERTEX += transpose(mat3(MODEL_MATRIX)) * drift;
	}
}

void fragment() {
	// Both sides of the thin leaves use the same upward-biased lighting.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 1.0;
}
