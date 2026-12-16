shader_type fog;

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float density;
uniform vec3 tint : source_color;

void fog() {
	vec2 wind = vec2(3.0, 1.0) * (TIME / 3600.0);
	vec2 p = WORLD_POSITION.xz;
	float bank = textureLod(weather, p / 82.0 + wind, 1.5).r;
	float wisp = textureLod(weather, p / 34.0 + wind * 2.0, 2.0).r;
	float height = bank * 2.4 + wisp * 0.8 - 0.65;
	float veil = 1.0 - smoothstep(0.0, 1.1, WORLD_POSITION.y - height + 0.72);
	DENSITY = density * veil * smoothstep(0.29, 0.76, bank);
	ALBEDO = vec3(0.88, 0.93, 1.0);
	EMISSION = tint * 0.4;
}
