class_name GlowMaterial
extends RefCounted

## 矿脉 / 水晶自发光材质（青蓝色 HDR + 呼吸闪烁，Forward+ glow 泛光）。
## 可采铜矿露头与招摇林英雄区路旁铜矿露头共用。

const GLOW_SHADER_PATH := "res://scripts/visuals/glow.gdshader"

static var _cyan: ShaderMaterial
static var _cyan_soft: ShaderMaterial


static func get_cyan() -> ShaderMaterial:
	if _cyan == null:
		_cyan = ShaderMaterial.new()
		_cyan.shader = load(GLOW_SHADER_PATH)
		_cyan.set_shader_parameter("glow_color", Color(0.17, 0.76, 1.0))
		_cyan.set_shader_parameter("energy", 1.55)
		_cyan.set_shader_parameter("pulse_speed", 1.5)
		_cyan.set_shader_parameter("pulse_amount", 0.10)
	return _cyan


static func get_cyan_soft() -> ShaderMaterial:
	if _cyan_soft == null:
		_cyan_soft = ShaderMaterial.new()
		_cyan_soft.shader = load(GLOW_SHADER_PATH)
		_cyan_soft.set_shader_parameter("glow_color", Color(0.36, 0.86, 1.0))
		_cyan_soft.set_shader_parameter("energy", 1.05)
		_cyan_soft.set_shader_parameter("pulse_speed", 1.1)
		_cyan_soft.set_shader_parameter("pulse_amount", 0.10)
	return _cyan_soft
