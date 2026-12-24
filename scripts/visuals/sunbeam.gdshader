shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// 晨光光柱（加法混合斜向光带卡片）：边缘柔化 + 顶部强 / 底部散 + 尘埃条带，
// 作为 Forward+ 体积雾光柱的显式补充，保证密林/草甸里能看到清晨光柱。
uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.62, 0.20);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float drift_speed = 0.012;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	float x = v_uv.x;
	float y = v_uv.y;
	// 缓慢摆动的柔和边缘 + 多条细光丝时隐时现，避免出现 3 条笔直白柱
	float wobble = (texture(noise_tex, vec2(0.31, y * 0.32 + TIME * drift_speed * 0.4)).r - 0.5) * 0.12;
	float xc = x + wobble;
	float edge = smoothstep(0.02, 0.44, xc) * (1.0 - smoothstep(0.56, 0.98, xc));
	float along = smoothstep(0.0, 0.15, y) * (1.0 - smoothstep(0.46, 1.0, y));
	float n = texture(noise_tex, vec2(xc * 0.85 + TIME * drift_speed, y * 0.40 - TIME * drift_speed * 0.5)).r;
	float streak = texture(noise_tex, vec2(xc * 1.65 + 0.37, y * 0.24 + TIME * drift_speed * 0.25)).r;
	float finger = smoothstep(0.34, 0.78, texture(noise_tex, vec2(xc * 0.52 + 0.13, y * 0.08 + TIME * drift_speed * 0.15)).r + 0.16 * n);
	float shaft = 0.28 + 0.46 * n + 0.26 * streak;
	float beam = edge * along * shaft * (0.30 + 0.70 * finger);
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(beam * beam_color.a, 0.0, 1.0);
}
