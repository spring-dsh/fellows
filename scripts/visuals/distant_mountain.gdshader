shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// 远山剪影：按距离与高度融入天际线雾色，避免像一排灰色晶体。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_low : source_color = vec3(0.64, 0.77, 0.81);
uniform vec3 haze_high : source_color = vec3(0.36, 0.58, 0.70);
uniform float haze_start = 360.0;
uniform float haze_end = 1050.0;
uniform float haze_strength = 0.60;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(world_pos, CAMERA_POSITION_WORLD);
	float haze = clamp((d - haze_start) / (haze_end - haze_start), 0.0, 1.0);
	haze = pow(haze, 0.78) * haze_strength;
	// 越靠山脚越融入雾色
	float foot = 1.0 - smoothstep(0.0, 140.0, world_pos.y);
	vec3 hz = mix(haze_high, haze_low, clamp(0.45 + foot * 0.55, 0.0, 1.0));
	float grain = texture(paper_tex, world_pos.xz * 0.017).r;
	float grain2 = texture(paper_tex, world_pos.xy * 0.031 + vec2(0.4, 0.2)).r;
	// 压低平面切面明暗差，转成为统一的青蓝剪影（雪顶因亮度高自然更浅）
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 flat_base = vec3(lum) * vec3(0.66, 0.92, 1.04) * 1.16;
	vec3 base = mix(COLOR.rgb, flat_base, 0.62);
	base *= mix(0.92, 1.08, grain) * mix(0.96, 1.04, grain2);
	// 只保留轻微受光面冷暖
	float lit = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	base = mix(base * vec3(0.94, 0.98, 1.02), base * vec3(1.04, 1.01, 0.96), lit);
	ALBEDO = mix(base, hz, clamp(haze + foot * 0.22, 0.0, 0.88));
}
