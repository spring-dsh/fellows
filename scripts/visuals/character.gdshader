shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 行者材质（风格验证版）：顶点色 + leather_cloth 贴图局部三平面采样（缝线皮革 / 布料）
// + 布料细噪声 / 编织纹 + 纸纹颗粒 + 轻微掠射暗边 + 暖色轮廓光。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D leather_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float cloth_noise = 0.11;
uniform float leather_strength = 0.45;
uniform float edge_strength = 0.14;
uniform vec3 rim_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float rim_strength = 0.20;

varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 local_normal;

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
		p = p * 2.07 + vec2(9.3, 4.7);
		amp *= 0.5;
	}
	return v;
}

vec2 mirror_uv(vec2 uv) {
	return abs(fract(uv * 0.5) * 2.0 - 1.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 col = COLOR.rgb;
	// 布料 / 皮革的细密纹理与轻微色差
	float n = fbm(local_pos.xz * 9.0 + local_pos.y * 6.5);
	float weave = 0.5 + 0.5 * sin((local_pos.x + local_pos.z) * 120.0 + n * 7.0) * sin(local_pos.y * 105.0 + n * 4.5);
	col *= mix(1.0 - cloth_noise, 1.0 + cloth_noise * 0.65, n);
	col *= 0.95 + 0.085 * weave;

	// leather_cloth 贴图：局部三平面 + 镜像，避免接缝；暖色皮革 / 布料按贴图着色，冷色部分保留亮度细节
	vec3 ln = abs(normalize(local_normal));
	ln = max(ln, vec3(0.001));
	vec3 lp = local_pos * 0.92;
	vec3 tx = texture(leather_tex, mirror_uv(lp.zy)).rgb;
	vec3 ty = texture(leather_tex, mirror_uv(lp.xz)).rgb;
	vec3 tz = texture(leather_tex, mirror_uv(lp.xy)).rgb;
	vec3 tex = (tx * ln.x + ty * ln.y + tz * ln.z) / (ln.x + ln.y + ln.z);
	float lc = max(dot(col, vec3(0.299, 0.587, 0.114)), 0.03);
	float lt = max(dot(tex, vec3(0.299, 0.587, 0.114)), 0.03);
	vec3 tex_tinted = tex * clamp(lc / lt, 0.45, 1.9) * 1.06;
	float warm = smoothstep(0.04, 0.18, col.r - col.b);
	vec3 leather = tex_tinted;
	vec3 lum_only = col * (0.62 + 0.85 * clamp(lt * 1.9, 0.25, 1.55)) * 1.04;
	leather = mix(lum_only, tex_tinted, warm * 0.72);
	col = mix(col, leather, leather_strength);
	// 略提亮，保证林下 / 背光面仍能读出皮革与斗篷层次
	col *= 1.55;

	// 纸纹颗粒（略轻）
	float paper = texture(paper_tex, world_pos.xz * 1.4 + vec2(world_pos.y * 0.7, 0.0)).r;
	col *= mix(0.95, 1.05, paper);

	// 轻微掠射暗边 + 暖色轮廓光
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = smoothstep(0.50, 0.97, 1.0 - ndv);
	col = mix(col, col * vec3(0.42, 0.39, 0.35), edge * edge_strength);

	ALBEDO = col;
	ROUGHNESS = 0.90;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	// 不使用内置 RIM / 自发光轮廓（Forward+ 下低模背面与掠射面会整片泛白）
	RIM = 0.0;
	RIM_TINT = 0.0;
	EMISSION = vec3(0.0);
}
