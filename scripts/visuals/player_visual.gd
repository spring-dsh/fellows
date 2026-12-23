class_name PlayerVisual
extends Node3D

## 行者程序化形象（风格验证版）：更写实的冒险者——连帽深苔绿斗篷、分层皮甲与斜挎绑带、
## 护腕绑腿、右后腰小竹篓、木矛，以及背后斜挎长剑；皮革 / 布料采样 leather_cloth 贴图。
## 节点式程序化动画：待机呼吸、走路/跑步膝盖弯曲与重心起伏、采集俯身、披风 / 布条 / 矛缨摆动。
## 角色面朝 -Z（与 Godot 前向一致），相机在 +Z 后方看到斗篷、长剑与小竹篓。
## 碰撞胶囊与第三人称相机参数完全不变。

const SKIN := Color(0.80, 0.60, 0.45)
const SKIN_DARK := Color(0.61, 0.43, 0.30)
const HAIR := Color(0.085, 0.07, 0.06)
const CLOAK := Color(0.225, 0.265, 0.16)
const CLOAK_DARK := Color(0.14, 0.17, 0.10)
const CLOAK_LIGHT := Color(0.35, 0.39, 0.245)
const LINEN := Color(0.46, 0.40, 0.29)
const LINEN_DARK := Color(0.30, 0.27, 0.20)
const CLOTH_OCHRE := Color(0.44, 0.39, 0.28)
const CLOTH_OCHRE_DARK := Color(0.29, 0.26, 0.19)
const LEATHER_DARK := Color(0.235, 0.165, 0.105)
const LEATHER_MID := Color(0.44, 0.30, 0.17)
const LEATHER_LIGHT := Color(0.65, 0.47, 0.27)
const INDIGO := Color(0.22, 0.30, 0.23)
const INDIGO_DARK := Color(0.14, 0.20, 0.155)
const PANTS := Color(0.225, 0.245, 0.205)
const BAMBOO := Color(0.76, 0.64, 0.42)
const BAMBOO_LIGHT := Color(0.88, 0.77, 0.53)
const BAMBOO_DARK := Color(0.48, 0.38, 0.22)
const CINNABAR := Color(0.64, 0.21, 0.14)
const CINNABAR_DARK := Color(0.45, 0.145, 0.10)
const OCHRE_HEM := Color(0.60, 0.43, 0.25)
const WOOD := Color(0.39, 0.27, 0.17)
const BLADE := Color(0.72, 0.74, 0.72)
const BLADE_DARK := Color(0.34, 0.36, 0.36)
const BUCKLE := Color(0.66, 0.56, 0.33)
const JADE := Color(0.42, 0.70, 0.60)

var _material: ShaderMaterial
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


