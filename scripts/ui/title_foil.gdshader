shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE * 2.0;
	float top = texture(TEXTURE, UV - texel).a;
	float base = texture(TEXTURE, UV + texel).a;
	float grain = fract(52.982 * fract(dot(floor(UV / TEXTURE_PIXEL_SIZE), vec2(0.06711, 0.005838))));
	float glint = abs(UV.x + 0.2 * UV.y - mod(TIME * 0.46 + 1.0, 5.52) + 0.18);
	COLOR.rgb *= 0.93 + grain * 0.12 + (base - top) * 0.32;
	COLOR.rgb += vec3(0.14, 0.16, 0.18) * (1.0 - smoothstep(0.0, 0.13, glint));
}
