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
		return FoliageVisuals.get_forest_material()
	if type_id == "ramie" or type_id == "zhuyu":
		return FoliageVisuals.get_grass_material(0.045)
	if type_id == "stone" or type_id == "flint" or type_id == "copper":
		# 石块 / 燧石 / 铜矿露头统一套 rock_moss 贴图（世界空间三平面采样）
		return RockMaterial.get_material()
	return get_material()


static func get_mesh(type_id: String) -> ArrayMesh:
	if not _mesh_cache.has(type_id):
		_mesh_cache[type_id] = _build_mesh(type_id)
	return _mesh_cache[type_id] as ArrayMesh


## 铜矿露头的发光矿脉 / 晶簇（独立 Mesh，配合 GlowMaterial 自发光 + glow）。
static func get_copper_glow_mesh() -> ArrayMesh:
	if not _mesh_cache.has("copper_glow"):
		_mesh_cache["copper_glow"] = _build_copper_glow()
	return _mesh_cache["copper_glow"] as ArrayMesh


static func _build_copper_glow() -> ArrayMesh:
	var b := LowPolyBuilder.new()
	var vein := Color(0.24, 0.86, 1.0)
	var vein_soft := Color(0.42, 0.92, 1.0)
	# 贴着矿石表面的青蓝矿脉（细长自发光条）
	b.add_box(Vector3(0.12, 0.93, -0.78), Vector3(1.15, 0.09, 0.07), vein, 0.38)
	b.add_box(Vector3(-0.48, 0.72, -0.72), Vector3(0.62, 0.075, 0.07), vein_soft, -0.52)
	b.add_box(Vector3(0.55, 0.80, -0.72), Vector3(0.07, 0.72, 0.075), vein, 0.18)
	b.add_box(Vector3(0.97, 0.95, 0.15), Vector3(0.075, 0.86, 0.07), vein_soft, -0.2)
	b.add_box(Vector3(-0.98, 0.80, 0.15), Vector3(0.075, 0.7, 0.07), vein, 0.3)
	b.add_box(Vector3(0.05, 1.42, -0.42), Vector3(0.85, 0.075, 0.07), vein_soft, 0.15)
	# 石缝晶簇（青蓝晶柱）
	var crystals := [
		[Vector3(0.35, 1.18, -0.25), 0.085, 0.52, 0.3],
		[Vector3(-0.28, 1.05, -0.15), 0.07, 0.42, 1.0],
		[Vector3(0.72, 1.10, 0.35), 0.075, 0.46, 0.6],
		[Vector3(-0.62, 0.92, 0.38), 0.065, 0.38, 1.4],
		[Vector3(0.0, 0.60, -0.85), 0.065, 0.34, 0.8],
	]
	for c in crystals:
		var cp: Vector3 = c[0]
		var cr: float = c[1]
		var ch: float = c[2]
		b.add_prism(cp, cr, cr * 0.32, ch, 5, vein if int(float(c[3]) * 10.0) % 2 == 0 else vein_soft, float(c[3]), true)
	var mesh := b.commit()
	return mesh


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
	var gray := Color(0.52, 0.55, 0.55)
	var dark := Color(0.38, 0.42, 0.42)
	var light := Color(0.64, 0.66, 0.63)
	b.add_ellipsoid(Vector3(0.0, 0.38, 0.0), Vector3(0.82, 0.46, 0.66), 5, 8, gray, dark)
	b.add_ellipsoid(Vector3(0.56, 0.24, 0.34), Vector3(0.42, 0.28, 0.38), 4, 7, light, dark)
	b.add_ellipsoid(Vector3(-0.48, 0.20, 0.22), Vector3(0.34, 0.22, 0.30), 4, 7, gray, dark)
	b.add_ellipsoid(Vector3(-0.05, 0.70, -0.1), Vector3(0.34, 0.24, 0.30), 4, 7, light, gray)