func _get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://scripts/visuals/character.gdshader")
		_material.set_shader_parameter("paper_tex", ProceduralTextures.get_paper())
		_material.set_shader_parameter("leather_tex", AITextures.get_texture("leather_cloth"))
		_material.set_shader_parameter("leather_strength", 0.45)
		_material.set_shader_parameter("edge_strength", 0.14)
		_material.set_shader_parameter("rim_strength", 0.0)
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
	_build_sword()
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
	# 宽松裤腿（大腿，8 边更圆润 + 布褶）
	b.add_prism(Vector3(0.0, -0.38, 0.0), 0.104, 0.140, 0.40, 8, PANTS, 0.0, true)
	b.add_box(Vector3(0.0, -0.19, -0.105), Vector3(0.055, 0.25, 0.022), Color(0.20, 0.33, 0.38), 0.0)
	b.add_box(Vector3(0.055 * side, -0.16, 0.02), Vector3(0.022, 0.24, 0.10), Color(0.11, 0.20, 0.25), 0.0)
	# 裤脚束口
	b.add_prism(Vector3(0.0, -0.40, 0.0), 0.096, 0.090, 0.08, 8, INDIGO_DARK, 0.2, false)
	_attach(pivot, b, "LegMesh")

	var knee := Node3D.new()
	knee.name = "KneePivot"
	knee.position = Vector3(0.0, -0.38, 0.0)
	pivot.add_child(knee)
	var kb := LowPolyBuilder.new()
	# 绑腿：深靛青布基 + 三道浅色绑带（8 边）
	kb.add_prism(Vector3(0.0, -0.41, 0.0), 0.076, 0.094, 0.39, 8, INDIGO, 0.0, false)
	for i in 3:
		var yy := -0.34 + float(i) * 0.10
		kb.add_prism(Vector3(0.0, yy, 0.0), 0.084 + float(i) * 0.004, 0.086 + float(i) * 0.004, 0.035, 8, BAMBOO_DARK if i == 1 else LEATHER_LIGHT, 0.1 * float(i), false)
	# 皮靴：靴筒 + 圆润靴面（椭球）+ 鞋底 + 靴带
	kb.add_prism(Vector3(0.0, -0.47, 0.0), 0.088, 0.098, 0.13, 8, LEATHER_MID, 0.0, false)
	kb.add_ellipsoid(Vector3(0.0, -0.445, -0.04), Vector3(0.096, 0.082, 0.18), 6, 10, LEATHER_MID, LEATHER_DARK)
	kb.add_ellipsoid(Vector3(0.0, -0.462, -0.155), Vector3(0.078, 0.058, 0.085), 5, 8, LEATHER_MID, LEATHER_DARK)
	kb.add_box(Vector3(0.0, -0.505, -0.055), Vector3(0.185, 0.034, 0.33), Color(0.14, 0.11, 0.08), 0.0)
	kb.add_box(Vector3(0.0, -0.375, -0.065), Vector3(0.18, 0.035, 0.125), LEATHER_LIGHT, 0.0)
	kb.add_box(Vector3(0.0, -0.418, -0.11), Vector3(0.15, 0.028, 0.05), BAMBOO_DARK, 0.0)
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
	# 肩头布袖（蓬松圆润）
	b.add_ellipsoid(Vector3(0.0, -0.01, 0.0), Vector3(0.105, 0.095, 0.105), 5, 8, CLOTH_OCHRE, CLOTH_OCHRE_DARK)
	b.add_prism(Vector3(0.0, -0.23, 0.0), 0.074, 0.102, 0.25, 8, CLOTH_OCHRE, 0.0, false)
	b.add_prism(Vector3(0.0, -0.03, 0.0), 0.094, 0.112, 0.08, 8, CLOTH_OCHRE_DARK, 0.2, false)
	_attach(pivot, b, "ArmMesh")

	var elbow := Node3D.new()
	elbow.name = "ElbowPivot"
	elbow.position = Vector3(0.0, -0.21, 0.0)
	pivot.add_child(elbow)
	var eb := LowPolyBuilder.new()
	# 前臂布袖 + 皮护腕 + 两道绑带（8 边）
	eb.add_prism(Vector3(0.0, -0.16, 0.0), 0.066, 0.078, 0.16, 8, CLOTH_OCHRE, 0.0, false)
	eb.add_prism(Vector3(0.0, -0.25, 0.0), 0.066, 0.082, 0.12, 8, LEATHER_DARK, 0.0, true)
	for i in 2:
		eb.add_prism(Vector3(0.0, -0.205 - float(i) * 0.055, 0.0), 0.075, 0.077, 0.022, 8, LEATHER_LIGHT, 0.0, false)
	# 手掌（椭球）+ 拇指
	eb.add_ellipsoid(Vector3(0.0, -0.315, -0.015), Vector3(0.050, 0.062, 0.056), 5, 8, SKIN, SKIN_DARK)
	eb.add_ellipsoid(Vector3(-0.035 * side, -0.300, -0.055), Vector3(0.026, 0.038, 0.03), 4, 6, SKIN, SKIN_DARK)
	_attach(elbow, eb, "ForearmMesh")
	if side < 0.0:
		_elbow_l = elbow
	else:
		_elbow_r = elbow
	return pivot


