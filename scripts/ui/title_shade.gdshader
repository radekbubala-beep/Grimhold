shader_type canvas_item;
render_mode unshaded;

// Leave the courtyard clear, with a deeper graphite wash under the type.
void fragment() {
	vec2 p = UV - vec2(0.61, 0.44);
	float edge = smoothstep(0.24, 0.74, length(p * vec2(1.0, 1.12)));
	float veil = 1.0 - smoothstep(0.08, 0.48, UV.x);
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.005838)))) - 0.5;
	vec3 tint = mix(vec3(0.024, 0.032, 0.046), vec3(0.05, 0.064, 0.08), 1.0 - edge);
	COLOR = vec4(tint + grain * 0.014, 1.0 - (1.0 - 0.86 * veil) * (1.0 - 0.67 * edge));
}
