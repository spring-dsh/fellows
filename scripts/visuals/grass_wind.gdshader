shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 草丛 / 小花 / 蕨 / 芦苇 / 卵石材质：图集卡（alpha scissor）+ 顶点色 + 轻风摆动 + 实例冷暖微差。
// 顶点色 alpha=0 表示实体（花 / 卵石 / 茎叶等），alpha=1 表示走图集贴图的卡片。
uniform sampler2D atlas_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway_strength = 0.07;
uniform float sway_speed = 1.7;
uniform float tint_strength = 0.14;
uniform vec3 backlight_color : source_color = vec3(1.0, 0.95, 0.58);
uniform float backlight_strength = 0.55;

varying float v_use_tex;

void vertex() {
	v_use_tex = COLOR.a;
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
	vec3 col = COLOR.rgb;
	float a = 1.0;
	if (v_use_tex > 0.5) {
		vec4 tex = texture(atlas_tex, UV);
		col *= tex.rgb * 1.18;
		a = tex.a;
	}
	ALBEDO = col;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.32;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	// 草叶 / 蕨叶透光：低角度晨光穿透叶片时泛暖黄绿
	float leaf_mask = step(0.5, v_use_tex);
	BACKLIGHT = clamp(col * backlight_color * backlight_strength * leaf_mask, vec3(0.0), vec3(1.0));
}