func _build_torso_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 下摆：深橄榄布袍 + 分片前襟 + 侧开衩
	b.add_prism(Vector3(0.0, -0.16, 0.0), 0.212, 0.186, 0.31, 8, LINEN_DARK, 0.2, false)
	b.add_box(Vector3(-0.145, -0.065, -0.145), Vector3(0.15, 0.30, 0.045), LINEN, -0.28)
	b.add_box(Vector3(0.145, -0.065, -0.145), Vector3(0.15, 0.30, 0.045), LINEN, 0.28)
	b.add_box(Vector3(-0.195, -0.04, 0.06), Vector3(0.04, 0.28, 0.16), LINEN_DARK, 0.0)
	b.add_box(Vector3(0.195, -0.04, 0.06), Vector3(0.04, 0.28, 0.16), LINEN_DARK, 0.0)
	for i in 5:
		var a := -PI * 0.5 + (float(i) - 2.0) * 0.42
		b.add_box(Vector3(cos(a) * 0.20, -0.06, sin(a) * 0.20), Vector3(0.035, 0.27, 0.03), LINEN_DARK, -a)
	# 上身布衣（8 边修长收腰）
	b.add_prism(Vector3(0.0, 0.10, 0.0), 0.176, 0.212, 0.40, 8, CLOTH_OCHRE, 0.0, false)
	# 交领衣襟（斜向皮边）
	b.add_box(Vector3(-0.055, 0.40, -0.170), Vector3(0.075, 0.26, 0.035), LINEN_DARK, 0.0)
	b.add_box(Vector3(0.055, 0.40, -0.175), Vector3(0.075, 0.26, 0.035), LINEN_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.47, -0.185), Vector3(0.15, 0.035, 0.03), LINEN_DARK, 0.0)
	# 分层皮甲：胸甲 / 腹甲 / 背甲 + 浅色甲片边缘 + 缝线 + 铆钉
	b.add_box(Vector3(0.0, 0.245, 0.0), Vector3(0.380, 0.105, 0.320), LEATHER_DARK, 0.0)
	b.add_box(Vector3(0.0, 0.335, 0.0), Vector3(0.398, 0.095, 0.330), LEATHER_MID, 0.0)
	b.add_box(Vector3(0.0, 0.418, 0.0), Vector3(0.368, 0.085, 0.315), LEATHER_DARK, 0.0)
	b.add_ellipsoid(Vector3(0.0, 0.335, -0.145), Vector3(0.165, 0.062, 0.045), 5, 10, LEATHER_MID, LEATHER_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.335, 0.145), Vector3(0.16, 0.06, 0.04), 5, 10, LEATHER_DARK, LEATHER_DARK)
	b.add_box(Vector3(0.0, 0.287, -0.160), Vector3(0.26, 0.035, 0.035), LEATHER_LIGHT, 0.0)
	b.add_box(Vector3(0.0, 0.382, -0.165), Vector3(0.24, 0.032, 0.035), LEATHER_LIGHT, 0.0)
	for i in 5:
		var sx := -0.10 + float(i) * 0.05
		b.add_box(Vector3(sx, 0.246, -0.164), Vector3(0.028, 0.011, 0.014), BUCKLE, 0.0)
		b.add_box(Vector3(sx, 0.416, -0.160), Vector3(0.028, 0.011, 0.014), BUCKLE, 0.0)
	for sx in [-0.09, 0.0, 0.09]:
		b.add_ellipsoid(Vector3(float(sx), 0.335, -0.184), Vector3(0.018, 0.018, 0.014), 4, 6, BUCKLE, BAMBOO_DARK)
	for side in [-1.0, 1.0]:
		b.add_box(Vector3(0.172 * side, 0.335, -0.10), Vector3(0.018, 0.15, 0.012), BUCKLE, 0.0)
	# 斜跨胸背皮带（前后交叉）
	_add_oriented_bar(b, Vector3(-0.15, 0.49, -0.165), Vector3(0.17, 0.10, -0.155), 0.030, 0.012, LEATHER_DARK, Vector3(0.0, 0.0, -1.0))
	_add_oriented_bar(b, Vector3(0.15, 0.49, -0.172), Vector3(-0.17, 0.12, -0.162), 0.022, 0.010, LEATHER_LIGHT, Vector3(0.0, 0.0, -1.0))
	_add_oriented_bar(b, Vector3(-0.15, 0.49, 0.170), Vector3(0.17, 0.10, 0.162), 0.032, 0.012, LEATHER_DARK, Vector3(0.0, 0.0, 1.0))
	# 肩甲：圆润肩头 + 双层叠片 + 缝线 + 金属扣
	for side in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.245 * side, 0.485, 0.0), Vector3(0.110, 0.075, 0.122), 5, 8, LEATHER_MID, LEATHER_DARK)
		b.add_box(Vector3(0.275 * side, 0.475, 0.0), Vector3(0.20, 0.065, 0.25), LEATHER_MID, 0.0)
		b.add_box(Vector3(0.305 * side, 0.425, 0.0), Vector3(0.165, 0.06, 0.225), LEATHER_DARK, 0.0)
		b.add_box(Vector3(0.285 * side, 0.515, 0.0), Vector3(0.155, 0.03, 0.21), LEATHER_LIGHT, 0.0)
		b.add_box(Vector3(0.283 * side, 0.512, -0.105), Vector3(0.14, 0.012, 0.012), BUCKLE, 0.0)
		b.add_ellipsoid(Vector3(0.285 * side, 0.512, -0.118), Vector3(0.018, 0.018, 0.014), 4, 6, BUCKLE, BAMBOO_DARK)
	# 腰带 + 金属扣 + 腰侧皮囊 + 玉佩
	b.add_prism(Vector3(0.0, 0.09, 0.0), 0.208, 0.205, 0.085, 8, LEATHER_DARK, 0.0, false)
	b.add_box(Vector3(0.0, 0.105, -0.172), Vector3(0.095, 0.095, 0.035), BUCKLE, 0.0)
	b.add_box(Vector3(0.0, 0.105, -0.192), Vector3(0.045, 0.045, 0.02), BAMBOO_DARK, 0.0)
	b.add_box(Vector3(-0.190, 0.03, -0.105), Vector3(0.10, 0.13, 0.075), LEATHER_MID, 0.0)
	b.add_box(Vector3(-0.190, 0.075, -0.145), Vector3(0.105, 0.045, 0.02), LEATHER_LIGHT, 0.0)
	b.add_ellipsoid(Vector3(0.180, 0.03, -0.135), Vector3(0.032, 0.045, 0.022), 4, 6, JADE, Color(0.24, 0.46, 0.38))
	b.add_box(Vector3(0.180, 0.098, -0.135), Vector3(0.02, 0.07, 0.02), CINNABAR, 0.0)
	# 朱砂腰带
	b.add_prism(Vector3(0.0, 0.155, 0.0), 0.209, 0.206, 0.038, 8, CINNABAR, 0.0, false)
	b.add_box(Vector3(0.0, 0.155, -0.172), Vector3(0.10, 0.04, 0.03), CINNABAR_DARK, 0.0)
	# 兜帽披肩：肩头与后背上的斗篷领 / 披肩布料
	_add_cloth_panel(b, -0.27, 0.27, 0.50, 0.20, 0.09, 0.20, 6, 3, CLOAK, CLOAK_DARK, 0.022)
	b.add_ellipsoid(Vector3(-0.235, 0.47, 0.055), Vector3(0.135, 0.08, 0.175), 5, 8, CLOAK, CLOAK_DARK)
	b.add_ellipsoid(Vector3(0.235, 0.47, 0.055), Vector3(0.135, 0.08, 0.175), 5, 8, CLOAK, CLOAK_DARK)
	# 靛青围巾 / 领巾（绕颈 + 前垂）
	b.add_prism(Vector3(0.0, 0.475, 0.0), 0.172, 0.150, 0.115, 9, INDIGO, 0.2, false)
	b.add_box(Vector3(-0.105, 0.37, -0.150), Vector3(0.09, 0.22, 0.05), INDIGO_DARK, 0.2)
	b.add_box(Vector3(-0.115, 0.245, -0.145), Vector3(0.07, 0.11, 0.04), INDIGO, 0.15)
	b.add_box(Vector3(-0.10, 0.50, -0.145), Vector3(0.09, 0.04, 0.035), INDIGO, 0.2)
	# 行囊斜挎背带（从右肩到左腰）
	_add_oriented_bar(b, Vector3(-0.16, 0.47, 0.168), Vector3(0.20, 0.12, 0.168), 0.028, 0.012, LEATHER_DARK, Vector3(0.0, 0.0, 1.0))
	_attach(_torso, b, "TorsoMesh")

