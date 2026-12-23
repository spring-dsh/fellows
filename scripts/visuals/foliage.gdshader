shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 低模树冠材质：顶点色 + 按 MultiMesh 实例轻微明暗/冷暖抖动，打破重复感。
uniform float tint_strength = 0.16;

void vertex() {
	float hash = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1414) * 43758.5453);
	float shade = 1.0 - tint_strength * (hash - 0.5) * 2.0;
	COLOR.rgb *= vec3(
		shade * (1.03 - 0.05 * hash),
		shade,
		shade * (0.97 + 0.06 * hash)
	);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
