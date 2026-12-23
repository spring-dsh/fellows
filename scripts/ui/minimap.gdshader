shader_type canvas_item;
render_mode unshaded;

// 圆形小地图：以玩家为中心裁剪本地俯视烘焙图（北朝上），中心绘制随角色朝向旋转的指针。
uniform sampler2D map_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 player_uv = vec2(0.5, 0.5);
uniform float zoom = 0.20;
uniform float heading = 0.0;
uniform vec3 border_color : source_color = vec3(0.80, 0.72, 0.52);
uniform vec3 pointer_color : source_color = vec3(1.0, 0.90, 0.62);

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	// 地图采样：北朝上，玩家永远在中心
	vec2 uv = player_uv + p * zoom;
	vec3 col = texture(map_tex, uv).rgb;
	// 近边缘轻微压暗，增加圆盘层次
	col *= mix(1.0, 0.58, smoothstep(0.28, 0.50, r));
	// 细刻度环
	float ring_inner = smoothstep(0.432, 0.442, r) * (1.0 - smoothstep(0.446, 0.456, r));
	col = mix(col, border_color * 0.75, ring_inner * 0.55);
	// 外圈描边
	float ring = smoothstep(0.466, 0.478, r) * (1.0 - smoothstep(0.492, 0.500, r));
	col = mix(col, border_color, ring);
	// 四向刻度
	float ang = atan(p.y, p.x);
	float tick = 0.0;
	float tick_band = smoothstep(0.452, 0.456, r) * (1.0 - smoothstep(0.466, 0.470, r));
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.5707963 - 1.5707963;
		float da = abs(atan(sin(ang - a), cos(ang - a)));
		tick = max(tick, (1.0 - smoothstep(0.035, 0.055, da)));
	}
	col = mix(col, border_color, tick * tick_band);

	// 中心指针（朝上为前）：按 heading 旋转局部坐标
	float ch = cos(heading);
	float sh = sin(heading);
	vec2 q = vec2(p.x * ch - p.y * sh, p.x * sh + p.y * ch);
	float tip_y = -0.060;
	float base_y = 0.052;
	float t = clamp((q.y - tip_y) / (base_y - tip_y), 0.0, 1.0);
	float halfw = 0.042 * t;
	float inside = step(tip_y, q.y) * step(q.y, base_y) * (1.0 - smoothstep(halfw - 0.006, halfw + 0.004, abs(q.x)));
	// 指针外描边 + 内填充
	float t2 = clamp((q.y - (tip_y - 0.012)) / ((base_y + 0.014) - (tip_y - 0.012)), 0.0, 1.0);
	float inside_outline = step(tip_y - 0.012, q.y) * step(q.y, base_y + 0.014) * (1.0 - smoothstep(0.052 * t2 - 0.006, 0.052 * t2 + 0.006, abs(q.x)));
	col = mix(col, vec3(0.05, 0.06, 0.05), inside_outline * 0.85);
	col = mix(col, pointer_color, inside);

	// 圆形裁切
	float alpha = 1.0 - smoothstep(0.492, 0.500, r);
	COLOR = vec4(col, alpha);
}
