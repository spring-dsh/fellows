shader_type sky;

// 清晨青蓝渐变天空 + 少量柔和卷云 + 暖色日晕（无贴图，纯程序化）。
uniform vec3 top_color : source_color = vec3(0.16, 0.38, 0.56);
uniform vec3 mid_color : source_color = vec3(0.42, 0.63, 0.74);
uniform vec3 horizon_color : source_color = vec3(0.82, 0.86, 0.83);
uniform vec3 warm_color : source_color = vec3(1.0, 0.78, 0.56);
uniform vec3 cloud_color : source_color = vec3(0.97, 0.95, 0.90);
uniform vec3 cloud_shadow : source_color = vec3(0.72, 0.78, 0.82);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_speed = 0.012;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.28, h));
	col = mix(col, top_color, smoothstep(0.22, 0.85, h));

	// 清晨日晕：太阳方向低空暖色
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sd = max(dot(dir, sun_dir), 0.0);
	col = mix(col, warm_color, pow(sd, 5.0) * 0.38 * (1.0 - h * 0.5));
	col += warm_color * pow(sd, 220.0) * 0.9;

	// 少量云：向地平线压扁的卷云带
	if (dir.y > -0.02) {
		vec2 p = dir.xz / max(dir.y + 0.16, 0.05);
		p = p * 0.55 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);
		float n = fbm(p * 1.15);
		float detail = fbm(p * 3.1 + 4.7);
		float cloud = n * 0.72 + detail * 0.28;
		float cover = smoothstep(cloud_coverage, cloud_coverage + 0.20, cloud);
		float horizon_fade = smoothstep(0.015, 0.16, dir.y) * (1.0 - smoothstep(0.65, 0.95, dir.y));
		float shade = smoothstep(0.35, 0.85, detail);
		vec3 ccol = mix(cloud_shadow, cloud_color, shade * 0.65 + 0.35);
		ccol = mix(ccol, warm_color, pow(sd, 2.0) * 0.25);
		col = mix(col, ccol, clamp(cover * horizon_fade * 0.78, 0.0, 1.0));
	}

	// 地平线以下轻微地面雾色
	if (dir.y < 0.0) {
		col = mix(horizon_color * 0.86, horizon_color * 0.55, clamp(-dir.y * 2.5, 0.0, 1.0));
	}
	COLOR = col;
}
