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
	float edge = smoothstep(0.0, 0.26, v_uv.x) * (1.0 - smoothstep(0.74, 1.0, v_uv.x));
	float along = smoothstep(0.0, 0.10, v_uv.y) * (1.0 - smoothstep(0.68, 1.0, v_uv.y));
	float n = texture(noise_tex, vec2(v_uv.x * 1.35 + TIME * drift_speed, v_uv.y * 0.62 - TIME * drift_speed * 0.6)).r;
	float streak = texture(noise_tex, vec2(v_uv.x * 2.8 + 0.37, v_uv.y * 0.35 + TIME * drift_speed * 0.3)).r;
	float shaft = 0.42 + 0.34 * n + 0.30 * streak;
	// 只在光带内部出现细长光丝
	float beam = edge * along * shaft;
	ALBEDO = beam_color.rgb * 1.15;
	ALPHA = clamp(beam * beam_color.a, 0.0, 1.0);
}
