shader_type spatial;
#include "pine_surface.gdshaderinc"

// CUSTOM0 stores one pivot and start time for each rigid component.
instance uniform float assembly = 0.0;

void vertex() {
	vec3 pivot = CUSTOM0.xyz;
	float t = clamp((assembly - CUSTOM0.w) / 0.38, 0.0, 1.0);
	float side = step(0.5, fract(CUSTOM0.w * 11.7 + pivot.x * 2.1 + pivot.z)) * 2.0 - 1.0;
	float approach = 1.0 - smoothstep(0.0, 0.78, t);
	float land = smoothstep(0.0, 0.76, t);
	float bounce = sin(3.141593 * smoothstep(0.76, 1.0, t));
	float angle = side * (0.17 * approach - 0.014 * bounce);
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec3 local = VERTEX - pivot;
	local.xy = turn * local.xy;
	NORMAL.xy = turn * NORMAL.xy;
	vec3 flight = vec3(side * 0.34 * approach, (1.0 - land) * 0.58 + bounce * 0.036,
		(0.16 + sign(pivot.z) * 0.31) * approach);
	VERTEX = pivot + flight + local * smoothstep(0.0, 0.30, t);
}
