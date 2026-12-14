shader_type spatial;
render_mode specular_disabled;

// Linear masks packed into one mipmapped tile: broken contours, facets, grit.
uniform sampler2D loam : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_disable, filter_linear;
uniform float span;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * ground;
	vec3 grove = texture(loam, ground / 54.0).rgb - 0.5;
	vec3 patch = texture(loam, turned / 15.0).rgb - 0.5;
	vec3 tuft = texture(loam, ground / 4.7).rgb - 0.5;
	vec3 grit = texture(loam, turned / 2.3).rgb - 0.5;
	float shade = COLOR.r;
	float rock = COLOR.g;
	float contact = min(1.0, texture(wear, ground / span + 0.5).r / 64.0);

	// Wear breaks up the grass at a threshold. Damp moss favours sheltered ground.
	float fringe = tuft.r * 0.28 + tuft.g * 0.14 + grit.r * 0.12;
	float cover = grove.r * 0.30 + patch.r * 0.53 + fringe + 0.155;
	cover += shade * 0.17 - rock * 0.42 - contact * 0.64;
	float turf = smoothstep(-0.095, 0.095, cover);
	float damp = shade * 0.6 + grove.g * 0.32 - patch.r * 0.32 + tuft.r * 0.48;
	float moss = smoothstep(-0.08, 0.24, damp);
	vec3 soil = mix(vec3(0.076, 0.050, 0.035), vec3(0.135, 0.096, 0.059), 0.5 + tuft.r * 0.41 + patch.g * 0.32);
	vec3 grass = mix(vec3(0.043, 0.078, 0.045), vec3(0.098, 0.131, 0.051), smoothstep(-0.2, 0.25, grove.r * 0.6 + patch.r * 0.63 + tuft.r * 0.29));
	vec3 mat = mix(soil, mix(grass, vec3(0.046, 0.084, 0.039), moss), turf);

	float detail = patch.g * 0.07 + tuft.g * 0.13 + tuft.b * 0.44 + grit.g * 0.15 + grit.b * 0.65;
	mat *= 1.0 + detail - shade * 0.20 - rock * 0.17;
	ALBEDO = mat * (1.0 - 0.43 * contact * contact);
	// Soften the lighting seam where a short earth bank meets the ground.
	vec3 face = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = normalize(mix(face, NORMAL, COLOR.b * 0.62));
	ROUGHNESS = 1.0;
}