static func _build_ramie(b: LowPolyBuilder) -> void:
	# 葛麻：几根细茎 + 成簇宽叶卡片（与草丛同一套程序化叶卡图集），不再像高挑的芦苇尖刺。
	var stalk := FoliageVisuals._s(Color(0.50, 0.60, 0.34))
	var leaf_dark := Color(0.22, 0.40, 0.20)
	var leaf_mid := Color(0.34, 0.52, 0.25)
	var leaf_light := Color(0.52, 0.64, 0.32)
	var offsets := [Vector2(0.0, 0.0), Vector2(0.24, 0.10), Vector2(-0.22, 0.14), Vector2(0.08, -0.24)]
	for i in offsets.size():
		var o: Vector2 = offsets[i]
		var h := 0.62 + float(i % 2) * 0.18
		b.add_prism(Vector3(o.x, 0.0, o.y), 0.038, 0.022, h, 5, stalk, float(i) * 0.5, false)
	# 5 张交错的宽叶卡，形成低矮蓬松的一丛
	FoliageVisuals._add_cross_cards(b, Vector3(0.0, 0.42, 0.0), 0.78, 0.66, 0.3, 0.14,
		FoliageVisuals._shade(leaf_dark, 0.86), FoliageVisuals._shade(leaf_mid, 1.04), ProceduralTextures.RECT_BROAD, 2)
	FoliageVisuals._add_cross_cards(b, Vector3(0.06, 0.62, 0.04), 0.66, 0.58, 1.35, 0.10,
		FoliageVisuals._shade(leaf_mid, 0.88), FoliageVisuals._shade(leaf_light, 1.06), ProceduralTextures.RECT_BROAD_B, 2)
	FoliageVisuals._add_card(b, Vector3(-0.10, 0.72, -0.02), 0.52, 0.44, 2.2, 0.18, 0.15,
		FoliageVisuals._shade(leaf_mid, 0.90), FoliageVisuals._shade(leaf_light, 1.08), ProceduralTextures.RECT_BROAD)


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
	# 苔石包裹的铜矿露头：圆润多块岩体组合 + 顶部苔盖 + 小碎石（矿脉在 GlowVeins 独立网格）
	var rock := Color(0.36, 0.40, 0.41)
	var rock_light := Color(0.48, 0.51, 0.49)
	var rock_dark := Color(0.27, 0.31, 0.32)
	var moss_col := Color(0.16, 0.28, 0.16)
	var moss_dark := Color(0.09, 0.18, 0.11)
	b.add_ellipsoid(Vector3(0.0, 0.42, 0.0), Vector3(1.02, 0.56, 0.86), 6, 9, rock_light, rock_dark, 0.25)
	b.add_ellipsoid(Vector3(0.55, 0.44, 0.20), Vector3(0.66, 0.62, 0.58), 5, 8, rock, rock_dark, 0.75)
	b.add_ellipsoid(Vector3(-0.52, 0.34, 0.32), Vector3(0.58, 0.46, 0.52), 5, 8, rock_light.lerp(rock, 0.5), rock_dark, -0.35)
	b.add_ellipsoid(Vector3(0.06, 1.00, -0.16), Vector3(0.64, 0.40, 0.55), 5, 8, rock_light, rock_dark, 0.15)
	b.add_ellipsoid(Vector3(0.40, 0.22, -0.56), Vector3(0.44, 0.28, 0.38), 4, 7, rock, rock_dark, 0.6)
	b.add_ellipsoid(Vector3(-0.46, 0.56, 0.28), Vector3(0.36, 0.30, 0.32), 4, 7, rock_light, rock_dark, 0.9)
	# 顶部苔盖
	b.add_ellipsoid(Vector3(-0.05, 0.88, 0.04), Vector3(0.58, 0.11, 0.48), 3, 8, moss_col, moss_dark, 0.4)
	b.add_ellipsoid(Vector3(0.44, 0.66, 0.16), Vector3(0.30, 0.08, 0.26), 3, 7, moss_col, moss_dark, 1.1)
	# 底部碎石
	b.add_ellipsoid(Vector3(0.92, 0.12, -0.32), Vector3(0.24, 0.16, 0.22), 4, 6, rock, rock_dark, 0.2)
	b.add_ellipsoid(Vector3(-0.86, 0.10, -0.28), Vector3(0.20, 0.14, 0.18), 4, 6, rock_light, rock_dark, 0.7)
