shader_type spatial;
render_mode cull_disabled;

// 地形：保留青绿山水顶点色与顶点 AO，叠加 4 张 AI 地表贴图（草甸 / 林下 / 沙地 / 苔石）。
// v0.1.10：splat 权重 5 点柔化 + 边界噪声抖动（消除大片纯色与硬边）；地表贴图双尺度混合
// 消除大块重复（草甸不再出现巨大的三叶草叶片）；噪声梯度生成微凹凸法线；土路边缘混入
// 暖色落叶 / 碎土过渡与细碎斑点。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D splat_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D path_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_strength = 0.86;
uniform float mottle_strength = 0.14;
uniform float wash_strength = 0.06;
uniform float bump_strength = 0.20;
uniform float edge_noise = 0.20;
uniform vec2 pond_center = vec2(-145.0, 62.0);
uniform float wetness_strength = 0.55;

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

// 非无缝贴图镜像平铺：正反拼接避免接缝（输入周期为 2）
vec2 mirror_uv(vec2 uv) {
	return abs(fract(uv * 0.5) * 2.0 - 1.0);
}

// 微地形高度探针：世界空间解析噪声，用于求梯度得到凹凸法线（不额外采样贴图）
float micro_height(vec2 p) {
	return noise2(p * 2.6) * 0.52 + noise2(p * 5.6 + vec2(7.3, 1.9)) * 0.30 + noise2(p * 11.5 + vec2(2.1, 6.4)) * 0.18;
}

