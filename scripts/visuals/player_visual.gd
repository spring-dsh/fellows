class_name PlayerVisual
extends Node3D

## 行者程序化低模形象：头 / 躯干 / 四肢 + 布衣皮甲、斗笠、背竹篓、手持木矛。
## 节点式程序化动画：待机起伏、按移动速度摆臂迈腿、采集时俯身伸手；不改碰撞与相机。
## 角色面朝 -Z（与 Godot 前向一致），相机在 +Z 后方看到竹篓与斗笠背面。

const SKIN := Color(0.80, 0.60, 0.43)
const SKIN_DARK := Color(0.64, 0.46, 0.32)
const HAIR := Color(0.11, 0.10, 0.09)
const CLOTH_OCHRE := Color(0.68, 0.42, 0.20)
const CLOTH_OCHRE_DARK := Color(0.52, 0.31, 0.15)
const LEATHER_DARK := Color(0.28, 0.20, 0.13)
const LEATHER_MID := Color(0.40, 0.28, 0.17)
const LEATHER_LIGHT := Color(0.55, 0.40, 0.23)
const INDIGO := Color(0.15, 0.25, 0.35)
const INDIGO_DARK := Color(0.10, 0.18, 0.27)
const PANTS := Color(0.14, 0.28, 0.34)
const BAMBOO := Color(0.84, 0.70, 0.38)
const BAMBOO_LIGHT := Color(0.94, 0.82, 0.50)
const BAMBOO_DARK := Color(0.56, 0.44, 0.23)
const CINNABAR := Color(0.66, 0.21, 0.14)
const CINNABAR_DARK := Color(0.48, 0.15, 0.11)
const WOOD := Color(0.37, 0.26, 0.15)
const BLADE := Color(0.60, 0.55, 0.42)

var _material: StandardMaterial3D
var _model: Node3D
var _torso: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _time: float = 0.0
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _gather_blend: float = 0.0


func _ready() -> void:
	_build()


func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = false
		_material.roughness = 0.85
		_material.metallic = 0.0
		_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material


func _attach(parent: Node3D, builder: LowPolyBuilder, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = builder.commit()
	mi.material_override = _get_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _build() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)

	_leg_l = _build_leg(-1.0)
	_leg_r = _build_leg(1.0)

	_torso = Node3D.new()
	_torso.name = "TorsoPivot"
	_torso.position = Vector3(0.0, 0.82, 0.0)
	_model.add_child(_torso)

	_build_torso_mesh()
	_build_basket_mesh()

	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_arm_l.position = Vector3(-0.33, 0.45, 0.0)
	_arm_r.position = Vector3(0.33, 0.45, 0.0)
	_arm_l.name = "ArmLeftPivot"
	_arm_r.name = "ArmRightPivot"
	_torso.add_child(_arm_l)
	_torso.add_child(_arm_r)
	_build_spear(_arm_r)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.50, 0.0)
	_torso.add_child(_head_pivot)
	_build_head_mesh()


