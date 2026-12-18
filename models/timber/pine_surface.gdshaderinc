// UV2.y: negative for coals, zero for plain props, 1 + half width for wood,
// 2 for laid cord and 3 for forged iron. Distances are in metres.
// Smooth tool marks, stretched lengthwise along the grain.
float fibre(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 n = fract((dot(cell, vec2(0.1031,0.11369)) + vec4(0.0,0.1031,0.11369,0.21679)));
	n *= n + 33.33;
	n = fract(n * (n + n));
	return mix(mix(n.x,n.y,f.x), mix(n.z,n.w,f.x), f.y) - 0.5;
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float footprint = max(fwidth(UV.x), fwidth(UV.y));
	float fine = 1.0 - smoothstep(0.002, 0.015, footprint);
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
	if (UV2.y > 2.5) {
		tint = mix(vec3(0.038,0.036,0.033), vec3(0.10,0.094,0.084), smoothstep(0.06,0.12,tint.r));
		METALLIC = 0.38;
		ROUGHNESS = 0.73;
	} else if (UV2.y > 1.8) {
		// Three plies around a rounded core. Filter across and along the lay.
		float phase = UV.x * 39.0 + UV.y * 3.0 + UV2.x;
		float twist = 1.0 - smoothstep(0.18,0.65,fwidth(phase));
		float ridge = abs(sin(3.141593 * phase));
		tint *= 0.73 + twist * (0.65 * ridge - 0.42 + 0.08 * sin(phase * 25.133));
		tint *= 0.74 + 0.26 * cos(6.283185 * UV.y);
	} else if (UV2.y > 0.5) {
		float seed = UV2.x + dot(NODE_POSITION_WORLD, vec3(0.731,0.379,0.537));
		float x = UV.x;
		float y = UV.y + seed;
		float tone = sin(seed * 11.31);
		tint *= vec3(1.0 + 0.07*tone, 1.0, 1.0 - 0.09*tone);
		tint *= 0.94 + 0.11*sin(4.7*seed) + 0.19*fibre(vec2(24.0*x,2.7*y));
		float grain_detail = 1.0 - smoothstep(0.009,0.048,footprint);
		vec2 knot = vec2(x + sin(seed*9.0)*0.092, (fract(y*0.52)-0.5)*1.22);
		float d = length(knot);
		float bend = exp(-d*28.0) * smoothstep(-0.75,0.4,sin(seed*8.6));
		float wave = sin(6.0*y + sin(15.0*x))*0.005 + fibre(vec2(19.0*x,12.0*y))*0.006;
		float u = x + wave + 0.74*knot.x*bend + seed*0.16;
		float grain = sin(213.0*u + 2.4*sin(53.0*u) + sin(y*2.7));
		float split = abs(knot.x - 0.004*sin(64.0*knot.y) - 0.002*sin(153.0*knot.y));
		float check = (1.0-smoothstep(0.0007,0.0034,split)) * (1.0-smoothstep(0.02,0.20,abs(knot.y)));
		float edge = UV2.y - 1.0 - abs(x) + wave;
		float chip = step(1.001, UV2.y) * (1.0 - smoothstep(0.002,0.019,edge));
		tint *= 1.0 + grain_detail * (0.073*grain - 0.38*chip - 0.56*bend);
		tint *= 1.0 + fine * (0.23*fibre(vec2(u*225.0,y*7.0)) + 0.29*sin(d*395.0)*bend - 0.49*check*smoothstep(0.0,0.12,bend));
	}
	ALBEDO = tint;
	EMISSION = tint * max(-UV2.y, 0.0);
}
