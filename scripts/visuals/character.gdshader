shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 行者风格化材质：顶点色 + 布料 / 皮革细噪声 + 纸纹颗粒 + 掠射边缘墨线 + 暖色轮廓光。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform float cloth_noise = 0.13;
uniform float edge_strength = 0.34;
uniform vec3 rim_color : source_color = vec3(1.0, 0.88, 0.66);
uniform float rim_strength = 0.26;

varying vec3 world_pos;
varying vec3 local_pos;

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
		p = p * 2.07 + vec2(9.3, 4.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
}

void fragment() {
	vec3 col = COLOR.rgb;
	// 布料 / 皮革的细密纹理与轻微色差
	float n = fbm(local_pos.xz * 9.0 + local_pos.y * 6.5);
	float weave = 0.5 + 0.5 * sin((local_pos.x + local_pos.z) * 120.0 + n * 7.0) * sin(local_pos.y * 105.0 + n * 4.5);
	col *= mix(1.0 - cloth_noise, 1.0 + cloth_noise * 0.65, n);
	col *= 0.95 + 0.085 * weave;
	// 纸纹颗粒
	float paper = texture(paper_tex, world_pos.xz * 1.4 + vec2(world_pos.y * 0.7, 0.0)).r;
	col *= mix(0.94, 1.06, paper);

	// 掠射边缘墨线 + 轮廓光
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = smoothstep(0.45, 0.96, 1.0 - ndv);
	col = mix(col, col * vec3(0.28, 0.25, 0.22), edge * edge_strength);

	ALBEDO = col;
	ROUGHNESS = 0.90;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	RIM = 0.35;
	RIM_TINT = 0.7;
	EMISSION = rim_color * pow(1.0 - ndv, 3.2) * rim_strength;
}
