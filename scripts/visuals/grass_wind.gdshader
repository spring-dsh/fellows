shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 低模草丛 / 小花材质：顶点色 + 很轻的风吹摆动（TIME 正弦）+ 实例冷暖微差。
uniform float sway_strength = 0.07;
uniform float sway_speed = 1.7;
uniform float tint_strength = 0.14;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = clamp(VERTEX.y / 0.55, 0.0, 1.0);
	float phase = origin.x * 0.33 + origin.z * 0.27;
	float sway = sin(TIME * sway_speed + phase) + 0.35 * sin(TIME * sway_speed * 2.1 + phase * 1.7);
	VERTEX.x += sway * sway_strength * h * h;
	VERTEX.z += sway * sway_strength * 0.55 * h * h;

	float hash = fract(sin(float(INSTANCE_ID) * 78.233 + 1.37) * 43758.5453);
	COLOR.rgb *= mix(1.0 - tint_strength, 1.0 + tint_strength * 0.75, hash);
	// 随地形高度略微偏暖 / 偏黄，低处更青绿。
	float alt = clamp((origin.y - 4.0) / 28.0, 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * vec3(1.06, 1.02, 0.82), alt * 0.55);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