func _build_leg(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "LegLeftPivot" if side < 0.0 else "LegRightPivot"
	pivot.position = Vector3(0.15 * side, 0.82, 0.0)
	_model.add_child(pivot)
	var b := LowPolyBuilder.new()
	# 裤腿
	b.add_prism(Vector3(0.0, -0.68, 0.0), 0.125, 0.15, 0.44, 5, PANTS, 0.0, false)
	# 绑腿 + 皮靴
	b.add_prism(Vector3(0.0, -0.72, 0.0), 0.14, 0.12, 0.22, 5, LEATHER_MID, 0.3, false)
	b.add_prism(Vector3(0.0, -0.64, 0.0), 0.155, 0.145, 0.05, 5, LEATHER_LIGHT, 0.0, false)
	b.add_box(Vector3(0.0, -0.78, -0.05), Vector3(0.20, 0.11, 0.33), LEATHER_DARK, 0.0)
	_attach(pivot, b, "LegMesh")
	return pivot


func _build_arm(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.33 * side, 0.45, 0.0)
	var b := LowPolyBuilder.new()
	# 布衣袖
	b.add_prism(Vector3(0.0, -0.27, 0.0), 0.085, 0.105, 0.28, 5, CLOTH_OCHRE, 0.0, false)
	# 前臂皮护腕
	b.add_prism(Vector3(0.0, -0.45, 0.0), 0.075, 0.088, 0.20, 5, LEATHER_DARK, 0.3, false)
	b.add_prism(Vector3(0.0, -0.30, 0.0), 0.092, 0.088, 0.045, 5, LEATHER_LIGHT, 0.0, false)
	# 手
	b.add_box(Vector3(0.0, -0.50, 0.0), Vector3(0.105, 0.11, 0.13), SKIN, 0.0)
	_attach(pivot, b, "ArmMesh")
	return pivot


func _build_torso_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 布衣下摆 + 上身
	b.add_prism(Vector3(0.0, -0.12, 0.0), 0.28, 0.24, 0.23, 6, CLOTH_OCHRE_DARK, 0.3, false)
	b.add_prism(Vector3(0.0, 0.03, 0.0), 0.245, 0.30, 0.44, 6, CLOTH_OCHRE, 0.0, false)
	# 皮甲胸片
	b.add_box(Vector3(0.0, 0.36, -0.015), Vector3(0.47, 0.29, 0.35), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.43, -0.19), Vector3(0.31, 0.17, 0.05), LEATHER_MID, 0.0)
	b.add_box(Vector3(0.0, 0.32, -0.195), Vector3(0.12, 0.05, 0.04), LEATHER_LIGHT, 0.0)
	# 肩甲
	b.add_box(Vector3(-0.33, 0.44, 0.0), Vector3(0.19, 0.13, 0.31), LEATHER_MID, -0.08)
	b.add_box(Vector3(0.33, 0.44, 0.0), Vector3(0.19, 0.13, 0.31), LEATHER_MID, 0.08)
	b.add_box(Vector3(-0.34, 0.50, 0.0), Vector3(0.15, 0.04, 0.24), LEATHER_LIGHT, -0.08)
	b.add_box(Vector3(0.34, 0.50, 0.0), Vector3(0.15, 0.04, 0.24), LEATHER_LIGHT, 0.08)
	# 腰带 + 铜扣
	b.add_box(Vector3(0.0, 0.10, 0.0), Vector3(0.55, 0.10, 0.43), LEATHER_MID, 0.0)
	b.add_box(Vector3(0.0, 0.10, -0.22), Vector3(0.11, 0.10, 0.04), BAMBOO, 0.0)
	# 朱砂腰带垂布
	b.add_box(Vector3(0.24, -0.05, 0.03), Vector3(0.09, 0.30, 0.13), CINNABAR, 0.1)
	b.add_box(Vector3(0.27, -0.22, 0.04), Vector3(0.06, 0.16, 0.09), CINNABAR_DARK, 0.15)
	b.add_box(Vector3(-0.25, 0.02, 0.03), Vector3(0.07, 0.18, 0.12), CINNABAR_DARK, -0.08)
	# 靛青围巾
	b.add_prism(Vector3(0.0, 0.46, 0.0), 0.185, 0.16, 0.13, 7, INDIGO, 0.2, false)
	b.add_box(Vector3(-0.13, 0.36, 0.15), Vector3(0.11, 0.24, 0.06), INDIGO_DARK, 0.25)
	# 竹篓背带
	b.add_box(Vector3(-0.16, 0.42, 0.16), Vector3(0.05, 0.30, 0.05), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.16, 0.42, 0.16), Vector3(0.05, 0.30, 0.05), LEATHER_DARK, 0.0)
	_attach(_torso, b, "TorsoMesh")


