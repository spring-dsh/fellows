class_name ResourceVisuals
extends RefCounted

## 六类资源点的程序化低模占位模型（共享网格 + 顶点色材质）。
## 桂树用金黄树冠与小桂果与原有 190 棵绿色视觉树区分；其余按类型做成
## 石块、葛麻草丛、祝余、燧石、铜矿露头。

static var _mesh_cache: Dictionary = {}
static var _material: StandardMaterial3D


static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = false
		_material.roughness = 0.95
		_material.metallic = 0.0
		_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material


static func get_mesh(type_id: String) -> ArrayMesh:
	if not _mesh_cache.has(type_id):
		_mesh_cache[type_id] = _build_mesh(type_id)
	return _mesh_cache[type_id] as ArrayMesh


static func _build_mesh(type_id: String) -> ArrayMesh:
	var builder := LowPolyBuilder.new()
	match type_id:
		"gui_tree":
			_build_gui_tree(builder)
		"stone":
			_build_stone(builder)
		"ramie":
			_build_ramie(builder)
		"zhuyu":
			_build_zhuyu(builder)
		"flint":
			_build_flint(builder)
		"copper":
			_build_copper(builder)
		_:
			builder.add_box(Vector3(0.0, 0.4, 0.0), Vector3(0.6, 0.8, 0.6), Color(0.8, 0.3, 0.8))
	return builder.commit()


static func _build_gui_tree(b: LowPolyBuilder) -> void:
	var trunk := Color(0.36, 0.23, 0.14)
	var leaf_dark := Color(0.52, 0.60, 0.22)
	var leaf_mid := Color(0.68, 0.70, 0.27)
	var leaf_light := Color(0.84, 0.77, 0.34)
	var fruit := Color(0.98, 0.62, 0.16)
	b.add_prism(Vector3.ZERO, 0.42, 0.26, 3.0, 6, trunk, 0.0, false)
	b.add_cone(Vector3(0.0, 1.8, 0.0), 2.9, 3.6, 6, leaf_dark, 0.0)
	b.add_cone(Vector3(0.0, 3.5, 0.0), 2.2, 3.4, 6, leaf_mid, 0.45)
	b.add_cone(Vector3(0.0, 5.0, 0.0), 1.5, 3.2, 6, leaf_light, 0.9)
	# 桂果点缀，方便与普通视觉树区分
	var fruits := [
		Vector3(1.1, 2.6, 0.8),
		Vector3(-1.2, 2.4, 0.3),
		Vector3(0.4, 3.1, -1.1),
		Vector3(-0.7, 4.1, 0.9),
		Vector3(0.9, 4.5, -0.5),
	]
	for pos in fruits:
		b.add_box(pos, Vector3(0.3, 0.3, 0.3), fruit, 0.4)


static func _build_stone(b: LowPolyBuilder) -> void:
	var gray := Color(0.62, 0.64, 0.66)
	var dark := Color(0.46, 0.49, 0.52)
	var light := Color(0.76, 0.77, 0.76)
	b.add_box(Vector3(0.0, 0.32, 0.0), Vector3(1.5, 0.9, 1.15), gray, 0.22)
	b.add_box(Vector3(0.55, 0.22, 0.35), Vector3(0.75, 0.54, 0.65), dark, 0.75)
	b.add_box(Vector3(-0.48, 0.18, 0.22), Vector3(0.6, 0.42, 0.5), light, -0.35)
	b.add_box(Vector3(-0.05, 0.76, -0.1), Vector3(0.55, 0.32, 0.5), light, 0.5)


static func _build_ramie(b: LowPolyBuilder) -> void:
	var stalk := Color(0.72, 0.80, 0.42)
	var leaf := Color(0.42, 0.66, 0.28)
	var leaf_light := Color(0.58, 0.76, 0.34)
	var offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.28, 0.0, 0.12),
		Vector3(-0.26, 0.0, 0.16),
		Vector3(0.1, 0.0, -0.28),
		Vector3(-0.16, 0.0, -0.22),
		Vector3(0.36, 0.0, -0.12),
		Vector3(-0.38, 0.0, 0.0),
		Vector3(0.05, 0.0, 0.34),
	]
	for i in offsets.size():
		var o: Vector3 = offsets[i]
		var h := 1.0 + float(i % 3) * 0.22
		var col: Color = leaf if i % 2 == 0 else leaf_light
		b.add_cone(o, 0.22, h, 5, col, float(i) * 0.7)
		b.add_cone(o, 0.06, h + 0.35, 4, stalk, float(i) * 0.4)


static func _build_zhuyu(b: LowPolyBuilder) -> void:
	var leaf := Color(0.24, 0.74, 0.36)
	var leaf_light := Color(0.45, 0.86, 0.42)
	var flower := Color(0.98, 0.92, 0.52)
	var offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.24, 0.0, 0.1),
		Vector3(-0.22, 0.0, 0.14),
		Vector3(0.08, 0.0, -0.24),
		Vector3(-0.14, 0.0, -0.18),
		Vector3(0.32, 0.0, -0.05),
	]
	for i in offsets.size():
		var o: Vector3 = offsets[i]
		var h := 0.5 + float(i % 3) * 0.12
		var col: Color = leaf if i % 2 == 0 else leaf_light
		b.add_cone(o, 0.16, h, 5, col, float(i) * 0.6)
	b.add_box(Vector3(0.0, 0.62, 0.0), Vector3(0.14, 0.22, 0.14), flower, 0.3)
	b.add_box(Vector3(0.26, 0.52, 0.12), Vector3(0.12, 0.18, 0.12), flower, 0.8)


static func _build_flint(b: LowPolyBuilder) -> void:
	var dark := Color(0.23, 0.26, 0.31)
	var mid := Color(0.34, 0.38, 0.44)
	var edge := Color(0.48, 0.52, 0.58)
	b.add_box(Vector3(0.0, 0.14, 0.0), Vector3(0.7, 0.28, 0.55), mid, 0.3)
	b.add_box(Vector3(0.25, 0.24, 0.12), Vector3(0.4, 0.42, 0.32), dark, 0.9)
	b.add_box(Vector3(-0.22, 0.28, -0.08), Vector3(0.32, 0.5, 0.38), mid, -0.4)
	b.add_box(Vector3(0.02, 0.36, -0.18), Vector3(0.22, 0.42, 0.22), edge, 0.15)


static func _build_copper(b: LowPolyBuilder) -> void:
	var rock := Color(0.33, 0.35, 0.38)
	var rock_light := Color(0.44, 0.46, 0.48)
	var copper := Color(0.80, 0.45, 0.20)
	var copper_light := Color(0.95, 0.62, 0.28)
	b.add_box(Vector3(0.0, 0.55, 0.0), Vector3(1.9, 1.1, 1.5), rock, 0.25)
	b.add_box(Vector3(0.5, 0.85, 0.25), Vector3(0.9, 0.8, 0.8), rock_light, 0.75)
	b.add_box(Vector3(-0.35, 0.45, 0.55), Vector3(0.8, 0.6, 0.55), rock, -0.35)
	b.add_box(Vector3(0.45, 1.02, 0.4), Vector3(0.42, 0.42, 0.36), copper, 0.4)
	b.add_box(Vector3(-0.55, 0.78, 0.42), Vector3(0.36, 0.36, 0.34), copper_light, 0.9)
	b.add_box(Vector3(0.05, 1.25, -0.25), Vector3(0.38, 0.3, 0.38), copper, 0.1)
	b.add_box(Vector3(-0.2, 0.5, 0.72), Vector3(0.28, 0.32, 0.25), copper_light, 0.6)
