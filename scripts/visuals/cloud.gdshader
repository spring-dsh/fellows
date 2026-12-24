shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// 柔边层状云带：程序化云带贴图（alpha 柔边）+ 顶点色顶亮底蓝灰渐变；
// 远处云带按距离混入天际雾色（淡青灰），避免在地平线处出现成片惨白棉球。
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_disable;
uniform float opacity = 0.72;
uniform vec3 haze_color : source_color = vec3(0.80, 0.87, 0.89);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(cloud_tex, UV);
	vec3 col = COLOR.rgb * t.rgb;
	float dist = distance(world_pos, CAMERA_POSITION_WORLD);
	col = mix(col, haze_color, smoothstep(220.0, 760.0, dist) * 0.55);
	float height_fade = smoothstep(-30.0, 20.0, world_pos.y);
	// 侧对相机（接近 edge-on）的云卡淡出，避免交叉卡 / 平卡变成一条条白色纸带
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - world_pos);
	float facing = abs(dot(normalize(world_normal), vdir));
	float facing_fade = 0.12 + 0.88 * smoothstep(0.06, 0.36, facing);
	ALBEDO = col;
	ALPHA = clamp(t.a * COLOR.a * opacity * (0.72 + 0.28 * height_fade) * facing_fade, 0.0, 1.0);
}
