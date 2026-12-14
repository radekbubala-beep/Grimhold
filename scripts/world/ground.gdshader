shader_type spatial;
render_mode specular_disabled;

// Linear packed masks: broken edges, flat facets, grit and small flakes.
uniform sampler2D loam : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 broad = texture(loam, ground / 71.0).rgb - 0.5;
	vec3 patch = texture(loam, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * ground / 19.0).rgb - 0.5;
	vec3 grain = texture(loam, ground / 8.3).rgb - 0.5;
	// Vertex red marks tree shade, green marks mineral deposits.
	float shade = COLOR.r;
	float stone = COLOR.g;
	float edge = patch.r * 0.56 + grain.r * 0.23 + grain.g * 0.21;
	float turf = smoothstep(-0.17, 0.18, broad.r + edge + 0.14 - stone * 0.6);
	float moss = smoothstep(0.10, 0.39, shade * 0.67 - stone * 0.28
			+ grain.r * 0.61 - patch.r * 0.34 + patch.g * 0.21);
	vec3 soil = mix(vec3(0.062, 0.038, 0.029), vec3(0.133, 0.086, 0.054), 0.5 + patch.r);
	vec3 grass = mix(vec3(0.042, 0.061, 0.043), vec3(0.098, 0.115, 0.052), 0.5 + broad.g);
	vec3 color = mix(soil, grass, turf);
	color = mix(color, vec3(0.061, 0.100, 0.036), moss);
	color *= 1.0 + broad.g * 0.26 + patch.g * 0.30 + grain.g * 0.33 - shade * 0.31 - stone * 0.22;
	ALBEDO = color * (1.0 + grain.b * 1.03 + patch.b * 0.42);
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	ROUGHNESS = 1.0;
}