func _build_basket_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 右后腰小竹篓行囊：缩小体量给背后长剑让位（保留 BasketMesh 节点）
	var bx := 0.278
	var bz := 0.17
	b.add_box(Vector3(bx, 0.005, bz), Vector3(0.17, 0.16, 0.13), BAMBOO_DARK, 0.0)
	b.add_box(Vector3(bx, 0.11, bz), Vector3(0.185, 0.12, 0.145), BAMBOO_DARK, 0.0)
	# 横向竹箍
	for y in [0.0, 0.06, 0.12, 0.18]:
		b.add_box(Vector3(bx, float(y), bz), Vector3(0.198, 0.022, 0.158), BAMBOO_LIGHT, 0.0)
	# 背面纵向竹条
	for x in [-0.06, 0.0, 0.06]:
		b.add_box(Vector3(bx + float(x), 0.08, bz + 0.075), Vector3(0.022, 0.18, 0.018), BAMBOO, 0.0)
	# 篓口 + 卷布 + 挂带
	b.add_box(Vector3(bx, 0.20, bz), Vector3(0.20, 0.035, 0.16), BAMBOO_LIGHT, 0.0)
	b.add_prism(Vector3(bx - 0.03, 0.24, bz), 0.05, 0.05, 0.16, 7, LINEN, 0.0, true)
	b.add_box(Vector3(bx, 0.16, bz - 0.085), Vector3(0.04, 0.18, 0.02), LEATHER_LIGHT, 0.0)
	# 侧挂葫芦水壶
	b.add_prism(Vector3(bx - 0.13, 0.01, bz + 0.02), 0.052, 0.038, 0.09, 7, BAMBOO_LIGHT, 0.0, true)
	b.add_prism(Vector3(bx - 0.13, 0.10, bz + 0.02), 0.036, 0.026, 0.06, 7, BAMBOO, 0.0, true)
	_attach(_torso, b, "BasketMesh")


