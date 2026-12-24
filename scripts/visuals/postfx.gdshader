shader_type canvas_item;
render_mode unshaded;

// 轻量后处理：屏幕调色（冷调青绿 + 高光微暖）+ 轻微纸纹 + 暗角 + 可选屏幕空间墨线边缘。
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform float grain_strength = 0.035;
uniform float vignette_strength = 0.05;
uniform float ink_strength = 0.08;
uniform float grade_strength = 1.0;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	float lum = luma(col);

	// 调色：阴影偏冷青、高光偏暖，轻微降饱和
	vec3 cool = col * vec3(0.97, 1.012, 1.045);
	vec3 warm = col * vec3(1.045, 1.012, 0.95);
	col = mix(cool, warm, smoothstep(0.16, 0.78, lum) * grade_strength + (1.0 - grade_strength) * 0.5);
	col = mix(vec3(luma(col)), col, 0.975);
	col = (col - 0.5) * 1.01 + 0.5;
	col *= 1.02;
	// 暗部轻提：避免死黑，阴影里的角色与林地仍可读
	float lift = 1.0 - smoothstep(0.0, 0.42, lum);
	col += vec3(0.012, 0.014, 0.016) * lift;

	// 屏幕空间墨线边缘：亮度梯度较陡处压暗（只压较亮处的轮廓，暗部保留细节）
	vec2 px = SCREEN_PIXEL_SIZE * 1.4;
	float lx1 = luma(texture(screen_texture, SCREEN_UV + vec2(px.x, 0.0)).rgb);
	float lx2 = luma(texture(screen_texture, SCREEN_UV - vec2(px.x, 0.0)).rgb);
	float ly1 = luma(texture(screen_texture, SCREEN_UV + vec2(0.0, px.y)).rgb);
	float ly2 = luma(texture(screen_texture, SCREEN_UV - vec2(0.0, px.y)).rgb);
	float edge = clamp((abs(lx1 - lx2) + abs(ly1 - ly2)) * 2.6, 0.0, 1.0);
	edge = smoothstep(0.07, 0.34, edge);
	float ink_mask = 1.0 - smoothstep(0.30, 0.72, lum);
	col = mix(col, col * vec3(0.32, 0.35, 0.37), edge * ink_strength * ink_mask);

	// 轻微纸纹叠加
	float p1 = texture(paper_tex, SCREEN_UV * vec2(2.3, 1.9)).r;
	float p2 = texture(paper_tex, SCREEN_UV * vec2(3.7, 3.1) + vec2(0.37, 0.61)).r;
	float grain = p1 * 0.6 + p2 * 0.4;
	col *= mix(1.0 - grain_strength, 1.0 + grain_strength, grain);
	col += vec3(0.012, 0.008, 0.0) * smoothstep(0.55, 1.0, lum);

	// 暗角
	// 暗角只留很轻的一圈
	vec2 q = SCREEN_UV - 0.5;
	float v = smoothstep(0.46, 0.92, length(q * vec2(1.05, 1.16)) * 1.38);
	col *= 1.0 - vignette_strength * v;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
