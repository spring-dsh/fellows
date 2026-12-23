class_name RockMaterial
extends RefCounted

## 苔石 ShaderMaterial 缓存（rock_moss 贴图三平面采样）。
## 供地形崖壁 / 石滩 / 潭边岩石 / 路边岩 / 铜矿露头与可采石块共用。

const ROCK_SHADER_PATH := "res://scripts/visuals/rock.gdshader"

static var _material: ShaderMaterial


static func get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load(ROCK_SHADER_PATH)
		_material.set_shader_parameter("rock_tex", AITextures.get_texture("rock_moss"))
		_material.set_shader_parameter("tex_strength", 0.84)
		_material.set_shader_parameter("tile_scale", 4.5)
	return _material
