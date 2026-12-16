shader_type spatial;
render_mode cull_disabled;

// A pointed standard hung from a crossbar. The top seam stays pinned.
void vertex() {
	float fold = sin(17.0 * UV.x + UV.y * 1.8);
	float wave = sin(TIME * 1.8 - UV.y * 5.2 + MODEL_MATRIX[3].x);
	VERTEX.z += UV.y * (0.12 + fold * 0.045 + wave * 0.06);
	VERTEX.y += smoothstep(0.7, 1.0, UV.y) * abs(UV.x - 0.5) * 0.75;
	NORMAL.x += -0.5 * cos(17.0 * UV.x + UV.y * 1.8) * UV.y;
}

void fragment() {
	vec2 p = abs(UV - vec2(0.5, 0.43));
	float gem = p.x + 1.3 * p.y;
	float mark = max(1.0 - smoothstep(0.016, 0.035, abs(gem - 0.22)),
			1.0 - smoothstep(0.08, 0.10, gem));
	float border = max(1.0 - smoothstep(0.01, 0.025, abs(p.x - 0.43)), step(0.956, UV.y));
	ALBEDO = mix(vec3(0.081, 0.008, 0.029), vec3(0.67, 0.37, 0.09), max(mark, border));
	ROUGHNESS = 0.91;
}
