shader_type sky;
render_mode disable_fog;

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud_base : source_color;
uniform vec3 cloud_rim : source_color;
uniform vec3 solar;
uniform vec3 lunar;
uniform vec3 moon_tint : source_color;
uniform float night;

// Stereographic projection keeps stars continuous at the pole and the azimuth seam.
float stars(vec3 ray) {
	vec2 uv = ray.xz * (185.0 / (1.0 + ray.y));
	vec3 s = fract(floor(uv).xyx * vec3(0.1031, 0.1030, 0.0973));
	s += dot(s, s.yzx + 33.33);
	s = fract((s.xxy + s.yzz) * s.zyx);
	vec2 d = fract(uv) - (0.25 + 0.5 * s.xy);
	return smoothstep(0.965, 1.0, s.z) * exp2(-95.0 * dot(d, d));
}

void sky() {
	float h = max(0.0, EYEDIR.y);
	float sky_mix = exp2(-6.2 * h);
	vec3 sky_color = mix(zenith, horizon, sky_mix);
	if (AT_CUBEMAP_PASS) {
		sky_color *= mix(0.12, 0.8, smoothstep(-0.15, 0.1, EYEDIR.y));
	} else if (EYEDIR.y > 0.0) {
		float sun_d = distance(EYEDIR, solar);
		float moon_d = distance(EYEDIR, lunar);
		vec3 daylight = cloud_rim * (1.0 - night);
		vec3 moonlight = moon_tint * night;
		vec3 aureole = daylight * (0.7 * exp2(-5.4 * sun_d) + 1.35 * exp2(-27.0 * sun_d))
				+ moonlight * (0.13 * exp2(-7.0 * moon_d) + 0.22 * exp2(-22.0 * moon_d));
		sky_color += aureole;
		vec3 disc = vec3(4.0, 3.2, 1.85) * (1.0 - smoothstep(0.0, 0.5, night)) * (1.0 - smoothstep(0.028, 0.031, sun_d));
		if (night > 0.0) {
			sky_color += vec3(0.7, 0.8, 1.0) * stars(EYEDIR) * night * smoothstep(0.1, 0.4, h);
			float maria = textureLod(weather, (EYEDIR.xy - lunar.xy) * 4.5, 0.0).r;
			disc += moon_tint * smoothstep(0.5, 1.0, night) * (0.60 + 0.9 * maria) * (1.0 - smoothstep(0.046, 0.049, moon_d));
		}

		// Project two decks onto a curved dome. Integer wind cycles loop with shader TIME.
		vec2 p = EYEDIR.xz * (0.405 / (0.30 + h * 1.22));
		vec2 wind = vec2(3.0, 1.0) * (TIME / 3600.0);
		float cirrus = texture(weather, p * vec2(1.5, 2.8) + wind * 2.0).r;
		sky_color = mix(sky_color, cloud_rim, 0.075 * smoothstep(0.41, 0.82, cirrus));
		vec2 uv = p + wind + vec2(0.23, 0.71);
		float mass = texture(weather, uv).r;
		float detail = texture(weather, uv * 3.4 - wind * 0.4).r;
		float body = mass * 0.83 + detail * 0.17;
		float cover = smoothstep(0.49, 0.59, body);
		vec3 light_dir = mix(solar, lunar, night);
		vec2 toward = (light_dir.xz - EYEDIR.xz * light_dir.y) * 0.033;
		float edge = texture(weather, uv + toward).r;
		float distant = texture(weather, uv + toward * 2.7).r;
		float relief = clamp(0.41 + 1.25 * (mass - edge) - 1.35 * (distant - 0.52) - 1.25 * (body - 0.55) + 0.35 * (detail - 0.5), 0.0, 1.0);
		float rim = 1.0 - smoothstep(0.47, 0.59, body);
		vec3 cloud = mix(cloud_base, cloud_rim, relief * 0.88 + rim * 0.12);
		cloud += aureole * (0.21 + rim * 1.28);
		float fade = smoothstep(0.055, 0.27, h);
		sky_color = mix(sky_color, cloud, cover * fade);
		sky_color += disc * (1.0 - smoothstep(0.44, 0.72, body) * 0.9);
	}
	COLOR = sky_color;
}