func _build_basket_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 竹篓主体（背在 +Z 侧）
	b.add_box(Vector3(0.0, 0.35, 0.29), Vector3(0.40, 0.48, 0.24), BAMBOO_DARK, 0.0)
	# 横向竹箍
	for y in [0.15, 0.33, 0.51]:
		b.add_box(Vector3(0.0, float(y), 0.29), Vector3(0.43, 0.045, 0.27), BAMBOO_LIGHT, 0.0)
	# 纵向竹条（背面）
	b.add_box(Vector3(-0.13, 0.35, 0.415), Vector3(0.045, 0.44, 0.035), BAMBOO, 0.0)
	b.add_box(Vector3(0.13, 0.35, 0.415), Vector3(0.045, 0.44, 0.035), BAMBOO, 0.0)
	b.add_box(Vector3(0.0, 0.35, 0.42), Vector3(0.045, 0.34, 0.03), BAMBOO, 0.0)
	# 篓口 + 顶部卷起的竹席
	b.add_box(Vector3(0.0, 0.61, 0.29), Vector3(0.44, 0.06, 0.28), BAMBOO_LIGHT, 0.0)
	b.add_box(Vector3(0.0, 0.68, 0.29), Vector3(0.35, 0.09, 0.12), BAMBOO, 0.0)
	b.add_box(Vector3(0.0, 0.68, 0.29), Vector3(0.37, 0.035, 0.14), BAMBOO_LIGHT, 0.0)
	# 篓侧小朱砂布条
	b.add_box(Vector3(0.21, 0.26, 0.32), Vector3(0.04, 0.18, 0.10), CINNABAR, 0.2)
	_attach(_torso, b, "BasketMesh")


func _build_head_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 脖子
	b.add_prism(Vector3(0.0, -0.03, 0.0), 0.09, 0.085, 0.12, 6, SKIN_DARK, 0.0, false)
	# 头
	b.add_box(Vector3(0.0, 0.12, 0.0), Vector3(0.27, 0.27, 0.25), SKIN, 0.0)
	# 头发 + 鬓角
	b.add_box(Vector3(0.0, 0.215, 0.02), Vector3(0.29, 0.15, 0.27), HAIR, 0.0)
	b.add_box(Vector3(-0.135, 0.12, 0.03), Vector3(0.035, 0.17, 0.21), HAIR, 0.0)
	b.add_box(Vector3(0.135, 0.12, 0.03), Vector3(0.035, 0.17, 0.21), HAIR, 0.0)
	# 靛青头巾
	b.add_box(Vector3(0.0, 0.245, 0.0), Vector3(0.31, 0.06, 0.29), INDIGO, 0.0)
	# 五官（正面 -Z）
	b.add_box(Vector3(-0.065, 0.14, -0.127), Vector3(0.036, 0.03, 0.022), HAIR, 0.0)
	b.add_box(Vector3(0.065, 0.14, -0.127), Vector3(0.036, 0.03, 0.022), HAIR, 0.0)
	b.add_box(Vector3(0.0, 0.09, -0.135), Vector3(0.045, 0.055, 0.03), SKIN_DARK, 0.0)
	# 斗笠：宽檐锥形 + 厚檐边 + 顶结 + 朱砂帽缨
	b.add_prism(Vector3(0.0, 0.245, 0.0), 0.58, 0.55, 0.038, 10, BAMBOO_DARK, 0.0, true)
	b.add_cone(Vector3(0.0, 0.26, 0.0), 0.56, 0.30, 10, BAMBOO, 0.0)
	# 斗笠面压一圈浅色竹条（视觉层次）
	b.add_prism(Vector3(0.0, 0.35, 0.0), 0.39, 0.37, 0.025, 10, BAMBOO_LIGHT, 0.0, false)
	b.add_prism(Vector3(0.0, 0.555, 0.0), 0.055, 0.04, 0.07, 6, BAMBOO_DARK, 0.0, false)
	b.add_box(Vector3(0.53, 0.24, 0.02), Vector3(0.07, 0.07, 0.07), CINNABAR, 0.0)
	b.add_box(Vector3(0.55, 0.16, 0.02), Vector3(0.035, 0.13, 0.035), CINNABAR, 0.0)
	b.add_box(Vector3(0.585, 0.14, 0.02), Vector3(0.03, 0.11, 0.03), CINNABAR_DARK, 0.0)
	_attach(_head_pivot, b, "HeadMesh")


