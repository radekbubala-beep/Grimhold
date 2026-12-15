shader_type spatial;

// Each plank carries its own grain coordinates in metres, independent of its rotation.
// UV2.x offsets the grain. UV2.y marks wood so pegs, bindings and fittings stay plain.
void fragment() {
	vec3 tint = COLOR.rgb;
	float detail = 1.0 - smoothstep(0.005, 0.025, fwidth(UV.x));
	if (UV2.y > 0.5) {
		float seed = UV2.x;
		float y = UV.y + seed;
		float x = UV.x + seed * 0.4;
		float u = x + sin(3.0*y + sin(7.0*x))*0.009 + sin(8.0*y + seed)*0.004;
		vec2 knot = vec2(UV.x + sin(seed*9.0)*0.071, (fract(y*0.29) - 0.5)*1.23);
		float d = length(knot);
		u += 0.023*exp(-d*20.0)*sin(60.0*d);
		float grain = sin(130.0*u + 4.0*sin(48.0*u) + sin(1.7*y)) + 0.35*sin(220.0*u);
		float rings = sin(d*320.0)*exp(-d*42.0);
		float stain = smoothstep(0.7, 1.3, grain)*0.16 + 0.06*grain + 0.37*rings;
		stain += 0.30*(1.0 - smoothstep(0.004, 0.016, d));
		tint *= 1.0 + detail*(0.09*sin(46.0*u) - stain);
	}
	ALBEDO = tint;
	// Negative UV2.y marks incandescent coals in the smithy.
	EMISSION = tint * max(-UV2.y, 0.0);
	ROUGHNESS = 0.82;
	SPECULAR = 0.21;
}
