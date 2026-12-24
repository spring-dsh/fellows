shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// 远山层峦：青灰山体按距离与高度融入雾色（近山青灰 → 远山淡青），山脚融入水汽，
// 保留很轻的受光面层次与纸纹颗粒，避免变成一排生硬的蓝白晶体。
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_low : source_color = vec3(0.74, 0.83, 0.85);
uniform vec3 haze_high : source_color = vec3(0.50, 0.66, 0.74);
uniform float haze_start = 380.0;
uniform float haze_end = 1250.0;
uniform float haze_strength = 0.78;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(world_pos, CAMERA_POSITION_WORLD);
	float dn = clamp((d - haze_start) / (haze_end - haze_start), 0.0, 1.0);
	// 距离越远、海拔越低，雾色越重；远山整体偏淡青
	float band = smoothstep(-20.0, 150.0, world_pos.y);
	vec3 hz = mix(haze_low, haze_high, clamp(band * 0.75 + dn * 0.35, 0.0, 1.0));
	float foot = 1.0 - smoothstep(-12.0, 54.0, world_pos.y);
	// 近山保留更多青灰层次，远山逐渐融入淡青雾色；山脚融入水汽
	float amount = clamp(mix(0.06, 0.50, pow(dn, 0.9)) + foot * 0.26, 0.0, 0.88);

	float grain = texture(paper_tex, world_pos.xz * 0.017).r;
	float grain2 = texture(paper_tex, world_pos.xy * 0.029 + vec2(0.4, 0.2)).r;
	// 受光面：朝上 / 朝日方向略亮，背光面略暗（保持墨色剪影感）
	float lit = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	float sun_side = clamp(dot(normalize(NORMAL), normalize(vec3(-0.45, 0.55, 0.48))) * 0.5 + 0.5, 0.0, 1.0);
	float shade = 0.80 + 0.22 * lit + 0.14 * sun_side;
	shade *= mix(0.94, 1.06, grain) * mix(0.97, 1.03, grain2);
	vec3 base = COLOR.rgb * shade;
	// 山脊受光边缘轻微提亮，形成层峦的亮边
	float rim = smoothstep(0.55, 0.95, lit) * 0.10;
	base += vec3(0.05, 0.06, 0.06) * rim;
	ALBEDO = mix(base, hz, amount);
}
