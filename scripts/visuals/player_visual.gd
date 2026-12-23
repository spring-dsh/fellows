class_name PlayerVisual
extends Node3D

## 行者程序化低模形象：修长比例、编织斗笠、分层皮甲、护腕绑腿、竹篓、木矛与朱砂布巾/披风。
## 节点式程序化动画：待机呼吸、走路/跑步膝盖弯曲与重心起伏、采集俯身、布条 / 披风 / 矛缨摆动。
## 角色面朝 -Z（与 Godot 前向一致），相机在 +Z 后方看到竹篓与斗笠背面。
## 碰撞胶囊与第三人称相机参数完全不变。

const SKIN := Color(0.78, 0.58, 0.42)
const SKIN_DARK := Color(0.62, 0.44, 0.30)
const HAIR := Color(0.10, 0.09, 0.08)
const CLOTH_OCHRE := Color(0.62, 0.40, 0.20)
const CLOTH_OCHRE_DARK := Color(0.46, 0.28, 0.14)
const LEATHER_DARK := Color(0.24, 0.17, 0.11)
const LEATHER_MID := Color(0.36, 0.25, 0.15)
const LEATHER_LIGHT := Color(0.52, 0.38, 0.22)
const INDIGO := Color(0.13, 0.22, 0.31)
const INDIGO_DARK := Color(0.09, 0.16, 0.24)
const PANTS := Color(0.15, 0.26, 0.31)
const BAMBOO := Color(0.92, 0.80, 0.50)
const BAMBOO_LIGHT := Color(1.0, 0.92, 0.68)
const BAMBOO_DARK := Color(0.50, 0.39, 0.21)
const CINNABAR := Color(0.62, 0.20, 0.13)
const CINNABAR_DARK := Color(0.45, 0.14, 0.10)
const OCHRE_HEM := Color(0.64, 0.42, 0.21)
const WOOD := Color(0.34, 0.24, 0.14)
const BLADE := Color(0.58, 0.53, 0.41)
const JADE := Color(0.42, 0.70, 0.60)

var _material: StandardMaterial3D
var _model: Node3D
var _torso: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _spear_pivot: Node3D
var _spear_tassel: Node3D
var _cape_1: Node3D
var _cape_2: Node3D
var _sash_pivot: Node3D
var _hat_tassel: Node3D
var _time: float = 0.0
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _run_blend: float = 0.0
var _gather_blend: float = 0.0


func _ready() -> void:
	_build()


func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = false
		_material.roughness = 0.88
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
	_torso.position = Vector3(0.0, 0.86, 0.0)
	_model.add_child(_torso)

	_build_torso_mesh()
	_build_basket_mesh()
	_build_sash_and_cape()

	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_arm_l.position = Vector3(-0.285, 0.455, 0.0)
	_arm_r.position = Vector3(0.285, 0.455, 0.0)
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
	pivot.position = Vector3(0.125 * side, 0.86, 0.0)
	_model.add_child(pivot)

	var b := LowPolyBuilder.new()
	# 宽松裤腿（大腿）
	b.add_prism(Vector3(0.0, -0.38, 0.0), 0.098, 0.132, 0.40, 5, PANTS, 0.0, true)
	# 裤脚束口
	b.add_prism(Vector3(0.0, -0.40, 0.0), 0.092, 0.088, 0.07, 5, INDIGO_DARK, 0.2, false)
	_attach(pivot, b, "LegMesh")

	var knee := Node3D.new()
	knee.name = "KneePivot"
	knee.position = Vector3(0.0, -0.38, 0.0)
	pivot.add_child(knee)
	var kb := LowPolyBuilder.new()
	# 绑腿：深靛青布基 + 三道浅色绑带
	kb.add_prism(Vector3(0.0, -0.41, 0.0), 0.072, 0.090, 0.39, 5, INDIGO, 0.0, false)
	for i in 3:
		var yy := -0.34 + float(i) * 0.10
		kb.add_prism(Vector3(0.0, yy, 0.0), 0.080 + float(i) * 0.004, 0.082 + float(i) * 0.004, 0.035, 5, BAMBOO_DARK if i == 1 else LEATHER_LIGHT, 0.1 * float(i), false)
	# 皮靴：靴筒 + 靴面 + 靴尖 + 鞋底
	kb.add_prism(Vector3(0.0, -0.47, 0.0), 0.085, 0.095, 0.12, 5, LEATHER_MID, 0.0, false)
	kb.add_box(Vector3(0.0, -0.44, -0.045), Vector3(0.165, 0.11, 0.29), LEATHER_DARK, 0.0)
	kb.add_box(Vector3(0.0, -0.455, -0.135), Vector3(0.145, 0.085, 0.12), LEATHER_MID, 0.0)
	kb.add_box(Vector3(0.0, -0.50, -0.05), Vector3(0.18, 0.035, 0.31), Color(0.14, 0.11, 0.08), 0.0)
	kb.add_box(Vector3(0.0, -0.37, -0.06), Vector3(0.175, 0.035, 0.12), LEATHER_LIGHT, 0.0)
	_attach(knee, kb, "KneeMesh")
	if side < 0.0:
		_knee_l = knee
	else:
		_knee_r = knee
	return pivot


