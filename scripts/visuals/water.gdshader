shader_type spatial;
render_mode cull_disabled, blend_mix;

// 潭面水色：流动噪声法线 / 波纹高光 + 菲涅尔色变 + 岸边细白泡沫（由地形高度烘焙的 mask 控制）
// + 浅青→深青 + 瀑布落水口同心涟漪。
// v0.1.10：使用 Forward+ 深度纹理按真实水深做吸收 / 岸线软过渡，屏幕纹理做轻微折射，
// 低粗糙度 + 菲涅尔让天空环境反射与低角度太阳高光可见（不再是一块平涂青绿）。
uniform vec3 shallow_color : source_color = vec3(0.22, 0.47, 0.46);
uniform vec3 deep_color : source_color = vec3(0.05, 0.22, 0.29);
uniform vec3 foam_color : source_color = vec3(0.93, 0.97, 0.96);
uniform vec3 sky_color : source_color = vec3(0.46, 0.64, 0.72);
uniform vec3 glint_color : source_color = vec3(0.74, 0.88, 0.88);
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 pond_center = vec2(-145.0, 62.0);
uniform vec2 pond_half = vec2(66.0, 78.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.58;
uniform float glint_strength : hint_range(0.0, 1.0) = 0.13;
uniform vec2 fall_pos = vec2(-171.2, 62.0);
uniform float fall_ripple_strength : hint_range(0.0, 1.0) = 0.55;
uniform float refraction_strength : hint_range(0.0, 0.05) = 0.016;
uniform float depth_absorb : hint_range(0.05, 2.0) = 0.42;

varying vec3 world_pos;
varying float v_surface_depth;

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
	v_surface_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec2 p = world_pos.xz * 0.075;
	float t = TIME * 0.42;
	float h0 = wave_height(p, t);
	float hx = wave_height(p + vec2(0.07, 0.0), t);
	float hz = wave_height(p + vec2(0.0, 0.07), t);
	vec3 world_n = normalize(vec3((h0 - hx) * 4.2, 1.0, (h0 - hz) * 4.2));

	// 瀑布落水口向外扩散的同心涟漪（世界空间，不影响水面高度）
	vec2 fv = world_pos.xz - fall_pos;
	float fd = length(fv);
	float rfall = smoothstep(1.4, 4.2, fd) * (1.0 - smoothstep(8.0, 24.0, fd));
	float rphase = fd * 1.28 - TIME * 2.1 + h0 * 2.2;
	float rring = 0.5 + 0.5 * sin(rphase);
	vec2 rdir = fv / max(fd, 0.001);
	world_n = normalize(world_n + vec3(rdir.x, 0.0, rdir.y) * cos(rphase) * 0.30 * rfall * fall_ripple_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	vec2 mask_uv = (world_pos.xz - (pond_center - pond_half)) / (pond_half * 2.0);
	vec2 mask = texture(mask_tex, clamp(mask_uv, 0.0, 1.0)).rg;
	float depth_bias = mask.g;

	// 真实水深：场景深度与水面深度之差（Forward+ 深度纹理）
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view_pos = INV_PROJECTION_MATRIX * ndc;
	view_pos.xyz /= max(view_pos.w, 0.0001);
	float scene_z = -view_pos.z;
	float water_thick = max(scene_z - v_surface_depth, 0.0);
	float thick_n = clamp(water_thick / 4.0, 0.0, 1.0);
	float shore_soft = smoothstep(0.0, 0.28, water_thick);

	// 流动亮纹
	float n1 = wave_height(p * 1.7, t * 1.2);
	float n2 = wave_height(p * 3.6 + vec2(3.1, -1.4), t * 1.6);
	float depth_mix = clamp(0.28 + n1 * 0.28 + n2 * 0.18 + depth_bias * 0.30 + thick_n * 0.26, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, depth_mix);

	// 屏幕空间轻微折射（仅在水面有一定厚度处，避免岸线穿帮）
	vec2 refr_uv = SCREEN_UV + world_n.xz * refraction_strength * (0.35 + 0.65 * thick_n) * shore_soft;
	vec3 refr_src = texture(screen_tex, clamp(refr_uv, vec2(0.001), vec2(0.999))).rgb;
	col = mix(col, refr_src * 0.72 + col * 0.28, 0.24 * shore_soft);

	// 菲涅尔：掠射角偏天空色并提高不透明度
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ndv = clamp(dot(view_world, world_n), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	col = mix(col, sky_color, fres * 0.32);

	// 高光 / 亮纹：柔和的波纹亮面 + 低角度太阳镜面亮点
	float glint = smoothstep(0.66, 0.94, n1 * 0.55 + n2 * 0.45 + h0 * 0.12) * glint_strength * 0.80;
	col = mix(col, glint_color, glint);
	vec3 light_dir = normalize(vec3(-0.45, 0.72, 0.52));
	vec3 half_v = normalize(light_dir + view_world);
	float spec_narrow = pow(max(dot(world_n, half_v), 0.0), 180.0) * 0.20;
	float spec_wide = pow(max(dot(world_n, half_v), 0.0), 36.0) * 0.045;
	col += glint_color * (spec_narrow + spec_wide) * smoothstep(0.5, 2.5, water_thick);

	// 岸边细白泡沫（mask.r 来自地形高度与水面高差的烘焙，叠流动噪声与细碎泡沫线）
	float foam_noise = fbm(p * 4.6 + vec2(t * 1.1, -t * 0.7));
	float foam_fine = fbm(p * 11.5 - vec2(t * 1.6, t * 0.9) + 5.3);
	float foam = smoothstep(0.44, 0.96, mask.r * (0.52 + foam_noise * 0.66 + foam_fine * 0.18));
	// 真实浅水边缘的一圈细沫：让水与岸线过渡更柔和
	float edge_foam = (1.0 - smoothstep(0.05, 0.42, water_thick)) * smoothstep(0.0, 0.10, water_thick) * (0.35 + 0.45 * foam_fine);
	foam = max(foam, edge_foam * 0.78);
	float foam_thin = smoothstep(0.70, 0.98, mask.r * (0.42 + foam_fine * 0.55)) * 0.32;
	col = mix(col, mix(foam_color, shallow_color, 0.28), clamp(foam_thin, 0.0, 0.5));
	col = mix(col, foam_color, clamp(foam * 0.62, 0.0, 0.74));

	// 落水口白色涟漪环 + 水雾白沫
	float ripple_foam = rring * rfall * smoothstep(0.32, 0.78, foam_noise + foam_fine * 0.5) * 0.42 * fall_ripple_strength;
	col = mix(col, foam_color, clamp(ripple_foam, 0.0, 0.55));

	float alpha = base_alpha + fres * 0.20 + thick_n * 0.22 + foam * 0.24 + ripple_foam * 0.22;
	alpha *= shore_soft;

	ALBEDO = col * 0.78;
	EMISSION = col * 0.12 + glint_color * glint * 0.035 + glint_color * (spec_narrow + spec_wide) * 0.10;
	ROUGHNESS = mix(0.34, 0.16, fres);
	SPECULAR = 0.12;
	METALLIC = 0.0;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
