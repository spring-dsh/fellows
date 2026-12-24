shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// 飞瀑水帘：竖直流动的成缕水束与水花（沿本地 Y 向下滚动，无需贴图）。
uniform vec3 water_color : source_color = vec3(0.62, 0.80, 0.84);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 0.99);
uniform float flow_speed = 1.15;
uniform float density : hint_range(0.0, 1.0) = 0.92;
uniform float center_z = 62.0;
uniform float ribbon_half_width = 3.0;
uniform float curve_sign = 1.0;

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
		p = p * 2.1 + vec2(7.3, 2.1);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float t = TIME * flow_speed;
	float u = (local_pos.z - center_z) / max(ribbon_half_width, 0.05);
	// 左右边缘淡出，避免生硬矩形边
	float edge = 1.0 - smoothstep(0.64, 1.0, abs(u));
	// 竖向快速流动的成缕水束
	float fall = fbm(vec2(u * 4.2, local_pos.y * 0.34 + t));
	float mid = fbm(vec2(u * 7.5 + 1.3, local_pos.y * 0.62 + t * 1.35));
	float fine = fbm(vec2(u * 12.0 + 2.3, local_pos.y * 1.05 + t * 1.9));
	float threads = 0.5 + 0.5 * sin(u * 19.0 + fall * 4.5 + local_pos.y * 0.28 + t * 0.6);
	// 更细密的水束：细丝交织 + 较慢的纵向流纹，避免一整片白瀑
	float fine_threads = 0.5 + 0.5 * sin(u * 38.0 + fine * 9.0 + local_pos.y * 0.72 + t * 1.15);
	float strands = 0.5 + 0.5 * sin(u * 64.0 - local_pos.y * 0.50 + mid * 7.0 + t * 1.7);
	float foam = smoothstep(0.34, 0.78, fall * 0.34 + mid * 0.20 + fine * 0.24 + threads * 0.16 + fine_threads * 0.10 + strands * 0.06);
	// 越往下水花越白越实
	float bottom = 1.0 - smoothstep(2.6, 5.6, local_pos.y);
	foam = clamp(foam + bottom * 0.40, 0.0, 1.0);
	// 顶部入水口略亮
	float top_glow = smoothstep(8.5, 11.0, local_pos.y) * 0.10;
	vec3 col = mix(water_color, foam_color, clamp(0.16 + foam * 0.72 + top_glow + fine_threads * 0.10, 0.0, 1.0));
	ALBEDO = col;
	EMISSION = col * 0.24;
	// 边缘透出水雾，中间水束明暗交替
	ALPHA = clamp(edge * (0.20 + 0.60 * foam + bottom * 0.26) * density, 0.0, 1.0);
}
