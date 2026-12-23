shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 青绿山水地形：顶点色（alpha=顶点 AO）+ 世界空间多尺度噪声水墨斑驳 + 纸纹颗粒。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.034;
uniform float mottle_strength = 0.25;
uniform float wash_strength = 0.19;

varying vec3 world_pos;
varying float v_ao;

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
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p = p * 2.03 + vec2(13.7, 7.9);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_ao = COLOR.a;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float n1 = fbm(wp * noise_scale + vec2(world_pos.y * 0.035, 0.0));
	float n2 = fbm(wp * noise_scale * 2.7 + vec2(5.3, -2.1));
	float n3 = fbm(wp * noise_scale * 7.0 + vec2(-1.7, 4.1));
	float m = clamp(n1 * 0.55 + n2 * 0.30 + n3 * 0.15, 0.0, 1.0);

	vec3 base = COLOR.rgb;
	// 水墨设色微差：偏青绿 ↔ 偏黄绿
	vec3 cool = base * vec3(0.93, 1.00, 0.97);
	vec3 warm = base * vec3(1.10, 1.05, 0.84);
	vec3 col = mix(cool, warm, smoothstep(0.36, 0.68, m));
	// 明暗斑驳
	col *= mix(1.0 - mottle_strength, 1.0 + mottle_strength, smoothstep(0.25, 0.78, m));
	// 墨晕暗斑
	float wash = smoothstep(0.55, 0.84, fbm(wp * noise_scale * 1.6 + vec2(11.0, 3.0)));
	col *= mix(1.0, 0.80, wash * wash_strength * 2.2);
	// 大尺度青绿 / 黄绿 / 赭黄设色斑块（千里江山式水色晕染）
	float ochre = smoothstep(0.56, 0.82, fbm(wp * 0.017 + vec2(31.0, 17.0)));
	col = mix(col, col * vec3(1.20, 1.11, 0.70), ochre * 0.30);
	float jade = smoothstep(0.55, 0.82, fbm(wp * 0.021 + vec2(-13.0, 9.0)));
	col = mix(col, col * vec3(0.84, 1.04, 0.98), jade * 0.26);
	// 纸纹颗粒
	float paper = texture(paper_tex, wp * 0.075).r;
	float paper2 = texture(paper_tex, wp * 0.24 + vec2(0.3, 0.7)).r;
	float paper3 = texture(paper_tex, wp * 0.55 + vec2(0.6, 0.1)).r;
	col *= mix(0.92, 1.08, paper) * mix(0.97, 1.03, paper2) * mix(0.975, 1.025, paper3);

	ALBEDO = col;
	ROUGHNESS = 0.98;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	AO = clamp(v_ao, 0.45, 1.08);
	AO_LIGHT_AFFECT = 0.55;
}
