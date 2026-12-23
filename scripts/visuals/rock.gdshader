shader_type spatial;
render_mode cull_disabled, specular_disabled;

// 苔石材质：世界空间三平面采样 rock_moss 贴图，按顶点色亮度校正明度，
// 保留低模体块的岩石 / 苔藓色调。用于崖壁、石滩、潭边、路边岩与铜矿露头。
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_strength = 0.84;
uniform float tile_scale = 4.5;

varying vec3 v_wpos;
varying vec3 v_wnormal;

vec2 mirror_uv(vec2 uv) {
	return abs(fract(uv * 0.5) * 2.0 - 1.0);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(normalize(v_wnormal));
	n = max(n, vec3(0.001));
	vec3 p = v_wpos / tile_scale;
	vec3 tx = texture(rock_tex, mirror_uv(p.zy)).rgb;
	vec3 ty = texture(rock_tex, mirror_uv(p.xz)).rgb;
	vec3 tz = texture(rock_tex, mirror_uv(p.xy)).rgb;
	vec3 texc = (tx * n.x + ty * n.y + tz * n.z) / (n.x + n.y + n.z);

	vec3 base = COLOR.rgb;
	float bl = max(dot(base, vec3(0.299, 0.587, 0.114)), 0.035);
	float tl = max(dot(texc, vec3(0.299, 0.587, 0.114)), 0.035);
	vec3 tinted = texc * clamp(bl / tl, 0.55, 1.9) * 1.08;
	vec3 col = mix(base, tinted, tex_strength);
	// 少量低频变化，避免同一块岩石贴图过于均匀
	float v = 0.94 + 0.10 * sin(v_wpos.x * 0.63 + v_wpos.z * 0.41 + v_wpos.y * 0.27);
	col *= v;

	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
