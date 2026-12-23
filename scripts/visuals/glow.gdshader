shader_type spatial;
render_mode unshaded, cull_disabled;

// 自发光矿脉 / 水晶：HDR 亮色（配合 Forward+ glow 泛光），轻微呼吸闪烁。
uniform vec3 glow_color : source_color = vec3(0.22, 0.86, 1.0);
uniform float energy = 3.4;
uniform float pulse_speed = 1.6;
uniform float pulse_amount = 0.16;

varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float pulse = 1.0 - pulse_amount + pulse_amount * sin(TIME * pulse_speed + v_wpos.x * 0.7 + v_wpos.z * 0.5);
	// 中心略亮、边缘略偏深青蓝，晶体感
	vec3 c = mix(glow_color * 0.72, glow_color, pulse);
	ALBEDO = c * energy * pulse;
}