func _build_arm(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.285 * side, 0.455, 0.0)
	var b := LowPolyBuilder.new()
	# 肩头布袖（略蓬）
	b.add_prism(Vector3(0.0, -0.23, 0.0), 0.070, 0.098, 0.25, 5, CLOTH_OCHRE, 0.0, false)
	b.add_prism(Vector3(0.0, -0.03, 0.0), 0.090, 0.108, 0.08, 5, CLOTH_OCHRE_DARK, 0.2, false)
	_attach(pivot, b, "ArmMesh")

	var elbow := Node3D.new()
	elbow.name = "ElbowPivot"
	elbow.position = Vector3(0.0, -0.21, 0.0)
	pivot.add_child(elbow)
	var eb := LowPolyBuilder.new()
	# 前臂布袖 + 皮护腕 + 三道绑带
	eb.add_prism(Vector3(0.0, -0.16, 0.0), 0.062, 0.074, 0.16, 5, CLOTH_OCHRE, 0.0, false)
	eb.add_prism(Vector3(0.0, -0.25, 0.0), 0.062, 0.078, 0.12, 5, LEATHER_DARK, 0.0, true)
	for i in 2:
		eb.add_prism(Vector3(0.0, -0.205 - float(i) * 0.055, 0.0), 0.070, 0.072, 0.022, 5, LEATHER_LIGHT, 0.0, false)
	# 手掌
	eb.add_box(Vector3(0.0, -0.30, -0.01), Vector3(0.085, 0.10, 0.095), SKIN, 0.0)
	eb.add_box(Vector3(0.0, -0.315, -0.06), Vector3(0.07, 0.06, 0.06), SKIN_DARK, 0.0)
	_attach(elbow, eb, "ForearmMesh")
	if side < 0.0:
		_elbow_l = elbow
	else:
		_elbow_r = elbow
	return pivot


