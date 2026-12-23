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


## 按类型取材质：可砍桂树使用叶卡植被 Shader（alpha 叶卡），其余资源沿用顶点色材质。
static func get_material_for(type_id: String) -> Material:
	if type_id == "gui_tree":
		return FoliageVisuals.get_foliage_material()
	if type_id == "ramie" or type_id == "zhuyu":
		return FoliageVisuals.get_grass_material(0.045)
	return get_material()


static func get_mesh(type_id: String) -> ArrayMesh:
	if not _mesh_cache.has(type_id):
		_mesh_cache[type_id] = _build_mesh(type_id)
	return _mesh_cache[type_id] as ArrayMesh


static func _build_mesh(type_id: String) -> ArrayMesh:
	if type_id == "gui_tree":
		# 桂树与视觉树同一套团簇树形，树冠偏金黄 / 桂黄 + 橙红桂果，位置与采集逻辑不变。
		return FoliageVisuals.build_gui_tree_mesh()
	var builder := LowPolyBuilder.new()
	match type_id:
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


static func _build_stone(b: LowPolyBuilder) -> void:
	var gray := Color(0.62, 0.64, 0.66)
	var dark := Color(0.46, 0.49, 0.52)
	var light := Color(0.76, 0.77, 0.76)
	b.add_box(Vector3(0.0, 0.32, 0.0), Vector3(1.5, 0.9, 1.15), gray, 0.22)
	b.add_box(Vector3(0.55, 0.22, 0.35), Vector3(0.75, 0.54, 0.65), dark, 0.75)
	b.add_box(Vector3(-0.48, 0.18, 0.22), Vector3(0.6, 0.42, 0.5), light, -0.35)
	b.add_box(Vector3(-0.05, 0.76, -0.1), Vector3(0.55, 0.32, 0.5), light, 0.5)


static func _build_ramie(b: LowPolyBuilder) -> void:
	# 葛麻：细茎 + 高挑叶片卡片（与草丛同一套程序化叶卡图集），替代荧光尖锥。
	var stalk := FoliageVisuals._s(Color(0.52, 0.62, 0.34))
	var leaf_dark := Color(0.24, 0.42, 0.20)
	var leaf_light := Color(0.48, 0.62, 0.30)
	var offsets := [Vector2(0.0, 0.0), Vector2(0.28, 0.12), Vector2(-0.26, 0.16), Vector2(0.10, -0.28)]
	for i in offsets.size():
		var o: Vector2 = offsets[i]
		var h := 0.85 + float(i % 2) * 0.22
		b.add_prism(Vector3(o.x, 0.0, o.y), 0.045, 0.024, h, 5, stalk, float(i) * 0.5, false)
	for i in 3:
		var a := float(i) * 1.15 + 0.3
		FoliageVisuals._add_cross_cards(b, Vector3(0.0, 0.62 + 0.08 * float(i % 2), 0.0), 0.98, 1.15, a, 0.12,
			FoliageVisuals._shade(leaf_dark, 0.86), FoliageVisuals._shade(leaf_light, 1.02), ProceduralTextures.RECT_REED, 2)


static func _build_zhuyu(b: LowPolyBuilder) -> void:
	# 祝余：低矮叶卡草丛 + 淡金花穗。
	var leaf_dark := Color(0.22, 0.42, 0.22)
	var leaf_light := Color(0.46, 0.64, 0.32)
	var flower := Color(0.94, 0.88, 0.52)
	var flower_light := Color(1.0, 0.96, 0.68)
	var offsets := [Vector2(0.0, 0.0), Vector2(0.24, 0.10), Vector2(-0.22, 0.14)]
	for i in offsets.size():
		var o: Vector2 = offsets[i]
		b.add_prism(Vector3(o.x, 0.0, o.y), 0.04, 0.02, 0.42, 5, FoliageVisuals._s(Color(0.42, 0.54, 0.28)), float(i) * 0.6, false)
	for i in 2:
		FoliageVisuals._add_cross_cards(b, Vector3(0.0, 0.36, 0.05 * float(i)), 0.92, 0.68, float(i) * 1.3 + 0.2, 0.10,
			FoliageVisuals._shade(leaf_dark, 0.86), FoliageVisuals._shade(leaf_light, 1.02), ProceduralTextures.RECT_BROAD_B, 2)
	for i in 4:
		var p := Vector3([0.0, 0.26, -0.24, 0.16][i], 0.60 + 0.05 * float(i % 2), [0.0, 0.12, 0.12, -0.16][i])
		b.add_ellipsoid(p, Vector3(0.085, 0.12, 0.085), 4, 6, FoliageVisuals._s(flower_light), FoliageVisuals._s(flower), float(i) * 0.6)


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
