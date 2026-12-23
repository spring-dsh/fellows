shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 风格验证版地形：保留青绿山水顶点色与顶点 AO，叠加 4 张 AI 地表贴图
// （草甸 / 林下 / 沙地 / 苔石）按世界空间烘焙权重混合；招摇林土路用 ground_forest
// 贴图单独混入。纸张 / 水墨颗粒仅保留很轻的细节层次，不再主导画面。

uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D splat_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D path_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_strength = 0.86;
uniform float mottle_strength = 0.14;
uniform float wash_strength = 0.08;

varying vec3 world_pos;
varying vec3 world_normal;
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
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_ao = COLOR.a;
}

// 非无缝贴图镜像平铺：正反拼接避免接缝
vec2 mirror_uv(vec2 uv) {
	return abs(fract(uv * 0.5) * 2.0 - 1.0);
}

void fragment() {
	vec2 wp = world_pos.xz;
	vec2 wuv = (wp + vec2(256.0)) / 512.0;

	// 世界空间权重：林下 / 草甸 / 沙地 / 岩地
	vec4 w = texture(splat_tex, wuv);
	float wf = w.r;
	float wm = w.g;
	float wb = w.b;
	float wr = w.a;
	// 坡度越陡越偏苔石
	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	float rock_slope = smoothstep(0.16, 0.46, slope);
	wr += rock_slope * 0.9 * (0.35 + 0.65 * clamp(wf + wm + wb + wr, 0.0, 1.0));
	float wsum = max(wf + wm + wb + wr, 0.001);
	wf /= wsum;
	wm /= wsum;
	wb /= wsum;
	wr /= wsum;

	vec3 t_grass = texture(grass_tex, mirror_uv(wp / 12.0)).rgb;
	vec3 t_forest = texture(forest_tex, mirror_uv(wp / 9.0 + vec2(0.21, 0.43))).rgb;
	vec3 t_sand = texture(sand_tex, mirror_uv(wp / 10.0 + vec2(0.33, 0.17))).rgb;
	vec3 t_rock = texture(rock_tex, mirror_uv(wp / 7.0 + vec2(0.17, 0.61))).rgb;

	vec3 texc = t_grass * wm + t_forest * wf + t_sand * wb + t_rock * wr;
	// 用顶点色亮度校正贴图明度，保留五地标色板区分（草甸黄绿 / 林下深绿 / 石滩沙黄 / 山体青蓝）
	vec3 base = COLOR.rgb;
	float bl = max(dot(base, vec3(0.299, 0.587, 0.114)), 0.045);
	float tl = max(dot(texc, vec3(0.299, 0.587, 0.114)), 0.045);
	vec3 tex_tinted = texc * clamp(bl / tl, 0.5, 1.85) * 0.94;
	vec3 col = mix(base, tex_tinted, detail_strength);

	// 招摇林土路：ground_forest 贴图，压暖偏湿的踩实泥土
	float pw = texture(path_tex, wuv).r;
	pw = smoothstep(0.22, 0.72, pw + (fbm(wp * 0.85 + vec2(3.1, 7.7)) - 0.5) * 0.30);
	if (pw > 0.001) {
		vec3 dirt = texture(forest_tex, mirror_uv(wp / 6.0 + vec2(0.52, 0.13))).rgb;
		dirt *= vec3(1.14, 0.97, 0.74) * 1.45;
		// 中心踩踏更暗更实，边缘带碎叶过渡
		float center = 1.0 - smoothstep(0.55, 1.0, pw);
		dirt *= mix(1.0, 0.86, center * 0.55);
		col = mix(col, dirt, pw * 0.92);
	}

	// 低频明暗 / 色温变化与很轻的水墨斑驳
	float n1 = fbm(wp * 0.034 + vec2(world_pos.y * 0.035, 0.0));
	float n2 = fbm(wp * 0.092 + vec2(5.3, -2.1));
	vec3 cool = col * vec3(0.94, 1.00, 0.97);
	vec3 warm = col * vec3(1.08, 1.04, 0.86);
	col = mix(cool, warm, smoothstep(0.34, 0.70, n1));
	col *= mix(1.0 - mottle_strength, 1.0 + mottle_strength, smoothstep(0.25, 0.78, n2));
	float wash = smoothstep(0.55, 0.84, fbm(wp * 0.054 + vec2(11.0, 3.0)));
	col *= mix(1.0, 0.86, wash * wash_strength * 2.0);

	// 细颗粒纸纹（仅保留 3%–5% 层次）
	float paper = texture(paper_tex, wp * 0.075).r;
	float paper2 = texture(paper_tex, wp * 0.24 + vec2(0.3, 0.7)).r;
	col *= mix(0.955, 1.045, paper) * mix(0.98, 1.02, paper2);

	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	AO = clamp(v_ao, 0.45, 1.08);
	AO_LIGHT_AFFECT = 0.55;
}