func _build_spear(arm: Node3D) -> void:
	var pivot := Node3D.new()
	pivot.name = "SpearPivot"
	pivot.position = Vector3(0.0, -0.50, -0.02)
	arm.add_child(pivot)
	var b := LowPolyBuilder.new()
	# 木矛杆
	b.add_prism(Vector3(0.0, -0.56, 0.0), 0.038, 0.030, 1.88, 5, WOOD, 0.0, false)
	# 握把缠皮
	b.add_prism(Vector3(0.0, -0.10, 0.0), 0.046, 0.046, 0.14, 5, LEATHER_LIGHT, 0.0, false)
	# 矛头（磨制木/石叶形）+ 箍环 + 朱砂缨
	b.add_prism(Vector3(0.0, 1.25, 0.0), 0.060, 0.055, 0.07, 5, LEATHER_MID, 0.0, false)
	b.add_cone(Vector3(0.0, 1.32, 0.0), 0.095, 0.36, 4, BLADE, 0.0)
	b.add_cone(Vector3(0.0, 1.32, 0.0), 0.040, 0.30, 4, BAMBOO_LIGHT, 0.78)
	b.add_box(Vector3(0.0, 1.19, 0.055), Vector3(0.075, 0.15, 0.04), CINNABAR, 0.0)
	b.add_box(Vector3(0.0, 1.09, 0.06), Vector3(0.045, 0.12, 0.03), CINNABAR_DARK, 0.0)
	_attach(pivot, b, "SpearMesh")


## 由 player.gd 每帧调用：speed 为水平速度（m/s），gathering 为采集动作进行中。
func animate(delta: float, speed: float, gathering: bool) -> void:
	_time += delta
	var moving := clampf(speed / 6.0, 0.0, 1.0)
	_walk_blend = move_toward(_walk_blend, moving, delta * 5.5)
	_gather_blend = move_toward(_gather_blend, 1.0 if gathering else 0.0, delta * 9.0)
	if moving > 0.02:
		_walk_phase += delta * (5.5 + 3.5 * moving)
	var w := _walk_blend
	var g := _gather_blend
	var step := sin(_walk_phase)
	var idle := sin(_time * 1.9)

	var leg_swing := step * 0.62 * w * (1.0 - g * 0.7)
	_leg_l.rotation.x = leg_swing + 0.10 * g
	_leg_r.rotation.x = -leg_swing - 0.08 * g

	# 左手：行走时与左腿反向摆臂；采集时向前伸手摘取
	var arm_swing := step * 0.55 * w * (1.0 - g)
	var gather_reach := g * (0.95 + sin(_time * 11.0) * 0.25)
	_arm_l.rotation.x = -arm_swing + gather_reach + idle * 0.025 * (1.0 - w)
	_arm_l.rotation.z = 0.08 + 0.16 * g

	# 右手持矛：摆幅较小，采集时略微后收
	_arm_r.rotation.x = arm_swing * 0.28 + 0.10 - 0.16 * g + idle * 0.015
	_arm_r.rotation.z = -0.10 - 0.05 * g

	_torso.rotation.x = -0.05 * w - 0.34 * g + sin(_time * 11.0) * 0.035 * g
	_torso.rotation.z = step * 0.025 * w
	_head_pivot.rotation.x = 0.03 * w - 0.10 * g
	_model.position.y = idle * 0.018 * (1.0 - w * 0.5) + absf(step) * 0.035 * w - 0.07 * g
	_model.rotation.x = -0.025 * w
