shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// 柔边云团：程序化径向云团贴图（alpha 柔边）+ 顶点色顶亮底蓝灰渐变。
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_disable;
uniform float opacity = 0.86;

void fragment() {
	vec4 t = texture(cloud_tex, UV);
	vec3 col = COLOR.rgb * t.rgb;
	ALBEDO = col;
	ALPHA = clamp(t.a * COLOR.a * opacity, 0.0, 1.0);
}
