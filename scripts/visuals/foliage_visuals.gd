class_name FoliageVisuals
extends RefCounted

## 低模水墨风格的树木 / 草丛 / 小花程序化网格与材质。
## 全部使用顶点色 + 平面着色（无贴图、无外部资源包）；供地形节点与可砍桂树复用。

const FOLIAGE_SHADER_PATH := "res://scripts/visuals/foliage.gdshader"
const GRASS_SHADER_PATH := "res://scripts/visuals/grass_wind.gdshader"

static var _material_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func get_foliage_material() -> ShaderMaterial:
	if not _material_cache.has("foliage"):
		var mat := ShaderMaterial.new()
		mat.shader = load(FOLIAGE_SHADER_PATH)
		_material_cache["foliage"] = mat
	return _material_cache["foliage"] as ShaderMaterial


static func get_grass_material(sway_strength: float = 0.07) -> ShaderMaterial:
	var key := "grass_%d" % int(round(sway_strength * 1000.0))
	if not _material_cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load(GRASS_SHADER_PATH)
		mat.set_shader_parameter("sway_strength", sway_strength)
		_material_cache[key] = mat
	return _material_cache[key] as ShaderMaterial


static func _shade(color: Color, factor: float) -> Color:
	return Color(
		clampf(color.r * factor, 0.0, 1.0),
		clampf(color.g * factor, 0.0, 1.0),
		clampf(color.b * factor, 0.0, 1.0),
		color.a
	)


## 不规则低模团簇（上下双锥 + 轻微错位），用于阔叶 / 桂树 / 树冠。
static func _add_blob(b: LowPolyBuilder, center: Vector3, radius: float, height_top: float, height_bottom: float, segments: int, color: Color, yaw: float) -> void:
	var top := center + Vector3(0.0, height_top, 0.0)
	var bottom := center - Vector3(0.0, height_bottom, 0.0)
	for i in segments:
		var a0 := yaw + TAU * float(i) / float(segments)
		var a1 := yaw + TAU * float(i + 1) / float(segments)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var r0 := radius * (0.90 + 0.12 * sin(float(i) * 2.3 + yaw))
		var r1 := radius * (0.90 + 0.12 * sin(float(i + 1) * 2.3 + yaw))
		var y0 := 0.12 if (i % 2) == 0 else -0.10
		var y1 := 0.12 if ((i + 1) % 2) == 0 else -0.10
		var p0 := center + d0 * r0 + Vector3(0.0, y0, 0.0)
		var p1 := center + d1 * r1 + Vector3(0.0, y1, 0.0)
		var outward := (d0 + d1).normalized() + Vector3(0.0, 0.35, 0.0)
		var shade := 0.90 + 0.16 * (0.5 + 0.5 * sin(float(i) * 1.7 + yaw))
		var top_col := _shade(color, shade)
		b.add_triangle(p0, p1, top, top_col, outward)
		b.add_triangle(p1, p0, bottom, _shade(color, 0.74), Vector3(outward.x, -0.55, outward.z))