func _build_torso_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 下摆：分片布袍 + 侧开衩
	b.add_prism(Vector3(0.0, -0.16, 0.0), 0.205, 0.180, 0.30, 6, CLOTH_OCHRE_DARK, 0.2, false)
	b.add_box(Vector3(-0.145, -0.065, -0.145), Vector3(0.15, 0.30, 0.045), CLOTH_OCHRE, -0.28)
	b.add_box(Vector3(0.145, -0.065, -0.145), Vector3(0.15, 0.30, 0.045), CLOTH_OCHRE, 0.28)
	b.add_box(Vector3(-0.19, -0.04, 0.06), Vector3(0.04, 0.28, 0.16), CLOTH_OCHRE_DARK, 0.0)
	b.add_box(Vector3(0.19, -0.04, 0.06), Vector3(0.04, 0.28, 0.16), CLOTH_OCHRE_DARK, 0.0)
	# 上身布衣（修长收腰）
	b.add_prism(Vector3(0.0, 0.10, 0.0), 0.170, 0.208, 0.40, 6, CLOTH_OCHRE, 0.0, false)
	# 交领衣襟（两条斜向布边，用错位小盒近似）
	b.add_box(Vector3(-0.055, 0.40, -0.165), Vector3(0.075, 0.26, 0.035), CLOTH_OCHRE_DARK, 0.0)
	b.add_box(Vector3(0.055, 0.40, -0.17), Vector3(0.075, 0.26, 0.035), CLOTH_OCHRE_DARK, 0.0)
	# 分层皮甲：三片胸甲 + 浅色甲片边缘
	b.add_box(Vector3(0.0, 0.245, 0.0), Vector3(0.365, 0.105, 0.305), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.335, 0.0), Vector3(0.385, 0.095, 0.315), LEATHER_MID, 0.0)
	b.add_box(Vector3(0.0, 0.418, 0.0), Vector3(0.355, 0.085, 0.30), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.287, -0.158), Vector3(0.25, 0.035, 0.035), LEATHER_LIGHT, 0.0)
	b.add_box(Vector3(0.0, 0.382, -0.163), Vector3(0.23, 0.032, 0.035), LEATHER_LIGHT, 0.0)
	# 胸前甲片铆钉
	for sx in [-0.09, 0.0, 0.09]:
		b.add_box(Vector3(sx, 0.335, -0.166), Vector3(0.028, 0.028, 0.02), BAMBOO_LIGHT, 0.0)
	# 肩甲：双层叠片
	for side in [-1.0, 1.0]:
		b.add_box(Vector3(0.275 * side, 0.475, 0.0), Vector3(0.20, 0.065, 0.25), LEATHER_MID, 0.0)
		b.add_box(Vector3(0.305 * side, 0.425, 0.0), Vector3(0.165, 0.06, 0.225), LEATHER_DARK, 0.0)
		b.add_box(Vector3(0.285 * side, 0.515, 0.0), Vector3(0.155, 0.03, 0.21), LEATHER_LIGHT, 0.0)
	# 腰带 + 竹扣 + 腰侧皮囊 + 玉佩
	b.add_box(Vector3(0.0, 0.105, 0.0), Vector3(0.44, 0.075, 0.30), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.105, -0.16), Vector3(0.095, 0.095, 0.035), BAMBOO_LIGHT, 0.0)
	b.add_box(Vector3(0.0, 0.105, -0.18), Vector3(0.045, 0.045, 0.02), BAMBOO_DARK, 0.0)
	b.add_box(Vector3(-0.185, 0.03, -0.105), Vector3(0.10, 0.13, 0.075), LEATHER_MID, 0.0)
	b.add_box(Vector3(-0.185, 0.075, -0.145), Vector3(0.105, 0.045, 0.02), LEATHER_LIGHT, 0.0)
	b.add_box(Vector3(0.175, 0.025, -0.12), Vector3(0.055, 0.085, 0.035), JADE, 0.0)
	b.add_box(Vector3(0.175, 0.098, -0.12), Vector3(0.02, 0.07, 0.02), CINNABAR, 0.0)
	# 朱砂腰带
	b.add_box(Vector3(0.0, 0.155, 0.0), Vector3(0.445, 0.035, 0.31), CINNABAR, 0.0)
	# 靛青围巾（绕颈 + 前垂）
	b.add_prism(Vector3(0.0, 0.475, 0.0), 0.168, 0.145, 0.115, 7, INDIGO, 0.2, false)
	b.add_box(Vector3(-0.105, 0.37, -0.14), Vector3(0.09, 0.22, 0.05), INDIGO_DARK, 0.2)
	b.add_box(Vector3(-0.115, 0.245, -0.135), Vector3(0.07, 0.11, 0.04), INDIGO, 0.15)
	# 竹篓背带
	b.add_box(Vector3(-0.15, 0.40, 0.16), Vector3(0.045, 0.34, 0.05), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.15, 0.40, 0.16), Vector3(0.045, 0.34, 0.05), LEATHER_DARK, 0.0)
	_attach(_torso, b, "TorsoMesh")


