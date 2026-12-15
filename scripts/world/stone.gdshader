shader_type spatial;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.96, 0.32, COLOR.a);
	SPECULAR = mix(0.11, 0.65, COLOR.a);
	EMISSION = COLOR.rgb * COLOR.a;
}