func _build_sword() -> void:
	var b := LowPolyBuilder.new()
	# 背后斜挎长剑：剑鞘自左腰斜向右肩，剑柄高出右肩（参考图 3 冒险者）
	var tip := Vector3(-0.235, -0.12, 0.30)
	var guard := Vector3(0.195, 0.565, 0.295)
	var face := Vector3(0.0, 0.0, 1.0)
	# 剑鞘：深色皮革包覆 + 金属鞘口 / 鞘尾
	_add_oriented_bar(b, tip, guard, 0.040, 0.022, LEATHER_DARK, face)
	_add_oriented_bar(b, tip, tip.lerp(guard, 0.12), 0.047, 0.026, BUCKLE, face)
	_add_oriented_bar(b, tip.lerp(guard, 0.9), guard, 0.049, 0.028, BUCKLE, face)
	# 鞘上两道皮箍
	for t in [0.32, 0.68]:
		var c := tip.lerp(guard, float(t))
		_add_oriented_bar(b, c - Vector3(0.035, 0.0, 0.0), c + Vector3(0.035, 0.025, 0.0), 0.056, 0.031, LEATHER_LIGHT, face)
	# 护手（横向，垂直于剑身）
	var guard_side := Vector3(0.105, -0.056, 0.0)
	_add_oriented_bar(b, guard - guard_side, guard + guard_side, 0.021, 0.026, BUCKLE, face)
	# 剑柄 + 缠皮纹 + 圆头
	var grip_end := guard + Vector3(0.078, 0.16, 0.0)
	_add_oriented_bar(b, guard, grip_end, 0.022, 0.020, LEATHER_MID, face)
	for i in 3:
		var gp := guard.lerp(grip_end, 0.22 + float(i) * 0.24)
		_add_oriented_bar(b, gp - Vector3(0.028, 0.0, 0.0), gp + Vector3(0.028, 0.0, 0.0), 0.014, 0.027, LEATHER_LIGHT, face)
	b.add_ellipsoid(grip_end + Vector3(0.006, 0.02, 0.0), Vector3(0.034, 0.036, 0.032), 4, 7, BUCKLE, BAMBOO_DARK)
	# 剑鞘固定皮带
	_add_oriented_bar(b, Vector3(-0.12, 0.47, 0.26), Vector3(0.10, 0.30, 0.285), 0.020, 0.010, LEATHER_DARK, face)
	_attach(_torso, b, "SwordMesh")


func _add_oriented_bar(b: LowPolyBuilder, a: Vector3, c: Vector3, half_w: float, half_t: float, color: Color, face_ref: Vector3) -> void:
	var axis := c - a
	if axis.length_squared() < 0.000001:
		return
	var dir := axis.normalized()
	var side := dir.cross(face_ref)
	if side.length_squared() < 0.000001:
		side = dir.cross(Vector3(0.0, 1.0, 0.0))
	side = side.normalized()
	var thick := side.cross(dir).normalized()
	var hw := side * half_w
	var ht := thick * half_t
	var p := [
		a - hw - ht, a + hw - ht, a + hw + ht, a - hw + ht,
		c - hw - ht, c + hw - ht, c + hw + ht, c - hw + ht,
	]
	var faces := [
		[0, 1, 2, 3, -thick], [5, 4, 7, 6, thick], [4, 0, 3, 7, -side],
		[1, 5, 6, 2, side], [3, 2, 6, 7, dir], [4, 5, 1, 0, -dir],
	]
	for f in faces:
		var out: Vector3 = f[4]
		b.add_quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], color, out)