func _build_basket_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 竹篓：上宽下窄的三段盒体，背在 +Z 侧
	b.add_box(Vector3(0.0, 0.185, 0.295), Vector3(0.335, 0.13, 0.215), BAMBOO_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.33, 0.30), Vector3(0.375, 0.20, 0.235), BAMBOO_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.455, 0.305), Vector3(0.405, 0.10, 0.25), BAMBOO, 0.0)
	# 横向竹箍
	for y in [0.215, 0.315, 0.415, 0.50]:
		b.add_box(Vector3(0.0, float(y), 0.305), Vector3(0.425, 0.035, 0.265), BAMBOO_LIGHT, 0.0)
	# 背面纵向竹条（篓背朝 +Z）
	for x in [-0.155, -0.05, 0.055, 0.155]:
		b.add_box(Vector3(float(x), 0.36, 0.425), Vector3(0.036, 0.36, 0.028), BAMBOO, 0.0)
	# 竹篓口 + 卷起的竹席
	b.add_box(Vector3(0.0, 0.545, 0.30), Vector3(0.43, 0.055, 0.275), BAMBOO_LIGHT, 0.0)
	b.add_prism(Vector3(-0.12, 0.58, 0.30), 0.075, 0.075, 0.31, 6, BAMBOO, 0.0, true)
	b.add_box(Vector3(0.0, 0.58, 0.30), Vector3(0.38, 0.025, 0.18), BAMBOO_LIGHT, 0.0)
	# 篓侧葫芦 / 水壶 + 朱砂布条 + 小斧柄
	b.add_prism(Vector3(0.215, 0.16, 0.33), 0.060, 0.045, 0.11, 5, BAMBOO_LIGHT, 0.0, true)
	b.add_prism(Vector3(0.215, 0.27, 0.33), 0.042, 0.030, 0.08, 5, BAMBOO, 0.0, true)
	b.add_box(Vector3(-0.205, 0.29, 0.32), Vector3(0.035, 0.22, 0.09), CINNABAR, 0.15)
	b.add_box(Vector3(-0.215, 0.45, 0.32), Vector3(0.045, 0.13, 0.045), WOOD, 0.1)
	b.add_box(Vector3(-0.215, 0.53, 0.32), Vector3(0.12, 0.075, 0.055), BLADE, 0.1)
	# 篓底绑绳
	b.add_box(Vector3(0.0, 0.115, 0.30), Vector3(0.36, 0.03, 0.22), LEATHER_LIGHT, 0.0)
	_attach(_torso, b, "BasketMesh")