void fragment() {
	vec2 wp = world_pos.xz;
	vec2 wuv = (wp + vec2(256.0)) / 512.0;

	// 5 点柔化 splat 权重，消除 1m/px 烘焙带来的区域硬边
	vec2 spx = vec2(1.0 / 512.0);
	vec4 w = texture(splat_tex, wuv).rgba * 0.44
		+ texture(splat_tex, wuv + vec2(spx.x, 0.0)).rgba * 0.14
		+ texture(splat_tex, wuv - vec2(spx.x, 0.0)).rgba * 0.14
		+ texture(splat_tex, wuv + vec2(0.0, spx.y)).rgba * 0.14
		+ texture(splat_tex, wuv - vec2(0.0, spx.y)).rgba * 0.14;
	// 边界噪声抖动：让区域交界处呈自然斑驳过渡
	float en = fbm(wp * 0.17 + vec2(4.1, 2.7)) - 0.5;
	float en2 = fbm(wp * 0.55 + vec2(-1.3, 8.2)) - 0.5;
	float dith = en * edge_noise * 2.0;
	float dith2 = en2 * edge_noise * 1.2;
	float wf = max(w.r * (1.0 + dith), 0.0);
	float wm = max(w.g * (1.0 - dith), 0.0);
	float wb = max(w.b * (1.0 + dith2), 0.0);
	float wr = max(w.a * (1.0 - dith2), 0.0);
	// 坡度越陡越偏苔石
	vec3 wn_base = normalize(world_normal);
	float slope = 1.0 - clamp(wn_base.y, 0.0, 1.0);
	float rock_slope = smoothstep(0.16, 0.46, slope);
	wr += rock_slope * 0.9 * (0.35 + 0.65 * clamp(wf + wm + wb + wr, 0.0, 1.0));
	float wsum = max(wf + wm + wb + wr, 0.001);
	wf /= wsum;
	wm /= wsum;
	wb /= wsum;
	wr /= wsum;

	// 双尺度贴图混合：大尺度打底 + 小尺度细节，避免单一重复的大叶片 / 大片纯色
	vec3 t_grass = texture(grass_tex, mirror_uv(wp / 8.4 + vec2(0.13, 0.29))).rgb * 0.58
		+ texture(grass_tex, mirror_uv(wp / 3.1 + vec2(0.51, 0.07))).rgb * 0.30
		+ texture(grass_tex, mirror_uv(wp / 1.35 + vec2(0.23, 0.63))).rgb * 0.12;
	vec3 t_forest = texture(forest_tex, mirror_uv(wp / 9.2 + vec2(0.21, 0.43))).rgb * 0.60
		+ texture(forest_tex, mirror_uv(wp / 3.9 + vec2(0.67, 0.19))).rgb * 0.28
		+ texture(forest_tex, mirror_uv(wp / 1.6 + vec2(0.37, 0.81))).rgb * 0.12;
	vec3 t_sand = texture(sand_tex, mirror_uv(wp / 8.8 + vec2(0.33, 0.17))).rgb * 0.60
		+ texture(sand_tex, mirror_uv(wp / 3.4 + vec2(0.73, 0.41))).rgb * 0.28
		+ texture(sand_tex, mirror_uv(wp / 1.5 + vec2(0.11, 0.57))).rgb * 0.12;
	vec3 t_rock = texture(rock_tex, mirror_uv(wp / 6.8 + vec2(0.17, 0.61))).rgb * 0.62
		+ texture(rock_tex, mirror_uv(wp / 2.8 + vec2(0.49, 0.23))).rgb * 0.28
		+ texture(rock_tex, mirror_uv(wp / 1.3 + vec2(0.71, 0.33))).rgb * 0.10;

	// 地表贴图色板校正：
	// - 沙滩压暖偏灰绿（青丘原石滩是浅赭灰沙，不再是一大片发白的亮黄沙）
	// - 草甸 / 林下略压黄、保留青绿色相
	t_sand = mix(t_sand, t_sand * vec3(0.58, 0.70, 0.60), 0.90);
	t_grass = t_grass * vec3(0.84, 0.95, 0.88);
	t_forest = t_forest * vec3(0.90, 0.95, 0.86);
	vec3 texc = t_grass * wm + t_forest * wf + t_sand * wb + t_rock * wr;
	// 用顶点色亮度校正贴图明度，保留五地标色板区分（草甸黄绿 / 林下深绿 / 石滩沙黄 / 山体青蓝）
	vec3 base = COLOR.rgb;
	float bl = max(dot(base, vec3(0.299, 0.587, 0.114)), 0.045);
	float tl = max(dot(texc, vec3(0.299, 0.587, 0.114)), 0.045);
	vec3 tex_tinted = texc * clamp(bl / tl, 0.5, 1.85) * 0.86;
	vec3 col = mix(base, tex_tinted, detail_strength);

	// 招摇林土路：ground_forest 贴图（双尺度），压暖偏湿的踩实泥土；边缘混入落叶 / 碎土
	float pw_raw = texture(path_tex, wuv).r;
	float pw = smoothstep(0.20, 0.76, pw_raw + (fbm(wp * 0.85 + vec2(3.1, 7.7)) - 0.5) * 0.30);
	if (pw > 0.001) {
		vec3 dirt_a = texture(forest_tex, mirror_uv(wp / 5.2 + vec2(0.52, 0.13))).rgb;
		vec3 dirt_b = texture(forest_tex, mirror_uv(wp / 2.05 + vec2(0.11, 0.47))).rgb;
		vec3 dirt = mix(dirt_a, dirt_b, 0.36);
		dirt *= vec3(1.20, 1.00, 0.74) * 1.22;
		// 中心踩踏更暗更实，边缘带碎叶过渡
		float center = 1.0 - smoothstep(0.40, 1.0, pw);
		dirt *= mix(1.0, 0.80, center * 0.62);
		// 路缘斑驳：暖色落叶斑点 + 碎土颗粒
		float edge = smoothstep(0.05, 0.34, pw) * (1.0 - smoothstep(0.40, 0.80, pw));
		float fleck = smoothstep(0.50, 0.76, fbm(wp * 2.9 + vec2(1.7, 5.3)));
		fleck *= smoothstep(0.35, 0.72, noise2(wp * 7.5 + vec2(3.1, 1.4)));
		vec3 leaf_col = vec3(0.52, 0.35, 0.13) * (0.78 + 0.44 * fleck);
		dirt = mix(dirt, leaf_col, clamp(edge * (0.28 + 0.55 * fleck), 0.0, 0.75));
		// 路面零散小石粒
		float pebble = smoothstep(0.78, 0.86, noise2(wp * 5.8 + vec2(9.1, 2.2)) + 0.18 * pw);
		dirt = mix(dirt, vec3(0.42, 0.41, 0.37), pebble * 0.55 * center);
		col = mix(col, dirt, pw * 0.93);
	}

	// 低频明暗 / 色温变化与很轻的水墨斑驳
	float n1 = fbm(wp * 0.034 + vec2(world_pos.y * 0.035, 0.0));
	float n2 = fbm(wp * 0.092 + vec2(5.3, -2.1));
	float n3 = fbm(wp * 0.31 + vec2(1.1, 6.6));
	vec3 cool = col * vec3(0.93, 1.00, 0.96);
	vec3 warm = col * vec3(1.10, 1.05, 0.84);
	col = mix(cool, warm, smoothstep(0.34, 0.70, n1 * 0.7 + n3 * 0.3));
	col *= mix(1.0 - mottle_strength, 1.0 + mottle_strength, smoothstep(0.25, 0.78, n2));
	// 细碎草色 / 土色颗粒（压低大片纯色感）
	col *= mix(0.93, 1.07, smoothstep(0.28, 0.74, n3));
	float wash = smoothstep(0.55, 0.84, fbm(wp * 0.054 + vec2(11.0, 3.0)));
	col *= mix(1.0, 0.88, wash * wash_strength * 2.0);

	// 微凹凸：解析噪声梯度扰动世界法线，给地表一点颗粒与起伏的受光层次
	float e = 0.075;
	float h0 = micro_height(wp);
	float hx = micro_height(wp + vec2(e, 0.0));
	float hz = micro_height(wp + vec2(0.0, e));
	vec3 bump = vec3(h0 - hx, 0.0, h0 - hz) * (bump_strength / e);
	vec3 wn = normalize(wn_base + bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// 细颗粒纸纹（轻）
	float paper = texture(paper_tex, wp * 0.075).r;
	float paper2 = texture(paper_tex, wp * 0.24 + vec2(0.3, 0.7)).r;
	col *= mix(0.96, 1.04, paper) * mix(0.985, 1.015, paper2);

	// 湿感：土路（踩实泥土）与近水低地降低粗糙度并加一点镜面，让地面不再干巴巴一片哑光
	float pond_d = distance(wp, pond_center);
	float near_pond = 1.0 - smoothstep(48.0, 92.0, pond_d);
	float shore_wet = 1.0 - smoothstep(3.15, 4.60, world_pos.y);
	float wet = clamp(pw * 0.50 + near_pond * 0.30 + shore_wet * 0.42, 0.0, 0.90) * wetness_strength * 1.6;
	wet = clamp(wet, 0.0, 0.85);
	// 湿处颜色略深、略偏冷
	col *= mix(1.0, 0.86, wet);

	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.46, wet);
	SPECULAR = mix(0.0, 0.28, wet);
	METALLIC = 0.0;
	AO = clamp(v_ao, 0.45, 1.08);
	AO_LIGHT_AFFECT = 0.55;
}
