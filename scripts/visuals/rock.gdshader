shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 苔石材质：世界空间三平面采样 rock_moss 贴图，按顶点色亮度校正明度，
// 保留低模体块的岩石 / 苔藓色调。用于崖壁、石滩、潭边、路边岩与铜矿露头。
// v0.1.10：增加解析噪声凹凸法线、苔藓斑块与近水湿岩压暗，让圆润石块更有起伏与层次。
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_strength = 0.84;
uniform float tile_scale = 4.5;
uniform float bump_strength = 0.30;
uniform float wet_level = 3.15;
uniform float wet_strength = 0.20;

varying vec3 v_wpos;
varying vec3 v_wnormal;

vec2 mirror_uv(vec2 uv) {
	return abs(fract(uv * 0.5) * 2.0 - 1.0);
}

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

float micro_height(vec3 p) {
	return noise2(p.xz * 3.2 + p.y * 1.7) * 0.55 + noise2(p.zy * 6.3 + p.x * 2.4) * 0.30 + noise2(p.xy * 8.1 + 5.7) * 0.15;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(normalize(v_wnormal));
	n = max(n, vec3(0.001));
	vec3 p = v_wpos / tile_scale;
	vec3 tx = texture(rock_tex, mirror_uv(p.zy)).rgb;
	vec3 ty = texture(rock_tex, mirror_uv(p.xz)).rgb;
	vec3 tz = texture(rock_tex, mirror_uv(p.xy)).rgb;
	vec3 texc = (tx * n.x + ty * n.y + tz * n.z) / (n.x + n.y + n.z);

	vec3 base = COLOR.rgb;
	float bl = max(dot(base, vec3(0.299, 0.587, 0.114)), 0.035);
	float tl = max(dot(texc, vec3(0.299, 0.587, 0.114)), 0.035);
	vec3 tinted = texc * clamp(bl / tl, 0.55, 1.9) * 1.06;
	vec3 col = mix(base, tinted, tex_strength);

	// 低频色差 + 朝上表面的苔藓斑块（与顶点色苔盖叠加）
	float v = 0.94 + 0.10 * sin(v_wpos.x * 0.63 + v_wpos.z * 0.41 + v_wpos.y * 0.27);
	col *= v;
	float moss_n = noise2(v_wpos.xz * 0.9 + v_wpos.y * 0.6) * 0.6 + noise2(v_wpos.xz * 2.7 + 3.1) * 0.4;
	float up = clamp(normalize(v_wnormal).y, 0.0, 1.0);
	float moss = smoothstep(0.52, 0.82, moss_n + up * 0.20) * smoothstep(0.30, 0.75, up) * 0.34;
	col = mix(col, col * vec3(0.56, 0.92, 0.40), moss);

	// 近水湿岩：水线以下压暗、略偏冷，让石头与水面衔接自然
	float wet = 1.0 - smoothstep(wet_level - 0.05, wet_level + 0.55, v_wpos.y);
	col *= mix(1.0, 1.0 - wet_strength, wet);
	col = mix(col, col * vec3(0.92, 0.98, 1.03), wet * 0.6);

	// 微凹凸：解析噪声梯度扰动法线
	vec3 wn = normalize(v_wnormal);
	float e = 0.10;
	float h0 = micro_height(v_wpos);
	float hx = micro_height(v_wpos + vec3(e, 0.0, 0.0));
	float hy = micro_height(v_wpos + vec3(0.0, e, 0.0));
	float hz = micro_height(v_wpos + vec3(0.0, 0.0, e));
	vec3 bump = vec3(h0 - hx, h0 - hy, h0 - hz) * (bump_strength / e);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + bump), 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = 0.94 - wet * 0.18;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