func _build_sash_and_cape() -> void:
	# 朱砂 + 赭石披风 / 布巾：挂在左肩，分两节节点摆动
	_cape_1 = Node3D.new()
	_cape_1.name = "CapePivot1"
	_cape_1.position = Vector3(-0.17, 0.455, 0.14)
	_torso.add_child(_cape_1)
	var cb := LowPolyBuilder.new()
	cb.add_quad_colors(
		Vector3(-0.11, 0.03, 0.0), Vector3(0.09, 0.02, 0.0), Vector3(0.08, -0.50, -0.02), Vector3(-0.13, -0.52, -0.02),
		CINNABAR, CINNABAR, CINNABAR_DARK, CINNABAR_DARK, Vector3(0.2, 0.2, 1.0)
	)
	cb.add_box(Vector3(-0.025, -0.50, -0.015), Vector3(0.22, 0.065, 0.035), OCHRE_HEM, 0.0)
	cb.add_box(Vector3(-0.01, 0.03, 0.0), Vector3(0.21, 0.05, 0.04), OCHRE_HEM, 0.0)
	_attach(_cape_1, cb, "CapeMesh1")
	_cape_2 = Node3D.new()
	_cape_2.name = "CapePivot2"
	_cape_2.position = Vector3(0.0, -0.52, 0.0)
	_cape_1.add_child(_cape_2)
	var cb2 := LowPolyBuilder.new()
	cb2.add_quad_colors(
		Vector3(-0.12, 0.02, 0.0), Vector3(0.08, 0.0, 0.0), Vector3(0.05, -0.36, 0.02), Vector3(-0.09, -0.38, 0.02),
		CINNABAR_DARK, CINNABAR_DARK, CINNABAR, CINNABAR, Vector3(0.2, 0.2, 1.0)
	)
	# 布巾尾端流苏
	for i in 4:
		cb2.add_box(Vector3(-0.095 + float(i) * 0.045, -0.41, 0.02), Vector3(0.025, 0.10, 0.025), OCHRE_HEM, 0.1)
	_attach(_cape_2, cb2, "CapeMesh2")

	# 左侧腰带垂布（两节摆动）
	_sash_pivot = Node3D.new()
	_sash_pivot.name = "SashPivot"
	_sash_pivot.position = Vector3(0.19, 0.14, -0.06)
	_torso.add_child(_sash_pivot)
	var sb := LowPolyBuilder.new()
	sb.add_box(Vector3(0.0, -0.16, 0.0), Vector3(0.085, 0.34, 0.055), CINNABAR, 0.0)
	sb.add_box(Vector3(0.01, -0.345, 0.0), Vector3(0.07, 0.09, 0.05), CINNABAR_DARK, 0.0)
	sb.add_box(Vector3(0.015, -0.40, 0.0), Vector3(0.04, 0.07, 0.03), OCHRE_HEM, 0.0)
	_attach(_sash_pivot, sb, "SashMesh")