## 190 棵视觉树：variant 0 为三层锥形针叶树，variant 1 为多团簇阔叶树。
static func build_forest_tree_mesh(variant: int) -> ArrayMesh:
	var key := "forest_tree_%d" % variant
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var trunk_dark := Color(0.24, 0.17, 0.11)
	var trunk := Color(0.37, 0.27, 0.16)
	var trunk_light := Color(0.48, 0.35, 0.22)
	var leaf_deep := Color(0.07, 0.24, 0.18)
	var leaf_dark := Color(0.10, 0.32, 0.22)
	var leaf_mid := Color(0.16, 0.44, 0.28)
	var leaf_light := Color(0.27, 0.56, 0.33)
	var leaf_tip := Color(0.42, 0.68, 0.38)

	if variant == 0:
		# 树干（带根部外扩）
		b.add_prism(Vector3.ZERO, 0.56, 0.40, 0.36, 6, trunk_dark, 0.3, false)
		b.add_prism(Vector3(0.0, 0.30, 0.0), 0.40, 0.22, 2.55, 6, trunk, 0.0, false)
		# 侧枝
		b.add_box(Vector3(0.38, 2.25, 0.08), Vector3(0.95, 0.16, 0.16), trunk_light, 0.4)
		b.add_box(Vector3(-0.36, 2.45, -0.12), Vector3(0.85, 0.15, 0.15), trunk_light, -0.55)
		# 三层锥形树冠 + 侧向小团簇，打破对称
		b.add_cone(Vector3(0.0, 1.80, 0.0), 2.65, 3.25, 7, leaf_deep, 0.0)
		b.add_cone(Vector3(0.82, 1.65, 0.35), 1.55, 2.55, 6, leaf_dark, 0.6)
		b.add_cone(Vector3(-0.72, 1.85, -0.38), 1.40, 2.40, 6, leaf_mid, 1.1)
		b.add_cone(Vector3(0.0, 3.20, 0.0), 2.05, 3.15, 7, leaf_dark, 0.45)
		b.add_cone(Vector3(-0.42, 3.55, 0.30), 1.20, 2.30, 6, leaf_mid, 0.9)
		b.add_cone(Vector3(0.0, 4.80, 0.0), 1.42, 3.05, 7, leaf_mid, 0.9)
		b.add_cone(Vector3(0.30, 5.35, -0.22), 0.85, 1.95, 6, leaf_light, 0.3)
		b.add_cone(Vector3(0.0, 6.30, 0.0), 0.72, 1.75, 6, leaf_light, 0.15)
		b.add_cone(Vector3(0.0, 7.05, 0.0), 0.36, 1.05, 5, leaf_tip, 0.5)
	else:
		# 阔叶团簇树
		b.add_prism(Vector3.ZERO, 0.58, 0.42, 0.36, 6, trunk_dark, 0.2, false)
		b.add_prism(Vector3(0.0, 0.30, 0.0), 0.42, 0.25, 2.80, 6, trunk, 0.0, false)
		b.add_box(Vector3(0.48, 2.65, 0.08), Vector3(1.35, 0.18, 0.18), trunk_light, 0.38)
		b.add_box(Vector3(-0.46, 2.85, -0.14), Vector3(1.25, 0.17, 0.17), trunk_light, -0.52)
		b.add_box(Vector3(0.05, 3.25, -0.42), Vector3(0.18, 0.16, 1.05), trunk_light, 0.8)
		_add_blob(b, Vector3(-0.95, 3.65, 0.30), 1.80, 1.55, 1.35, 7, leaf_dark, 0.0)
		_add_blob(b, Vector3(0.95, 3.80, -0.20), 1.72, 1.50, 1.30, 7, leaf_mid, 0.5)
		_add_blob(b, Vector3(0.05, 4.75, 0.30), 1.98, 1.75, 1.55, 7, leaf_mid, 0.9)
		_add_blob(b, Vector3(0.0, 3.20, -0.78), 1.55, 1.35, 1.25, 6, leaf_deep, 1.2)
		_add_blob(b, Vector3(-0.32, 4.30, 0.92), 1.42, 1.25, 1.15, 6, leaf_light, 0.7)
		_add_blob(b, Vector3(0.30, 5.70, -0.05), 1.28, 1.40, 1.15, 6, leaf_light, 0.2)
		_add_blob(b, Vector3(0.55, 4.95, 0.55), 1.05, 1.05, 0.95, 5, leaf_tip, 0.4)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


