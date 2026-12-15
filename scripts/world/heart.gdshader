shader_type spatial;
render_mode cull_disabled;
uniform float beat;
void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	vec3 tint = COLOR.rgb;
	bool gold = tint.r > tint.b * 1.6 && tint.g > tint.b * 1.65;
	ALBEDO = tint;
	ROUGHNESS = gold ? 0.32 : 0.65;
	METALLIC = gold ? 0.38 : 0.04;
	EMISSION = tint * (UV.x * (0.78 + beat * 0.83) + (gold ? 0.17 : 0.025));
	if (UV.x > 0.0 && tint.b > tint.r * 1.45) {
		ALBEDO *= 0.21;
		float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
		float shine = pow(max(dot(n, normalize(VIEW + vec3(sin(TIME*1.4),0.55,0.0))),0.0),64.0);
		EMISSION += vec3(0.58,0.35,1.0)*(rim*0.48+shine*0.68);
		ROUGHNESS = 0.38;
		SPECULAR = 0.12;
	}
}