func _build_head_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 脖子
	b.add_prism(Vector3(0.0, -0.04, 0.0), 0.072, 0.068, 0.11, 6, SKIN_DARK, 0.0, false)
	# 头（略修长）
	b.add_box(Vector3(0.0, 0.12, 0.0), Vector3(0.235, 0.25, 0.225), SKIN, 0.0)
	# 下颌收窄
	b.add_box(Vector3(0.0, 0.015, -0.015), Vector3(0.175, 0.055, 0.175), SKIN_DARK, 0.0)
	# 头发 + 鬓角 + 后发
	b.add_box(Vector3(0.0, 0.205, 0.02), Vector3(0.255, 0.145, 0.245), HAIR, 0.0)
	b.add_box(Vector3(-0.118, 0.12, 0.035), Vector3(0.032, 0.17, 0.19), HAIR, 0.0)
	b.add_box(Vector3(0.118, 0.12, 0.035), Vector3(0.032, 0.17, 0.19), HAIR, 0.0)
	b.add_box(Vector3(0.0, 0.10, 0.125), Vector3(0.21, 0.18, 0.04), HAIR, 0.0)
	# 靛青头巾
	b.add_box(Vector3(0.0, 0.225, 0.0), Vector3(0.265, 0.052, 0.255), INDIGO, 0.0)
	b.add_box(Vector3(0.0, 0.225, -0.13), Vector3(0.06, 0.055, 0.03), INDIGO_DARK, 0.0)
	# 五官（正面 -Z）
	b.add_box(Vector3(-0.055, 0.135, -0.115), Vector3(0.032, 0.024, 0.02), HAIR, 0.0)
	b.add_box(Vector3(0.055, 0.135, -0.115), Vector3(0.032, 0.024, 0.02), HAIR, 0.0)
	b.add_box(Vector3(-0.055, 0.165, -0.116), Vector3(0.045, 0.012, 0.015), HAIR, 0.0)
	b.add_box(Vector3(0.055, 0.165, -0.116), Vector3(0.045, 0.012, 0.015), HAIR, 0.0)
	b.add_box(Vector3(0.0, 0.095, -0.122), Vector3(0.038, 0.055, 0.028), SKIN_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.045, -0.115), Vector3(0.055, 0.014, 0.02), Color(0.42, 0.22, 0.17), 0.0)
	# 斗笠：宽檐 + 锥形帽面 + 厚檐边 + 竹圈 + 编织帽骨
	b.add_prism(Vector3(0.0, 0.255, 0.0), 0.62, 0.58, 0.035, 12, BAMBOO_DARK, 0.0, true)
	b.add_cone(Vector3(0.0, 0.27, 0.0), 0.58, 0.32, 12, BAMBOO, 0.0)
	# 锥面竹圈（两圈凸起，形成编织层次）
	b.add_prism(Vector3(0.0, 0.355, 0.0), 0.39, 0.375, 0.026, 12, BAMBOO_LIGHT, 0.0, false)
	b.add_prism(Vector3(0.0, 0.455, 0.0), 0.215, 0.205, 0.022, 12, BAMBOO_LIGHT, 0.0, false)
	# 放射状帽骨（12 条细竹条）
	for i in 12:
		_add_hat_rib(b, TAU * float(i) / 12.0, BAMBOO_LIGHT if i % 2 == 0 else BAMBOO_DARK)
	# 顶结
	b.add_prism(Vector3(0.0, 0.59, 0.0), 0.05, 0.035, 0.06, 6, BAMBOO_DARK, 0.0, true)
	b.add_box(Vector3(0.0, 0.665, 0.0), Vector3(0.05, 0.05, 0.05), CINNABAR, 0.0)
	_attach(_head_pivot, b, "HeadMesh")

	# 帽侧朱砂帽缨（可摆动）
	_hat_tassel = Node3D.new()
	_hat_tassel.name = "HatTasselPivot"
	_hat_tassel.position = Vector3(0.59, 0.25, 0.0)
	_head_pivot.add_child(_hat_tassel)
	var hb := LowPolyBuilder.new()
	hb.add_box(Vector3(0.0, 0.0, 0.0), Vector3(0.07, 0.07, 0.07), CINNABAR, 0.0)
	for i in 3:
		hb.add_box(Vector3(0.02 + float(i) * 0.03, -0.09 - float(i) * 0.025, 0.0), Vector3(0.03, 0.16, 0.03), CINNABAR if i < 2 else CINNABAR_DARK, 0.0)
	_attach(_hat_tassel, hb, "HatTasselMesh")


func _add_hat_rib(b: LowPolyBuilder, angle: float, color: Color) -> void:
	var d := Vector3(cos(angle), 0.0, sin(angle))
	var side := Vector3(-d.z, 0.0, d.x) * 0.018
	# 帽面从顶到底：半径 0.06@y0.595 → 0.58@y0.27，沿表面略抬高
	var heights := [
		[0.055, 0.603], [0.20, 0.535], [0.39, 0.452], [0.56, 0.365],
	]
	for i in heights.size() - 1:
		var r0: float = heights[i][0]
		var y0: float = heights[i][1]
		var r1: float = heights[i + 1][0]
		var y1: float = heights[i + 1][1]
		var a := d * r0 + Vector3(0.0, y0, 0.0)
		var c := d * r1 + Vector3(0.0, y1, 0.0)
		var up := Vector3(0.0, 1.0, 0.0) + d * 0.35
		b.add_quad_colors(a - side, a + side, c + side, c - side, color, color, color, color, up)