## 可砍桂树：团簇树冠偏金黄 / 桂黄 + 橙红桂果，和绿色视觉树一眼区分。
static func build_gui_tree_mesh() -> ArrayMesh:
	if _mesh_cache.has("gui_tree"):
		return _mesh_cache["gui_tree"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var trunk_dark := Color(0.27, 0.18, 0.11)
	var trunk := Color(0.40, 0.27, 0.15)
	var trunk_light := Color(0.52, 0.36, 0.20)
	var gold_deep := Color(0.52, 0.41, 0.12)
	var gold_dark := Color(0.68, 0.52, 0.15)
	var gold_mid := Color(0.84, 0.66, 0.20)
	var gold_light := Color(0.96, 0.80, 0.32)
	var gold_tip := Color(1.0, 0.90, 0.48)
	var fruit := Color(0.95, 0.44, 0.14)
	var fruit_light := Color(1.0, 0.62, 0.20)

	b.add_prism(Vector3.ZERO, 0.56, 0.42, 0.35, 6, trunk_dark, 0.25, false)
	b.add_prism(Vector3(0.0, 0.30, 0.0), 0.42, 0.26, 2.85, 6, trunk, 0.0, false)
	b.add_box(Vector3(0.45, 2.65, 0.06), Vector3(1.25, 0.18, 0.18), trunk_light, 0.42)
	b.add_box(Vector3(-0.44, 2.85, -0.12), Vector3(1.20, 0.17, 0.17), trunk_light, -0.5)
	_add_blob(b, Vector3(-0.90, 3.55, 0.25), 1.78, 1.50, 1.30, 7, gold_dark, 0.0)
	_add_blob(b, Vector3(0.92, 3.70, -0.18), 1.72, 1.48, 1.28, 7, gold_mid, 0.5)
	_add_blob(b, Vector3(0.08, 4.70, 0.25), 1.95, 1.72, 1.50, 7, gold_mid, 0.9)
	_add_blob(b, Vector3(0.0, 3.15, -0.75), 1.52, 1.30, 1.20, 6, gold_deep, 1.2)
	_add_blob(b, Vector3(-0.30, 4.20, 0.88), 1.38, 1.22, 1.10, 6, gold_light, 0.7)
	_add_blob(b, Vector3(0.28, 5.55, -0.05), 1.25, 1.35, 1.10, 6, gold_light, 0.2)
	_add_blob(b, Vector3(0.52, 4.85, 0.50), 1.00, 1.00, 0.90, 5, gold_tip, 0.4)
	# 桂果点缀（桂枝间的小团橙红点）
	var fruits := [
		Vector3(-1.45, 3.55, 0.75), Vector3(-0.85, 4.95, 0.95), Vector3(1.25, 3.25, 0.55),
		Vector3(1.55, 4.45, -0.35), Vector3(0.25, 5.25, 0.65), Vector3(-0.55, 4.60, -1.05),
		Vector3(0.80, 5.85, 0.20), Vector3(-1.35, 4.20, -0.55), Vector3(1.05, 5.05, 0.75),
		Vector3(0.10, 3.35, 1.05), Vector3(-0.25, 5.90, -0.35), Vector3(1.65, 3.95, 0.15),
	]
	for i in fruits.size():
		var p: Vector3 = fruits[i]
		var col: Color = fruit if i % 2 == 0 else fruit_light
		b.add_box(p, Vector3(0.22, 0.22, 0.22), col, float(i) * 0.7)
	var mesh := b.commit()
	_mesh_cache["gui_tree"] = mesh
	return mesh


## 低模草丛：交错斜出的尖草叶（每簇 5–6 片，带根深梢浅的顶点色渐变）。
static func build_grass_tuft_mesh(kind: int) -> ArrayMesh:
	var key := "grass_tuft_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var base_col := Color(0.13, 0.32, 0.13)
	var tip_col := Color(0.50, 0.78, 0.30)
	if kind == 1:
		base_col = Color(0.07, 0.22, 0.12)
		tip_col = Color(0.26, 0.52, 0.25)
	var mid_col := base_col.lerp(tip_col, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed_salt(9101 + kind * 31)
	var blade_count := 6 if kind == 0 else 5
	for i in blade_count:
		var angle := TAU * float(i) / float(blade_count) + rng.randf_range(-0.42, 0.42)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var base_r := rng.randf_range(0.02, 0.11)
		var h := rng.randf_range(0.34, 0.66) * (1.0 - 0.12 * float(kind))
		var lean := rng.randf_range(0.10, 0.30)
		var half_w := rng.randf_range(0.036, 0.064)
		var base := dir * base_r
		var mid := base + dir * lean * 0.45 + Vector3(0.0, h * 0.55, 0.0)
		var tip := base + dir * lean + Vector3(0.0, h, 0.0)
		var p0 := base - side * half_w
		var p1 := base + side * half_w
		var p2 := mid + side * half_w * 0.62
		var p3 := mid - side * half_w * 0.62
		var outward := dir + Vector3(0.0, 0.8, 0.0)
		b.add_triangle_colors(p0, p1, p2, base_col, base_col, mid_col, outward)
		b.add_triangle_colors(p0, p2, p3, base_col, mid_col, mid_col, outward)
		b.add_triangle_colors(p3, p2, tip, mid_col, mid_col, tip_col, outward)
	# 中心两片更直立的短叶
	for i in 2:
		var angle := 0.7 + PI * float(i)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var h := 0.42 if kind == 0 else 0.34
		var half_w := 0.045
		var base := Vector3(0.0, 0.0, 0.0)
		var tip := Vector3(0.0, h, 0.0) + dir * 0.04
		b.add_triangle_colors(base - side * half_w, base + side * half_w, tip, base_col, base_col, mid_col, dir + Vector3(0.0, 0.6, 0.0))
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


static func terrain_seed_salt(v: int) -> int:
	# 固定盐值，保证草丛网格每次构建完全一致。
	return 20261223 + v


## 低模小花：细茎 + 四片菱形小花 + 花心，四种配色由调用方指定。
static func build_flower_mesh(petal_color: Color, kind: int = 0) -> ArrayMesh:
	var key := "flower_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stem := Color(0.16, 0.38, 0.18)
	var stem_light := Color(0.30, 0.54, 0.26)
	var center := Vector3(0.0, 0.34, 0.0)
	b.add_prism(Vector3.ZERO, 0.022, 0.016, 0.34, 4, stem, 0.0, false)
	for i in 4:
		var a := TAU * float(i) / 4.0 + float(kind) * 0.45
		var d := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-d.z, 0.0, d.x) * 0.060
		var base := center + d * 0.012
		var tip := center + d * 0.125 + Vector3(0.0, 0.035, 0.0)
		b.add_triangle_colors(
			base + side, base - side, tip,
			_shade(petal_color, 0.88), _shade(petal_color, 0.88), _shade(petal_color, 1.08),
			Vector3(0.0, 1.0, 0.0)
		)
	b.add_box(center + Vector3(0.0, 0.035, 0.0), Vector3(0.052, 0.045, 0.052), Color(0.95, 0.82, 0.30), 0.6)
	# 一小片茎叶
	var side_leaf := Vector3(0.0, 0.0, 0.0)
	b.add_triangle_colors(
		Vector3(0.0, 0.06, 0.0), Vector3(0.10, 0.13, 0.04) + side_leaf, Vector3(0.03, 0.21, 0.0),
		stem, stem_light, stem_light, Vector3(0.4, 1.0, 0.2)
	)
	b.add_triangle_colors(
		Vector3(0.0, 0.05, 0.0), Vector3(-0.09, 0.12, -0.05), Vector3(-0.02, 0.19, 0.0),
		stem, stem_light, stem_light, Vector3(-0.4, 1.0, -0.2)
	)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh
