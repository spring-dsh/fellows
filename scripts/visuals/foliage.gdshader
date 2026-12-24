shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_prepass_alpha;

// 树木 / 竹 / 蕨 / 灌木材质：程序化图集叶卡（alpha scissor）+ 顶点色 + 实例明暗冷暖微差 + 轻风。
// 顶点色 alpha=0 表示实体（树干 / 团簇核心），alpha=1 表示走图集贴图的叶卡。
uniform sampler2D atlas_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tint_strength = 0.16;
uniform float wind_strength = 0.035;
uniform float bark_strength = 0.0;
uniform float moss_strength = 0.3;
uniform float autumn_amount = 0.72;
uniform vec3 backlight_color : source_color = vec3(0.86, 0.96, 0.55);
uniform float backlight_strength = 0.70;

varying float v_use_tex;
varying vec3 v_lpos;

void vertex() {
	v_use_tex = COLOR.a;
	v_lpos = VERTEX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float hash = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1414) * 43758.5453);
	float shade = 1.0 - tint_strength * (hash - 0.5) * 2.0;
	COLOR.rgb *= vec3(
		shade * (1.03 - 0.05 * hash),
		shade,
		shade * (0.97 + 0.06 * hash)
	);
	if (COLOR.a > 0.5) {
		// 少量树 / 叶簇整体偏赭黄秋色，混在墨绿林冠里形成冷暖对比
		float autumn_hash = fract(sin(float(INSTANCE_ID) * 7.13 + 2.71) * 24634.6345);
		float autumn = step(0.88, autumn_hash);
		if (autumn > 0.5) {
			float al = dot(COLOR.rgb, vec3(0.30, 0.60, 0.10));
			vec3 ochre = vec3(0.54, 0.41, 0.15) * (0.45 + al * 1.9) * (0.72 + 0.55 * hash);
			COLOR.rgb = mix(COLOR.rgb, ochre, autumn_amount);
		}
		float phase = TIME * 1.15 + origin.x * 0.21 + origin.z * 0.17;
		float sway = sin(phase) + 0.4 * sin(phase * 2.3 + 1.1);
		float w = smoothstep(0.5, 6.0, VERTEX.y) * wind_strength;
		VERTEX.x += sway * w;
		VERTEX.z += sway * w * 0.55;
		// 叶卡法线略朝上，受光更均匀柔和
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.35));
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	float a = 1.0;
	if (v_use_tex > 0.5) {
		vec4 tex = texture(atlas_tex, UV);
		col *= tex.rgb * 1.12;
		a = tex.a;
	} else if (bark_strength > 0.01) {
		// 实体树干 / 枝干：柱面展开采样 bark_conifer（镜像避免接缝），叠加苔藓
		vec2 buv = vec2(atan(v_lpos.z, v_lpos.x) / 6.2831853 * 2.0, v_lpos.y * 0.24);
		vec2 muv = abs(fract(buv * 0.5) * 2.0 - 1.0);
		vec3 bark = texture(bark_tex, muv).rgb;
		vec3 tint = mix(vec3(1.0), clamp(COLOR.rgb * 2.1, vec3(0.0), vec3(1.0)), 0.30);
		vec3 bark_col = bark * tint * 1.28;
		float moss_n = sin(v_lpos.y * 0.75 + v_lpos.x * 1.3) * 0.5 + 0.5;
		float moss = smoothstep(0.48, 0.82, moss_n) * moss_strength;
		bark_col = mix(bark_col, bark_col * vec3(0.52, 0.92, 0.36), moss);
		col = mix(col, bark_col, bark_strength);
	}
	ALBEDO = col;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.32;
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	// 叶背透光：晨光从背面穿过叶卡时叶片发亮、叶缘透光（实体树干不参与）
	float leaf_mask = step(0.5, v_use_tex);
	BACKLIGHT = clamp(col * backlight_color * backlight_strength * leaf_mask, vec3(0.0), vec3(1.0));
}