func _build_spear(arm: Node3D) -> void:
	_spear_pivot = Node3D.new()
	_spear_pivot.name = "SpearPivot"
	_spear_pivot.position = Vector3(0.0, -0.30, -0.015)
	arm.add_child(_spear_pivot)
	var b := LowPolyBuilder.new()
	# 木矛杆
	b.add_prism(Vector3(0.0, -0.58, 0.0), 0.032, 0.026, 1.92, 5, WOOD, 0.0, false)
	# 握把缠皮 + 箍环
	b.add_prism(Vector3(0.0, -0.10, 0.0), 0.042, 0.042, 0.15, 5, LEATHER_LIGHT, 0.0, false)
	b.add_prism(Vector3(0.0, 0.05, 0.0), 0.038, 0.038, 0.035, 5, BAMBOO_DARK, 0.0, false)
	# 矛头（叶形石刃 + 浅色压条）+ 箍环
	b.add_prism(Vector3(0.0, 1.22, 0.0), 0.052, 0.048, 0.075, 5, LEATHER_MID, 0.0, false)
	b.add_cone(Vector3(0.0, 1.295, 0.0), 0.092, 0.40, 4, BLADE, 0.0)
	b.add_cone(Vector3(0.0, 1.295, 0.0), 0.038, 0.32, 4, BAMBOO_LIGHT, 0.78)
	b.add_box(Vector3(0.0, 1.255, 0.0), Vector3(0.115, 0.035, 0.035), BAMBOO_DARK, 0.0)
	_attach(_spear_pivot, b, "SpearMesh")

	# 朱砂矛缨（多缕，可摆动）
	_spear_tassel = Node3D.new()
	_spear_tassel.name = "SpearTasselPivot"
	_spear_tassel.position = Vector3(0.0, 1.20, 0.04)
	_spear_pivot.add_child(_spear_tassel)
	var tb := LowPolyBuilder.new()
	for i in 3:
		tb.add_box(Vector3(float(i - 1) * 0.032, -0.11, 0.01), Vector3(0.03, 0.22, 0.03), CINNABAR if i != 1 else CINNABAR_DARK, 0.0)
	tb.add_box(Vector3(0.0, 0.0, 0.0), Vector3(0.105, 0.06, 0.06), CINNABAR, 0.0)
	_attach(_spear_tassel, tb, "SpearTasselMesh")


