shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// 山谷云海 / 薄雾：水平或竖直半透明面片，用世界坐标 fbm 噪声生成缓慢流动的云带。
uniform vec3 tint : source_color = vec3(0.88, 0.92, 0.93);
uniform float density : hint_range(0.0, 1.0) = 0.32;
uniform float noise_scale = 0.013;
uniform float speed = 0.014;
uniform float threshold : hint_range(0.0, 1.0) = 0.42;
uniform float sharpness : hint_range(0.02, 1.0) = 0.24;
uniform float fade_start : hint_range(0.0, 1.0) = 0.58;
uniform float vertical = 0.0;
uniform sampler2D soft_tex : filter_linear_mipmap, repeat_disable;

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
		p = p * 2.07 + vec2(13.7, 7.9);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float soft = texture(soft_tex, UV).a;
	float fade = soft * smoothstep(0.0, fade_start, soft + 0.15);
	vec2 p;
	if (vertical > 0.5) {
		p = vec2(world_pos.x + world_pos.z * 0.6, world_pos.y) * noise_scale;
	} else {
		p = world_pos.xz * noise_scale;
	}
	float t = TIME * speed;
	float n = fbm(p + vec2(t, t * 0.35));
	float n2 = fbm(p * 2.35 + vec2(-t * 1.5, t * 0.7) + 9.3);
	float wisp = n * 0.66 + n2 * 0.34;
	float a = smoothstep(threshold, threshold + sharpness, wisp);
	ALBEDO = tint;
	ALPHA = clamp(a * fade * density, 0.0, 1.0);
}
