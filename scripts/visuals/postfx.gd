class_name PostFX
extends CanvasLayer

## 轻量屏幕空间后处理：纸纹 / 暗角 / 青绿调色 / 墨线边缘。
## 放在 CanvasLayer(-1)：只作用于 3D 场景，不叠加到 HUD。

const POSTFX_SHADER_PATH := "res://scripts/visuals/postfx.gdshader"

var _rect: ColorRect


func _ready() -> void:
	layer = -1
	var mat := ShaderMaterial.new()
	mat.shader = load(POSTFX_SHADER_PATH)
	mat.set_shader_parameter("paper_tex", ProceduralTextures.get_paper())
	_rect = ColorRect.new()
	_rect.name = "PostFXRect"
	_rect.material = mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