## 由 player.gd 每帧调用：speed 为水平速度（m/s），gathering 为采集动作进行中。
func animate(delta: float, speed: float, gathering: bool) -> void:
	_time += delta
	var moving := clampf(speed / 6.0, 0.0, 1.0)
	_walk_blend = move_toward(_walk_blend, moving, delta * 5.5)
	var run_target := clampf((speed - 4.6) / 1.4, 0.0, 1.0)
	_run_blend = move_toward(_run_blend, run_target if moving > 0.05 else 0.0, delta * 4.0)
	_gather_blend = move_toward(_gather_blend, 1.0 if gathering else 0.0, delta * 9.0)
	if moving > 0.02:
		_walk_phase += delta * (4.8 + 4.4 * moving + 2.6 * _run_blend)
	var w := _walk_blend
	var r := _run_blend
	var g := _gather_blend
	var step := sin(_walk_phase)
	var cos_step := cos(_walk_phase)
	var idle := sin(_time * 1.9)

	# --- 双腿：髋摆 + 膝盖弯曲（跑步更大步幅与抬膝） ---
	var leg_amp := (0.62 + 0.14 * r) * w * (1.0 - g * 0.62)
	var leg_swing := step * leg_amp
	_leg_l.rotation.x = leg_swing + 0.16 * g
	_leg_r.rotation.x = -leg_swing + 0.10 * g
	var knee_base := (0.10 + 0.10 * r) * w
	var knee_l := knee_base + (0.52 + 0.26 * r) * w * maxf(0.0, cos_step) * (1.0 - g * 0.4)
	var knee_r := knee_base + (0.52 + 0.26 * r) * w * maxf(0.0, -cos_step) * (1.0 - g * 0.4)
	_knee_l.rotation.x = -(knee_l + 0.50 * g)
	_knee_r.rotation.x = -(knee_r + 0.46 * g)

	# --- 躯干：前倾、反向扭腰、呼吸起伏、采集深俯身 ---
	_torso.rotation.x = -0.035 * w - 0.095 * r + idle * 0.010 * (1.0 - w) - 0.46 * g + sin(_time * 11.0) * 0.03 * g
	_torso.rotation.y = step * 0.065 * w
	_torso.rotation.z = step * 0.022 * w
	_torso.scale = Vector3(1.0, 1.0 + idle * 0.008 * (1.0 - w), 1.0)

	# --- 双臂：左臂与左腿反向摆动、采集前伸；右臂持矛小幅摆动 ---
	var arm_swing := step * (0.50 + 0.20 * r) * w * (1.0 - g)
	var reach := g * (0.95 + sin(_time * 11.0) * 0.22)
	_arm_l.rotation.x = -arm_swing + reach + idle * 0.028 * (1.0 - w) - 0.04
	_arm_l.rotation.z = 0.08 + 0.18 * g
	_elbow_l.rotation.x = -0.22 - 0.28 * maxf(0.0, -step) * w * (1.0 - g) - 0.12 * g + idle * 0.02
	_arm_r.rotation.x = arm_swing * 0.30 + 0.12 - 0.10 * g + idle * 0.016
	_arm_r.rotation.z = -0.09 - 0.04 * g
	_elbow_r.rotation.x = -0.34 - 0.08 * w - 0.06 * g
	# 让木矛保持接近竖直（抵消手臂摆动）
	_spear_pivot.rotation.x = -(_arm_r.rotation.x + _elbow_r.rotation.x) * 0.82 + 0.03
	_spear_pivot.rotation.z = 0.05 - _arm_r.rotation.z * 0.5

	# --- 头与斗笠：轻微点头 / 低头采集 / 呼吸 ---
	_head_pivot.rotation.x = 0.025 * w + 0.04 * r - 0.12 * g + idle * 0.012 * (1.0 - w)
	_head_pivot.rotation.y = -step * 0.03 * w

	# --- 重心起伏：脚步两次起伏 + 待机呼吸 + 采集下蹲 ---
	var bob := (0.024 + 0.016 * r) * absf(step) * w
	_model.position.y = idle * 0.018 * (1.0 - w * 0.6) + bob - 0.105 * g
	_model.rotation.x = -0.03 * w - 0.045 * r
	_model.position.z = 0.0

	# --- 布巾 / 披风 / 腰带垂布 / 矛缨 / 帽缨 摆动 ---
	var flutter := sin(_time * 1.7) * 0.04
	var stride_sway := sin(_walk_phase * 2.0) * 0.08 * w
	_cape_1.rotation.x = 0.20 + 0.12 * w + 0.14 * r + flutter + stride_sway
	_cape_1.rotation.z = -0.22 + 0.10 * w + sin(_time * 1.3 + 0.7) * 0.05
	_cape_2.rotation.x = 0.14 + 0.14 * w + 0.12 * r + sin(_time * 2.1 + 1.1) * 0.10 + sin(_walk_phase * 2.0 - 0.8) * 0.14 * w
	_cape_2.rotation.z = -0.08 + sin(_time * 1.5 + 0.4) * 0.07
	_sash_pivot.rotation.x = 0.10 + 0.16 * w + sin(_time * 2.0 + 0.5) * 0.10 + sin(_walk_phase * 2.0 + 0.4) * 0.16 * w
	_sash_pivot.rotation.z = 0.12 + sin(_time * 1.6) * 0.06 + 0.08 * w
	_spear_tassel.rotation.x = 0.10 + 0.26 * w + sin(_time * 2.4) * 0.10 + sin(_walk_phase * 2.0) * 0.13 * w
	_spear_tassel.rotation.z = sin(_time * 2.0 + 0.6) * 0.10
	_hat_tassel.rotation.x = sin(_time * 2.2 + 0.3) * 0.14 + 0.12 * w
	_hat_tassel.rotation.z = sin(_time * 1.8 + 0.9) * 0.08 + 0.05 * w