func _build_sash_and_cape() -> void:
	# 连帽斗篷：从肩头披到膝上、盖住后背，分两节节点摆动（保留 CapePivot1/2 节点名）
	_cape_1 = Node3D.new()
	_cape_1.name = "CapePivot1"
	_cape_1.position = Vector3(0.0, 0.46, 0.16)
	_torso.add_child(_cape_1)
	var cb := LowPolyBuilder.new()
	_add_cloth_panel(cb, -0.27, 0.27, 0.02, -0.50, 0.04, 0.075, 7, 5, CLOAK, CLOAK_DARK, 0.030)
	# 斗篷领口 / 肩线包边（皮革）
	cb.add_box(Vector3(0.0, 0.015, 0.04), Vector3(0.56, 0.055, 0.07), LEATHER_DARK, 0.0)
	# 下摆做旧布边
	cb.add_box(Vector3(0.0, -0.495, 0.075), Vector3(0.55, 0.035, 0.028), LINEN_DARK, 0.0)
	_attach(_cape_1, cb, "CapeMesh1")
	_cape_2 = Node3D.new()
	_cape_2.name = "CapePivot2"
	_cape_2.position = Vector3(0.0, -0.50, 0.0)
	_cape_1.add_child(_cape_2)
	var cb2 := LowPolyBuilder.new()
	_add_cloth_panel(cb2, -0.29, 0.29, 0.02, -0.39, 0.0, 0.04, 7, 4, CLOAK_DARK, CLOAK, 0.026)
	# 破损下摆：几处不等长布条
	for i in 5:
		var x := -0.22 + float(i) * 0.11
		cb2.add_box(Vector3(x, -0.405 - 0.02 * float(i % 2), 0.04), Vector3(0.085, 0.10 + 0.035 * float(i % 2), 0.024), CLOAK_DARK if i % 2 == 0 else CLOAK, 0.0)
	_attach(_cape_2, cb2, "CapeMesh2")

	# 左侧腰带垂布（两节摆动），色调改深
	_sash_pivot = Node3D.new()
	_sash_pivot.name = "SashPivot"
	_sash_pivot.position = Vector3(0.19, 0.14, -0.06)
	_torso.add_child(_sash_pivot)
	var sb := LowPolyBuilder.new()
	sb.add_box(Vector3(0.0, -0.16, 0.0), Vector3(0.085, 0.34, 0.055), CINNABAR_DARK, 0.0)
	sb.add_box(Vector3(0.01, -0.345, 0.0), Vector3(0.07, 0.09, 0.05), CINNABAR, 0.0)
	sb.add_box(Vector3(0.015, -0.40, 0.0), Vector3(0.04, 0.07, 0.03), OCHRE_HEM, 0.0)
	_attach(_sash_pivot, sb, "SashMesh")

## 带布褶起伏的分片布料网格（披风 / 垂布）：逐顶点渐变 + 波浪褶皱。
func _add_cloth_panel(b: LowPolyBuilder, x_left: float, x_right: float, y_top: float, y_bottom: float, z_top: float, z_bottom: float, cols: int, rows: int, col_top: Color, col_bottom: Color, fold: float) -> void:
	for r in rows:
		var v0 := float(r) / float(rows)
		var v1 := float(r + 1) / float(rows)
		var y0 := lerpf(y_top, y_bottom, v0)
		var y1 := lerpf(y_top, y_bottom, v1)
		var taper0 := 1.0 + 0.10 * v0
		var taper1 := 1.0 + 0.10 * v1
		var cx := (x_left + x_right) * 0.5
		var half_w0 := (x_right - x_left) * 0.5 * taper0
		var half_w1 := (x_right - x_left) * 0.5 * taper1
		for c in cols:
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var a := Vector3(cx + lerpf(-half_w0, half_w0, u0), y0, lerpf(z_top, z_bottom, v0) + sin(u0 * PI * 3.0 + v0 * 2.0) * fold)
			var d := Vector3(cx + lerpf(-half_w0, half_w0, u1), y0, lerpf(z_top, z_bottom, v0) + sin(u1 * PI * 3.0 + v0 * 2.0) * fold)
			var e := Vector3(cx + lerpf(-half_w1, half_w1, u1), y1, lerpf(z_top, z_bottom, v1) + sin(u1 * PI * 3.0 + v1 * 2.0) * fold)
			var f := Vector3(cx + lerpf(-half_w1, half_w1, u0), y1, lerpf(z_top, z_bottom, v1) + sin(u0 * PI * 3.0 + v1 * 2.0) * fold)
			var c0 := col_top.lerp(col_bottom, v0) * (0.94 + 0.12 * absf(sin(u0 * PI * 3.0)))
			var c1 := col_top.lerp(col_bottom, v0) * (0.94 + 0.12 * absf(sin(u1 * PI * 3.0)))
			var c2 := col_top.lerp(col_bottom, v1) * (0.94 + 0.12 * absf(sin(u1 * PI * 3.0)))
			var c3 := col_top.lerp(col_bottom, v1) * (0.94 + 0.12 * absf(sin(u0 * PI * 3.0)))
			c0.a = 1.0
			c1.a = 1.0
			c2.a = 1.0
			c3.a = 1.0
			b.add_quad_colors(a, d, e, f, c0, c1, c2, c3, Vector3(0.2, 0.2, 1.0))


