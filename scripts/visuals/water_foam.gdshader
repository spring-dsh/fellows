shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// 落水白沫：环形扩散的水花 + 噪声，边缘淡出。
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);
uniform vec3 mist_color : source_color = vec3(0.72, 0.88, 0.90);
uniform float density : hint_range(0.0, 1.0) = 0.82;
uniform float half_x = 5.5;
uniform float half_z = 4.5;

varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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
	for (int i = 0; i < 3; i++) {
		v += amp * noise2(p);
		p = p * 2.13 + vec2(5.1, 8.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos.xz;
	vec2 rp = p / vec2(half_x, half_z);
	float r = length(rp);
	float t = TIME;
	float n = fbm(p * 0.55 + vec2(t * 0.35, -t * 0.26));
	float n2 = fbm(p * 1.45 - vec2(t * 0.55, t * 0.42) + 3.7);
	float rings = 0.5 + 0.5 * sin(r * 15.0 - t * 3.2 + n * 2.4);
	float foam = smoothstep(0.30, 0.78, n * 0.55 + n2 * 0.30 + rings * 0.22);
	float near_center = 1.0 - smoothstep(0.28, 0.52, r);
	float edge = 1.0 - smoothstep(0.55, 1.0, r);
	float a = clamp(foam * edge + near_center * 0.30, 0.0, 1.0);
	vec3 col = mix(mist_color, foam_color, clamp(foam * 0.8 + near_center * 0.4, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(a * density, 0.0, 1.0);
}
