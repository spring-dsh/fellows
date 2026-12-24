shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 行者材质（v0.1.10 精修）：
//   - 顶点色决定底色；顶点色 alpha 作为材质掩码：alpha≈0 = 皮革（采样 leather_cloth 明度纹理），alpha≈1 = 布料 / 皮肤 / 金属。
//   - 皮革只取 leather_cloth 的线性明度做细纹 / 缝线起伏，不替换色相，避免上一版把整身染成迷彩绿。
//   - 布料 / 皮肤保持干净顶点色，仅保留很轻的布纹噪声与纸纹。
//   - 去掉整身 1.55x 提亮；改用小幅 albedo gain + 轻微 emissive 暗部抬升，让林下 / 背光面仍能读出层次。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D leather_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float leather_strength = 0.36;
uniform float leather_tex_scale = 2.4;
uniform float leather_gain = 1.06;
uniform float cloth_noise = 0.045;
uniform float edge_strength = 0.10;
uniform float albedo_gain = 1.00;
uniform float shadow_lift = 0.09;
uniform vec3 edge_tint : source_color = vec3(0.55, 0.51, 0.46);
uniform vec3 leather_tint : source_color = vec3(1.00, 0.985, 0.95);
// 暖色 Fresnel 轮廓光（低强度）：让深色斗篷在暗林背景里有一条柔和的边缘分离，不泛白。
uniform vec3 rim_color : source_color = vec3(1.00, 0.82, 0.60);
uniform float rim_strength = 0.16;
uniform float rim_power = 2.6;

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
	vec3 base = COLOR.rgb;
	float leather_mask = clamp(1.0 - COLOR.a, 0.0, 1.0);
	float cloth_mask = 1.0 - leather_mask;

	// 布料 / 皮肤：只加很轻的低频色差，不叠加皮革贴图，保持边界干净。
	float n = fbm(local_pos.xz * 7.5 + local_pos.y * 5.5);
	base *= mix(1.0 - cloth_noise, 1.0 + cloth_noise * 0.55, n);

	// 皮革：局部三平面镜像采样，只取明度（含贴图上的缝线 / 颗粒），保留底色色相。
	vec3 ln = abs(normalize(local_normal));
	ln = max(ln, vec3(0.001));
	ln /= (ln.x + ln.y + ln.z);
	vec3 lp = local_pos * leather_tex_scale;
	vec3 tx = texture(leather_tex, mirror_uv(lp.zy)).rgb;
	vec3 ty = texture(leather_tex, mirror_uv(lp.xz)).rgb;
	vec3 tz = texture(leather_tex, mirror_uv(lp.xy)).rgb;
	vec3 tex = tx * ln.x + ty * ln.y + tz * ln.z;
	float lt = dot(tex, vec3(0.2126, 0.7152, 0.0722));
	// leather_cloth 线性明度中位数约 0.033、均值约 0.054：以 0.05 归一后夹紧，避免出现大片黑斑。
	float grain = clamp(lt / 0.05, 0.55, 1.70) * leather_gain;
	vec3 leather_col = base * mix(1.0, grain, leather_strength) * leather_tint;
	vec3 col = mix(base, leather_col, leather_mask);

	// 纸纹颗粒（极轻，全部件一致）
	float paper = texture(paper_tex, world_pos.xz * 1.4 + vec2(world_pos.y * 0.7, 0.0)).r;
	col *= mix(0.975, 1.025, paper);

	// 掠射暗边（水墨轮廓感），控制很轻，避免背光轮廓糊掉。
	// 注意：cull_disabled 下该低模的背面法线在片元阶段会被引擎翻转，
	// 直接 dot(NORMAL, VIEW) 会全为负 → 整屏 Fresnel/暗边。取绝对值得到正确的掠射角。
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge = smoothstep(0.55, 0.98, 1.0 - ndv);
	col = mix(col, col * edge_tint, edge * edge_strength);

	// 暖色 Fresnel 边缘光：布料略强、皮革略弱，避免皮革发金光。
	float rim = pow(1.0 - ndv, rim_power);
	vec3 rim_light = rim_color * rim * rim_strength * mix(0.55, 1.0, cloth_mask);

	col *= albedo_gain;

	ALBEDO = col;
	ROUGHNESS = mix(0.93, 0.84, leather_mask);
	SPECULAR = 0.0;
	METALLIC = 0.0;
	// 不使用内置 RIM（Forward+ 下低模背面 / 掠射面会整片泛白）。
	RIM = 0.0;
	RIM_TINT = 0.0;
	// 轻微的暗部抬升（自发光跟底色走，不改变昼夜色温），替代整身 1.55x；再叠暖色边缘光。
	EMISSION = col * shadow_lift * mix(0.7, 1.0, leather_mask) + rim_light;
}
