shader_type canvas_item;
render_mode unshaded;

// 圆形小地图：以玩家为中心裁剪本地俯视烘焙图（北朝上），中心绘制随角色朝向旋转的指针。
// 外圈：深色外沿 + 黄铜主环高光 + 内凹槽 + 细金内环；内圈 16 向刻度（N/E/S/W 主刻度更长）。
// 全部用 SDF 式解析绘制，无额外贴图；只有尺寸很小时才逐帧执行，成本可忽略。

uniform sampler2D map_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 player_uv = vec2(0.5, 0.5);
uniform float zoom = 0.20;
uniform float heading = 0.0;
uniform vec3 border_color : source_color = vec3(0.86, 0.74, 0.46);
uniform vec3 pointer_color : source_color = vec3(1.0, 0.90, 0.62);
uniform vec3 rim_dark : source_color = vec3(0.055, 0.045, 0.030);

// 箭头（飞镖）形指针的有向边界：返回 > 0 表示在形内。
// 竖直方向的底边 / 尖角也参与最小值，保证边缘抗锯齿。
float dart_edge(vec2 v, float tip_y, float back_y, float half_w, float notch_y) {
	float t = (v.y - tip_y) / (back_y - tip_y);
	float edge = half_w * t - abs(v.x);
	float nt = (v.y - notch_y) / (back_y - notch_y);
	float cut = half_w * nt - abs(v.x);
	float cut_mask = step(0.0, nt) * step(nt, 1.0);
	edge = mix(edge, min(edge, -cut), cut_mask);
	edge = min(edge, min(v.y - tip_y, back_y - v.y));
	return edge;
}

float dart_cov(vec2 v, float scale) {
	float e = dart_edge(v / scale, -0.084, 0.060, 0.056, 0.032);
	return smoothstep(-0.0020, 0.0020, e);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	// 地图采样：北朝上，玩家永远在中心
	vec2 uv = player_uv + p * zoom;
	vec3 col = texture(map_tex, uv).rgb;

	// 略提饱和 + 轻暖纸色调（克制，避免草地发黄）
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.05);
	col *= vec3(1.015, 1.005, 0.965);

	// 由内向外柔和压暗，圆盘更有层次
	col *= mix(1.0, 0.58, smoothstep(0.27, 0.50, r));
	// 靠外圈再压一层，衬托刻度
	col *= mix(1.0, 0.80, smoothstep(0.405, 0.452, r));

	// ---- 内圈刻度（16 向；N/E/S/W 更长、更亮） ----
	float ang = atan(p.y, p.x);
	float ticks = 0.0;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 0.39269908;
		float da = abs(atan(sin(ang - a), cos(ang - a)));
		bool major = (i % 4 == 0);
		float inner = major ? 0.410 : 0.428;
		float half_ang = major ? 0.0185 : 0.0110;
		float dir_w = (1.0 - smoothstep(half_ang - 0.0045, half_ang + 0.0045, da));
		float radial = smoothstep(inner, inner + 0.0035, r) * (1.0 - smoothstep(0.4445, 0.4475, r));
		ticks = max(ticks, dir_w * radial);
	}
	col = mix(col, vec3(0.90, 0.80, 0.55), ticks * 0.88);

	// ---- 边框：外细金环 / 深凹槽 / 黄铜主环 / 深色外沿 ----
	float hair = smoothstep(0.4475, 0.4500, r) * (1.0 - smoothstep(0.4530, 0.4555, r));
	col = mix(col, border_color * 0.88, hair * 0.92);

	float groove = smoothstep(0.4550, 0.4580, r) * (1.0 - smoothstep(0.4640, 0.4670, r));
	col = mix(col, rim_dark, groove);

	float band = smoothstep(0.4655, 0.4690, r) * (1.0 - smoothstep(0.4885, 0.4915, r));
	float t = clamp((r - 0.467) / (0.491 - 0.467), 0.0, 1.0);
	// 环面中央亮、两侧暗，形成圆润金属倒角
	float bevel = 0.70 + 0.44 * sin(t * 3.14159265);
	// 左上受光
	float hl = clamp(0.5 - dot(normalize(p + vec2(1e-5)), vec2(-0.62, -0.78)) * 0.5, 0.0, 1.0);
	vec3 brass = border_color * bevel * mix(0.80, 1.16, hl);
	brass += vec3(0.10, 0.08, 0.04) * (1.0 - smoothstep(0.0, 0.35, t)) * hl;
	col = mix(col, brass, band);

	float rim = smoothstep(0.4915, 0.4940, r) * (1.0 - smoothstep(0.4985, 0.5000, r));
	col = mix(col, rim_dark, rim);

	// ---- 中心指针（朝上为前） ----
	float ch = cos(heading);
	float sh = sin(heading);
	vec2 q = vec2(p.x * ch - p.y * sh, p.x * sh + p.y * ch);

	// 柔和投影（两层叠出近似模糊）
	vec2 qs = q - vec2(0.012, 0.016);
	float sh_wide = dart_cov(qs, 1.40);
	float sh_near = dart_cov(qs, 1.20);
	col = mix(col, vec3(0.0, 0.0, 0.0), sh_wide * 0.18 + sh_near * 0.28);

	// 外描边
	float outline = dart_cov(q, 1.22);
	col = mix(col, vec3(0.045, 0.038, 0.028), outline * 0.96);

	// 指针主体：尖端偏月白、尾部偏金
	float fill = dart_cov(q, 1.0);
	vec3 fill_top = vec3(1.0, 0.965, 0.82);
	vec3 fill_bottom = pointer_color * 0.88;
	vec3 fill_col = mix(fill_top, fill_bottom, smoothstep(-0.085, 0.060, q.y));
	col = mix(col, fill_col, fill);

	// 左上受光面
	float shine = dart_cov(q - vec2(-0.006, -0.005), 0.58);
	col = mix(col, vec3(1.0, 0.99, 0.92), shine * 0.34);

	// 指针中心铆钉：深色外圈 + 金圈 + 月白点
	float dr = length(q);
	float dot_outer = 1.0 - smoothstep(0.0315, 0.0350, dr);
	col = mix(col, vec3(0.045, 0.038, 0.028), dot_outer * 0.96);
	float dot_gold = 1.0 - smoothstep(0.0245, 0.0280, dr);
	col = mix(col, vec3(0.90, 0.72, 0.34), dot_gold);
	float dot_core = 1.0 - smoothstep(0.0105, 0.0140, dr);
	col = mix(col, vec3(1.0, 0.97, 0.86), dot_core);

	// 极轻的指针暖光晕
	col += vec3(1.0, 0.84, 0.48) * 0.045 * (1.0 - smoothstep(0.02, 0.17, length(q)));

	// 圆形裁切
	float alpha = 1.0 - smoothstep(0.4980, 0.5000, r);
	COLOR = vec4(col, alpha);
}