func _build_head_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 脖子 + 头 + 下颌 + 鼻 / 耳（圆润椭球）
	b.add_prism(Vector3(0.0, -0.04, 0.0), 0.075, 0.070, 0.12, 9, SKIN_DARK, 0.0, false)
	b.add_ellipsoid(Vector3(0.0, 0.125, 0.0), Vector3(0.122, 0.146, 0.118), 8, 12, SKIN, SKIN_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.022, -0.008), Vector3(0.088, 0.062, 0.086), 5, 9, SKIN, SKIN_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.10, -0.122), Vector3(0.027, 0.042, 0.034), 4, 7, SKIN, SKIN_DARK)
	for side: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.124 * side, 0.112, 0.005), Vector3(0.022, 0.045, 0.032), 4, 7, SKIN, SKIN_DARK)
	# 头发：额前碎发 + 后脑（藏在兜帽内）
	b.add_ellipsoid(Vector3(0.0, 0.205, 0.020), Vector3(0.126, 0.095, 0.122), 6, 10, HAIR, HAIR)
	b.add_ellipsoid(Vector3(0.0, 0.10, 0.118), Vector3(0.11, 0.12, 0.045), 5, 9, HAIR, HAIR)
	for side: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.114 * side, 0.11, 0.03), Vector3(0.028, 0.15, 0.17), HAIR, 0.0)
	# 五官（正面 -Z，细眉细眼）
	b.add_ellipsoid(Vector3(-0.052, 0.132, -0.112), Vector3(0.024, 0.015, 0.012), 3, 6, HAIR, HAIR)
	b.add_ellipsoid(Vector3(0.052, 0.132, -0.112), Vector3(0.024, 0.015, 0.012), 3, 6, HAIR, HAIR)
	b.add_box(Vector3(-0.055, 0.163, -0.114), Vector3(0.046, 0.011, 0.014), HAIR, 0.0)
	b.add_box(Vector3(0.055, 0.163, -0.114), Vector3(0.046, 0.011, 0.014), HAIR, 0.0)
	b.add_box(Vector3(0.0, 0.042, -0.112), Vector3(0.056, 0.015, 0.022), Color(0.44, 0.22, 0.17), 0.0)
	# 连帽斗篷兜帽：头顶 / 后脑的深苔绿布壳（露出脸部）
	b.add_ellipsoid(Vector3(0.0, 0.225, 0.030), Vector3(0.158, 0.125, 0.165), 6, 12, CLOAK_LIGHT, CLOAK_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.135, 0.085), Vector3(0.155, 0.17, 0.085), 6, 10, CLOAK, CLOAK_DARK)
	# 两侧护耳布片，包住脸颊侧后
	for side: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.118 * side, 0.12, 0.045), Vector3(0.052, 0.135, 0.105), 5, 8, CLOAK, CLOAK_DARK)
		b.add_box(Vector3(0.108 * side, 0.07, -0.045), Vector3(0.035, 0.14, 0.075), CLOAK_DARK, 0.0)
	# 额前帽檐（压住头发但不遮眼）
	b.add_prism(Vector3(0.0, 0.225, 0.0), 0.150, 0.142, 0.045, 12, CLOAK_LIGHT, 0.0, false)
	b.add_box(Vector3(0.0, 0.268, -0.075), Vector3(0.22, 0.035, 0.07), CLOAK, 0.0)
	# 兜帽尖（背后自然垂下）+ 帽缘皮革包边
	b.add_ellipsoid(Vector3(0.0, 0.225, 0.16), Vector3(0.075, 0.11, 0.085), 5, 8, CLOAK, CLOAK_DARK)
	b.add_prism(Vector3(0.0, 0.292, 0.02), 0.118, 0.100, 0.030, 12, LEATHER_DARK, 0.0, false)
	_attach(_head_pivot, b, "HeadMesh")

	# 兜帽侧边的小挂饰（保留 HatTasselPivot 节点与摆动动画）
	_hat_tassel = Node3D.new()
	_hat_tassel.name = "HatTasselPivot"
	_hat_tassel.position = Vector3(0.135, 0.06, 0.05)
	_head_pivot.add_child(_hat_tassel)
	var hb := LowPolyBuilder.new()
	hb.add_ellipsoid(Vector3(0.0, 0.0, 0.0), Vector3(0.028, 0.028, 0.028), 4, 6, BUCKLE, BAMBOO_DARK)
	for i in 2:
		hb.add_box(Vector3(0.012 + float(i) * 0.012, -0.055 - float(i) * 0.02, 0.0), Vector3(0.02, 0.09, 0.02), CINNABAR_DARK, 0.0)
	_attach(_hat_tassel, hb, "HatTasselMesh")

