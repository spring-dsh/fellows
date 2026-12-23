shader_type spatial;
render_mode cull_disabled, blend_mix, specular_disabled;

// 潭面水色：浅青→深青渐变 + 很轻的流动亮纹（不做反射）。
uniform vec3 shallow_color : source_color = vec3(0.30, 0.56, 0.53);
uniform vec3 deep_color : source_color = vec3(0.07, 0.27, 0.34);
uniform vec3 glint_color : source_color = vec3(0.80, 0.93, 0.92);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.58;
uniform float glint_strength : hint_range(0.0, 1.0) = 0.22;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * 0.055;
	float t = TIME * 0.34;
	float n = noise2(p + vec2(t, t * 0.4));
	float n2 = noise2(p * 2.3 + vec2(-t * 1.6, t * 0.9) + 4.2);
	float depth_mix = clamp(0.42 + n * 0.35 + n2 * 0.2, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, depth_mix);
	float glint = smoothstep(0.68, 0.92, n * 0.6 + n2 * 0.4) * glint_strength;
	col = mix(col, glint_color, glint);
	ALBEDO = col;
	EMISSION = col * 0.10 + glint_color * glint * 0.12;
	ROUGHNESS = 0.18;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	ALPHA = base_alpha + glint * 0.12;
}
