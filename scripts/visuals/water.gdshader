shader_type spatial;
render_mode cull_disabled, blend_mix;

// 潭面水色：流动噪声法线 / 高光 + 菲涅尔色变 + 岸边淡白泡沫（由地形高度烘焙的 mask 控制）+ 浅青→深青。
// 不做真实镜面反射 / 折射；GL Compatibility 可用。
uniform vec3 shallow_color : source_color = vec3(0.22, 0.47, 0.46);
uniform vec3 deep_color : source_color = vec3(0.05, 0.22, 0.29);
uniform vec3 foam_color : source_color = vec3(0.93, 0.97, 0.96);
uniform vec3 sky_color : source_color = vec3(0.46, 0.64, 0.72);
uniform vec3 glint_color : source_color = vec3(0.74, 0.88, 0.88);
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 pond_center = vec2(-145.0, 62.0);
uniform vec2 pond_half = vec2(66.0, 78.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.58;
uniform float glint_strength : hint_range(0.0, 1.0) = 0.13;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * noise2(p);
		p = p * 2.05 + vec2(7.3, 2.1);
		amp *= 0.5;
	}
	return v;
}

float wave_height(vec2 p, float t) {
	float a = fbm(p * 2.4 + vec2(t * 0.55, t * 0.22));
	float b = fbm(p * 6.1 - vec2(t * 0.80, t * 0.30) + 4.2);
	return a * 0.65 + b * 0.35;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * 0.075;
	float t = TIME * 0.42;
	float h0 = wave_height(p, t);
	float hx = wave_height(p + vec2(0.07, 0.0), t);
	float hz = wave_height(p + vec2(0.0, 0.07), t);
	vec3 world_n = normalize(vec3((h0 - hx) * 5.0, 1.0, (h0 - hz) * 5.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	vec2 mask_uv = (world_pos.xz - (pond_center - pond_half)) / (pond_half * 2.0);
	vec2 mask = texture(mask_tex, clamp(mask_uv, 0.0, 1.0)).rg;
	float depth_bias = mask.g;

	// 流动亮纹
	float n1 = wave_height(p * 1.7, t * 1.2);
	float n2 = wave_height(p * 3.6 + vec2(3.1, -1.4), t * 1.6);
	float depth_mix = clamp(0.34 + n1 * 0.32 + n2 * 0.20 + depth_bias * 0.42, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, depth_mix);

	// 菲涅尔：掠射角偏天空色并提高不透明度
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ndv = clamp(dot(view_world, world_n), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	col = mix(col, sky_color, fres * 0.36);

	// 高光 / 亮纹
	float glint = smoothstep(0.62, 0.90, n1 * 0.55 + n2 * 0.45 + h0 * 0.12) * glint_strength;
	col = mix(col, glint_color, glint);
	// 轻微高光方向性（不依赖反射贴图）
	vec3 light_dir = normalize(vec3(-0.45, 0.72, 0.52));
	vec3 half_v = normalize(light_dir + view_world);
	float spec = pow(max(dot(world_n, half_v), 0.0), 120.0) * 0.12;

	// 岸边淡白泡沫（mask.r 来自地形高度与水面高差的烘焙，叠流动噪声）
	float foam_noise = fbm(p * 4.6 + vec2(t * 1.1, -t * 0.7));
	float foam = smoothstep(0.34, 0.88, mask.r * (0.44 + foam_noise * 0.88));
	col = mix(col, foam_color, clamp(foam * 0.66, 0.0, 0.78));
	col += glint_color * spec;

	float alpha = base_alpha + fres * 0.20 + depth_mix * 0.14 + foam * 0.26;

	ALBEDO = col;
	EMISSION = col * 0.04 + glint_color * glint * 0.06;
	ROUGHNESS = 0.42;
	SPECULAR = 0.10;
	METALLIC = 0.0;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