## 斗笠锥面环段：逐段竹青 / 竹黄交错，形成编织格纹。
func _add_hat_band(b: LowPolyBuilder, y0: float, r0: float, r1: float, height: float, segments: int, col_a: Color, col_b: Color) -> void:
	var y1 := y0 + height
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var p0 := Vector3(0.0, y0, 0.0) + d0 * r0
		var p1 := Vector3(0.0, y0, 0.0) + d1 * r0
		var p2 := Vector3(0.0, y1, 0.0) + d1 * r1
		var p3 := Vector3(0.0, y1, 0.0) + d0 * r1
		var col: Color = col_a if (i % 2) == 0 else col_b
		var shade := 0.90 + 0.10 * (0.5 + 0.5 * sin(float(i + i % 3) * 1.7))
		var sc := Color(col.r * shade, col.g * shade, col.b * shade)
		var outward := (d0 + d1).normalized() + Vector3(0.0, 0.45, 0.0)
		b.add_quad(p0, p1, p2, p3, sc, outward)


func _add_hat_rib(b: LowPolyBuilder, angle: float, color: Color) -> void:
	var d := Vector3(cos(angle), 0.0, sin(angle))
	var side := Vector3(-d.z, 0.0, d.x) * 0.018
	# 帽面从顶到底：半径 0.06@y0.595 → 0.61@y0.286，沿表面略抬高
	var heights := [
		[0.055, 0.602], [0.20, 0.545], [0.385, 0.445], [0.61, 0.315],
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
	b.add_prism(Vector3(0.0, -0.58, 0.0), 0.032, 0.026, 1.92, 6, WOOD, 0.0, false)
	# 握把缠皮 + 箍环
	b.add_prism(Vector3(0.0, -0.10, 0.0), 0.042, 0.042, 0.15, 6, LEATHER_LIGHT, 0.0, false)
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
	_cape_1.rotation.x = -(0.035 + 0.14 * w + 0.20 * r) - flutter - stride_sway * 0.6
	_cape_1.rotation.z = sin(_time * 1.3 + 0.7) * 0.035 + sin(_walk_phase) * 0.025 * w
	_cape_2.rotation.x = -(0.03 + 0.14 * w + 0.18 * r) - sin(_time * 2.1 + 1.1) * 0.06 - sin(_walk_phase * 2.0 - 0.8) * 0.10 * w
	_cape_2.rotation.z = sin(_time * 1.5 + 0.4) * 0.05 + sin(_walk_phase + 0.6) * 0.03 * w
	_sash_pivot.rotation.x = 0.10 + 0.16 * w + sin(_time * 2.0 + 0.5) * 0.10 + sin(_walk_phase * 2.0 + 0.4) * 0.16 * w
	_sash_pivot.rotation.z = 0.12 + sin(_time * 1.6) * 0.06 + 0.08 * w
	_spear_tassel.rotation.x = 0.10 + 0.26 * w + sin(_time * 2.4) * 0.10 + sin(_walk_phase * 2.0) * 0.13 * w
	_spear_tassel.rotation.z = sin(_time * 2.0 + 0.6) * 0.10
	_hat_tassel.rotation.x = sin(_time * 2.2 + 0.3) * 0.14 + 0.12 * w
	_hat_tassel.rotation.z = sin(_time * 1.8 + 0.9) * 0.08 + 0.05 * w
