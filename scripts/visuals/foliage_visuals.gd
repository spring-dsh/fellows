class_name FoliageVisuals
extends RefCounted

## 低模水墨风格的树木 / 竹丛 / 巨树 / 蕨类 / 灌木 / 草丛 / 小花 / 芦苇 / 卵石 / 云团程序化网格与材质。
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


## 云团 / 无光照低模道具材质（顶点色 + 不受光）。
static func get_cloud_material() -> StandardMaterial3D:
	if not _material_cache.has("cloud"):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 1.0
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_material_cache["cloud"] = mat
	return _material_cache["cloud"] as StandardMaterial3D


static func _shade(color: Color, factor: float) -> Color:
	return Color(
		clampf(color.r * factor, 0.0, 1.0),
		clampf(color.g * factor, 0.0, 1.0),
		clampf(color.b * factor, 0.0, 1.0),
		color.a
	)


## 不规则低模团簇（上下双锥 + 轻微错位），用于阔叶 / 桂树 / 树冠 / 灌木 / 云团。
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


## 树叶调色板（降饱和青绿 / 墨绿）。
static func _leaf_colors() -> Array[Color]:
	return [
		Color(0.06, 0.18, 0.14),
		Color(0.09, 0.24, 0.18),
		Color(0.13, 0.31, 0.22),
		Color(0.20, 0.40, 0.26),
		Color(0.31, 0.47, 0.28),
	]


## 190 棵视觉树：variant 0 三层锥形针叶树，1 多团簇阔叶树，2 伞盖古木，3 虬枝老松。
static func build_forest_tree_mesh(variant: int) -> ArrayMesh:
	var key := "forest_tree_%d" % variant
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var trunk_dark := Color(0.21, 0.15, 0.10)
	var trunk := Color(0.33, 0.24, 0.15)
	var trunk_light := Color(0.44, 0.32, 0.20)
	var lc := _leaf_colors()
	var leaf_deep: Color = lc[0]
	var leaf_dark: Color = lc[1]
	var leaf_mid: Color = lc[2]
	var leaf_light: Color = lc[3]
	var leaf_tip: Color = lc[4]

	if variant == 0:
		# 三层锥形针叶树（带根部外扩、侧枝与错位树冠）
		b.add_prism(Vector3.ZERO, 0.56, 0.40, 0.36, 6, trunk_dark, 0.3, false)
		b.add_prism(Vector3(0.0, 0.30, 0.0), 0.40, 0.22, 2.55, 6, trunk, 0.0, false)
		b.add_box(Vector3(0.38, 2.25, 0.08), Vector3(0.95, 0.16, 0.16), trunk_light, 0.4)
		b.add_box(Vector3(-0.36, 2.45, -0.12), Vector3(0.85, 0.15, 0.15), trunk_light, -0.55)
		b.add_cone(Vector3(0.0, 1.80, 0.0), 2.65, 3.25, 7, leaf_deep, 0.0)
		b.add_cone(Vector3(0.82, 1.65, 0.35), 1.55, 2.55, 6, leaf_dark, 0.6)
		b.add_cone(Vector3(-0.72, 1.85, -0.38), 1.40, 2.40, 6, leaf_mid, 1.1)
		b.add_cone(Vector3(0.0, 3.20, 0.0), 2.05, 3.15, 7, leaf_dark, 0.45)
		b.add_cone(Vector3(-0.42, 3.55, 0.30), 1.20, 2.30, 6, leaf_mid, 0.9)
		b.add_cone(Vector3(0.0, 4.80, 0.0), 1.42, 3.05, 7, leaf_mid, 0.9)
		b.add_cone(Vector3(0.30, 5.35, -0.22), 0.85, 1.95, 6, leaf_light, 0.3)
		b.add_cone(Vector3(0.0, 6.30, 0.0), 0.72, 1.75, 6, leaf_light, 0.15)
		b.add_cone(Vector3(0.0, 7.05, 0.0), 0.36, 1.05, 5, leaf_tip, 0.5)
	elif variant == 1:
		# 阔叶团簇树：多团簇 + 粗侧枝，树冠更自然不规则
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
	elif variant == 2:
		# 伞盖古木：纤细高干 + 分层平展树冠
		b.add_prism(Vector3.ZERO, 0.52, 0.38, 0.40, 6, trunk_dark, 0.1, false)
		b.add_prism(Vector3(0.0, 0.34, 0.0), 0.38, 0.17, 4.30, 6, trunk, 0.0, false)
		b.add_prism(Vector3(0.05, 4.55, 0.0), 0.17, 0.09, 2.4, 5, trunk_light, 0.3, false)
		b.add_box(Vector3(0.50, 4.45, 0.10), Vector3(1.40, 0.15, 0.16), trunk_light, 0.30)
		b.add_box(Vector3(-0.48, 5.05, -0.12), Vector3(1.30, 0.14, 0.15), trunk_light, -0.42)
		# 三层伞状树冠：大而扁的团簇
		_add_blob(b, Vector3(0.0, 4.95, 0.0), 2.55, 0.88, 0.62, 8, leaf_dark, 0.0)
		_add_blob(b, Vector3(-1.30, 5.15, 0.25), 1.65, 0.62, 0.50, 6, leaf_mid, 0.5)
		_add_blob(b, Vector3(1.35, 5.25, -0.20), 1.60, 0.60, 0.48, 6, leaf_mid, 1.1)
		_add_blob(b, Vector3(0.0, 6.15, 0.15), 2.05, 0.82, 0.58, 8, leaf_mid, 0.3)
		_add_blob(b, Vector3(-0.85, 6.35, -0.55), 1.25, 0.58, 0.42, 6, leaf_light, 0.8)
		_add_blob(b, Vector3(0.95, 6.55, 0.35), 1.15, 0.55, 0.42, 6, leaf_light, 0.2)
		_add_blob(b, Vector3(0.05, 7.20, -0.05), 1.10, 0.75, 0.50, 6, leaf_tip, 0.6)
	elif variant == 3:
		# 虬枝老松：粗壮弯曲树干 + 平顶松针云片
		b.add_prism(Vector3.ZERO, 0.62, 0.46, 0.45, 6, trunk_dark, 0.2, false)
		b.add_prism(Vector3(0.0, 0.36, 0.0), 0.46, 0.30, 1.80, 6, trunk, 0.0, false)
		b.add_prism(Vector3(0.25, 2.0, -0.12), 0.30, 0.23, 1.65, 6, trunk, 0.3, false)
		b.add_prism(Vector3(0.42, 3.45, -0.22), 0.23, 0.17, 1.70, 5, trunk_light, 0.1, false)
		b.add_box(Vector3(1.15, 2.65, 0.12), Vector3(1.75, 0.18, 0.18), trunk_light, 0.18)
		b.add_box(Vector3(-0.80, 3.25, 0.22), Vector3(1.60, 0.16, 0.16), trunk_light, -0.30)
		b.add_box(Vector3(0.30, 4.15, 0.85), Vector3(0.16, 0.14, 1.50), trunk_light, 0.5)
		_add_blob(b, Vector3(1.65, 3.05, 0.30), 1.75, 0.62, 0.46, 7, leaf_dark, 0.0)
		_add_blob(b, Vector3(-1.45, 3.65, 0.35), 1.70, 0.58, 0.46, 7, leaf_mid, 0.6)
		_add_blob(b, Vector3(0.38, 4.15, 1.15), 1.45, 0.55, 0.42, 6, leaf_mid, 1.0)
		_add_blob(b, Vector3(0.25, 4.95, -0.20), 2.25, 0.82, 0.56, 8, leaf_dark, 0.3)
		_add_blob(b, Vector3(-0.35, 5.45, 0.20), 1.42, 0.72, 0.48, 6, leaf_light, 0.9)
		_add_blob(b, Vector3(0.85, 5.85, -0.25), 1.05, 0.58, 0.42, 5, leaf_tip, 0.2)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


## 可砍桂树：团簇树冠偏金黄 / 桂黄 + 橙红桂果，和绿色视觉树一眼区分。
static func build_gui_tree_mesh() -> ArrayMesh:
	if _mesh_cache.has("gui_tree"):
		return _mesh_cache["gui_tree"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var trunk_dark := Color(0.25, 0.17, 0.10)
	var trunk := Color(0.37, 0.25, 0.14)
	var trunk_light := Color(0.49, 0.34, 0.19)
	var gold_deep := Color(0.44, 0.35, 0.12)
	var gold_dark := Color(0.60, 0.46, 0.15)
	var gold_mid := Color(0.74, 0.58, 0.20)
	var gold_light := Color(0.88, 0.72, 0.30)
	var gold_tip := Color(0.95, 0.83, 0.44)
	var fruit := Color(0.86, 0.40, 0.14)
	var fruit_light := Color(0.95, 0.57, 0.20)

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


## 竹林单丛：5 根细长竹竿 + 竹节 + 顶部竹叶簇（约 190 三角/丛）。
static func build_bamboo_mesh() -> ArrayMesh:
	if _mesh_cache.has("bamboo"):
		return _mesh_cache["bamboo"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stalk_dark := Color(0.18, 0.34, 0.18)
	var stalk := Color(0.32, 0.48, 0.24)
	var stalk_light := Color(0.46, 0.60, 0.30)
	var node_col := Color(0.15, 0.27, 0.16)
	var leaf_dark := Color(0.10, 0.27, 0.17)
	var leaf_mid := Color(0.20, 0.40, 0.22)
	var leaf_light := Color(0.36, 0.52, 0.28)
	var offsets := [
		Vector2(0.0, 0.0), Vector2(0.34, 0.12), Vector2(-0.28, 0.22),
		Vector2(0.12, -0.32), Vector2(-0.20, -0.22),
	]
	for i in offsets.size():
		var o: Vector2 = offsets[i]
		var h := 5.2 + float((i * 37) % 5) * 0.42
		var lean_x := (float(i) - 2.0) * 0.05
		var lean_z := float(((i * 3) % 5) - 2) * 0.04
		var r0 := 0.075 - float(i % 2) * 0.012
		var r1 := r0 * 0.62
		var dir := Vector3(lean_x, 0.0, lean_z)
		var seg_h := h * 0.5
		var base := Vector3(o.x, 0.0, o.y)
		var mid := base + dir * seg_h + Vector3(0.0, seg_h, 0.0)
		var top := mid + dir * seg_h + Vector3(0.0, seg_h, 0.0)
		var c_upper: Color = stalk_light if i % 2 == 0 else stalk
		# 下段 / 上段竹竿
		b.add_prism(base, r0, r0 * 0.82, seg_h, 4, stalk, float(i) * 0.4, false)
		b.add_prism(mid, r0 * 0.80, r1, seg_h, 4, c_upper, float(i) * 0.4 + 0.2, false)
		# 竹节箍
		b.add_prism(base + Vector3(0.0, seg_h - 0.06, 0.0), r0 * 1.28, r0 * 1.28, 0.08, 4, node_col, 0.0, true)
		b.add_prism(mid + Vector3(0.0, seg_h - 0.06, 0.0), r0 * 1.15, r0 * 1.15, 0.08, 4, node_col, 0.0, true)
		# 顶部竹叶簇：每竿 4 片斜伸细叶
		for k in 4:
			var a := float(i) * 0.9 + float(k) * 1.45
			var d := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-d.z, 0.0, d.x)
			var root := top + Vector3(0.0, -0.25 - float(k % 2) * 0.38, 0.0)
			var tip := root + d * 0.95 + Vector3(0.0, 0.30 + 0.12 * float(k % 2), 0.0)
			var lc: Color = leaf_dark if k == 0 else (leaf_mid if k < 3 else leaf_light)
			b.add_triangle_colors(root, root + side * 0.12, tip, _shade(lc, 0.8), _shade(lc, 0.9), _shade(lc, 1.12), Vector3(0.0, 0.8, 0.0) + d * 0.3)
			b.add_triangle_colors(root, tip, root - side * 0.12, _shade(lc, 0.8), _shade(lc, 1.12), _shade(lc, 0.9), Vector3(0.0, 0.8, 0.0) + d * 0.3)
	var mesh := b.commit()
	_mesh_cache["bamboo"] = mesh
	return mesh


## 巨树：粗干、板根、舒展侧枝与多层巨型树冠（约 360 三角）。
static func build_giant_tree_mesh() -> ArrayMesh:
	if _mesh_cache.has("giant_tree"):
		return _mesh_cache["giant_tree"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var bark_dark := Color(0.18, 0.13, 0.09)
	var bark := Color(0.29, 0.21, 0.13)
	var bark_light := Color(0.40, 0.29, 0.18)
	var lc := _leaf_colors()
	var leaf_deep: Color = lc[0]
	var leaf_dark: Color = lc[1]
	var leaf_mid: Color = lc[2]
	var leaf_light: Color = lc[3]
	var leaf_tip: Color = lc[4]
	# 板根
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		b.add_box(d * 1.15 + Vector3(0.0, 0.55, 0.0), Vector3(0.65, 1.35, 1.95), bark_dark, -a + PI * 0.5)
	# 主干（分节略收分）
	b.add_prism(Vector3.ZERO, 1.20, 0.82, 3.2, 7, bark_dark, 0.2, false)
	b.add_prism(Vector3(0.0, 3.0, 0.0), 0.82, 0.58, 4.2, 7, bark, 0.0, false)
	b.add_prism(Vector3(0.15, 7.0, -0.1), 0.58, 0.38, 4.4, 6, bark, 0.4, false)
	# 侧枝
	b.add_box(Vector3(2.05, 7.7, 0.35), Vector3(4.2, 0.42, 0.44), bark_light, 0.35)
	b.add_box(Vector3(-2.15, 8.4, -0.45), Vector3(4.3, 0.40, 0.42), bark_light, -0.42)
	b.add_box(Vector3(0.35, 9.2, -2.05), Vector3(0.44, 0.40, 4.2), bark_light, 0.45)
	b.add_box(Vector3(0.25, 8.8, 2.15), Vector3(0.42, 0.38, 4.0), bark_light, -0.38)
	b.add_box(Vector3(0.9, 10.7, 0.6), Vector3(3.0, 0.34, 0.34), bark_light, 0.6)
	b.add_box(Vector3(-0.85, 11.0, 0.5), Vector3(2.8, 0.32, 0.34), bark_light, -0.5)
	# 多层巨型树冠
	_add_blob(b, Vector3(3.6, 9.0, 0.8), 3.35, 1.55, 1.20, 8, leaf_dark, 0.0)
	_add_blob(b, Vector3(-3.7, 9.7, -0.5), 3.30, 1.50, 1.15, 8, leaf_mid, 0.5)
	_add_blob(b, Vector3(0.5, 9.5, -3.5), 3.10, 1.45, 1.10, 8, leaf_dark, 0.9)
	_add_blob(b, Vector3(0.4, 9.1, 3.6), 3.05, 1.40, 1.10, 8, leaf_mid, 1.3)
	_add_blob(b, Vector3(-1.4, 12.0, 1.6), 3.10, 1.65, 1.25, 8, leaf_mid, 0.2)
	_add_blob(b, Vector3(1.8, 12.3, -1.4), 3.00, 1.60, 1.20, 8, leaf_light, 0.7)
	_add_blob(b, Vector3(0.0, 13.1, 0.2), 4.15, 2.15, 1.65, 9, leaf_mid, 0.4)
	_add_blob(b, Vector3(2.3, 13.5, 1.9), 2.50, 1.45, 1.05, 7, leaf_light, 1.1)
	_add_blob(b, Vector3(-2.4, 13.7, -1.5), 2.45, 1.40, 1.05, 7, leaf_light, 0.6)
	_add_blob(b, Vector3(0.5, 15.0, 0.4), 2.75, 1.95, 1.30, 8, leaf_tip, 0.0)
	_add_blob(b, Vector3(-0.9, 15.8, -0.6), 1.75, 1.30, 0.95, 6, leaf_tip, 0.8)
	var mesh := b.commit()
	_mesh_cache["giant_tree"] = mesh
	return mesh


## 林下蕨类：6 片拱形羽叶（每片两节，叶色由深到亮）。
static func build_fern_mesh() -> ArrayMesh:
	if _mesh_cache.has("fern"):
		return _mesh_cache["fern"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var base_col := Color(0.08, 0.22, 0.13)
	var mid_col := Color(0.17, 0.36, 0.19)
	var tip_col := Color(0.34, 0.50, 0.27)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.25
		var d := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-d.z, 0.0, d.x)
		var p0 := d * 0.06
		var p1 := d * 0.42 + Vector3(0.0, 0.34, 0.0)
		var p2 := d * 0.82 + Vector3(0.0, 0.40, 0.0)
		var p3 := d * 1.10 + Vector3(0.0, 0.22, 0.0)
		var w := 0.17
		var up := Vector3(0.0, 1.0, 0.0)
		# 第一节较窄，第二节变宽再收尖
		b.add_quad_colors(p0 - side * 0.05, p0 + side * 0.05, p1 + side * w, p1 - side * w, base_col, base_col, mid_col, mid_col, up)
		b.add_triangle_colors(p1 - side * w, p1 + side * w, p3, mid_col, mid_col, tip_col, up)
		b.add_triangle_colors(p1 + side * w, p2 + side * w * 0.55, p3, mid_col, mid_col, tip_col, up)
		b.add_triangle_colors(p1 - side * w, p3, p2 - side * w * 0.55, mid_col, tip_col, mid_col, up)
	var mesh := b.commit()
	_mesh_cache["fern"] = mesh
	return mesh


## 林下 / 草甸灌木：低矮团簇 + 少量暖色秋叶点缀。
static func build_shrub_mesh() -> ArrayMesh:
	if _mesh_cache.has("shrub"):
		return _mesh_cache["shrub"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stem := Color(0.20, 0.16, 0.10)
	var green_deep := Color(0.09, 0.23, 0.15)
	var green_mid := Color(0.16, 0.33, 0.20)
	var green_light := Color(0.27, 0.43, 0.24)
	var autumn := Color(0.54, 0.28, 0.14)
	var autumn_light := Color(0.72, 0.43, 0.17)
	b.add_prism(Vector3.ZERO, 0.10, 0.06, 0.42, 4, stem, 0.0, false)
	_add_blob(b, Vector3(-0.42, 0.55, 0.10), 0.62, 0.42, 0.34, 6, green_deep, 0.0)
	_add_blob(b, Vector3(0.44, 0.58, -0.10), 0.60, 0.42, 0.33, 6, green_mid, 0.5)
	_add_blob(b, Vector3(0.05, 0.82, 0.22), 0.62, 0.46, 0.35, 6, green_mid, 0.9)
	_add_blob(b, Vector3(-0.18, 1.02, -0.15), 0.44, 0.34, 0.26, 5, green_light, 0.3)
	_add_blob(b, Vector3(0.62, 0.95, 0.25), 0.32, 0.26, 0.20, 5, autumn, 0.7)
	_add_blob(b, Vector3(-0.62, 0.82, -0.25), 0.26, 0.22, 0.17, 5, autumn_light, 0.2)
	var mesh := b.commit()
	_mesh_cache["shrub"] = mesh
	return mesh


## 水边芦苇 / 水草：细茎 + 蒲棒 + 叶片。
static func build_reed_mesh() -> ArrayMesh:
	if _mesh_cache.has("reed"):
		return _mesh_cache["reed"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stalk := Color(0.36, 0.44, 0.23)
	var stalk_dark := Color(0.22, 0.30, 0.17)
	var head := Color(0.42, 0.28, 0.15)
	var leaf := Color(0.28, 0.44, 0.23)
	var leaf_light := Color(0.44, 0.55, 0.28)
	var base_pts := [Vector2(0.0, 0.0), Vector2(0.18, 0.10), Vector2(-0.16, 0.12), Vector2(0.04, -0.18)]
	for i in base_pts.size():
		var o: Vector2 = base_pts[i]
		var h := 1.25 + float(i % 2) * 0.42
		var lean := Vector3(float(i - 1) * 0.07, 0.0, float((i * 3) % 3 - 1) * 0.06)
		var base := Vector3(o.x, 0.0, o.y)
		var tip := base + lean * h + Vector3(0.0, h, 0.0)
		b.add_prism(base, 0.035, 0.018, h, 3, stalk_dark if i % 2 == 0 else stalk, float(i) * 0.5, false)
		if i < 3:
			b.add_prism(tip + Vector3(-0.05, -0.26, 0.0), 0.065, 0.045, 0.34, 4, head, 0.4, true)
		# 细长叶片
		for k in 2:
			var a := float(i) * 1.3 + float(k) * 2.1
			var d := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-d.z, 0.0, d.x)
			var r := base + Vector3(0.0, h * (0.35 + 0.25 * float(k)), 0.0)
			var lp := r + d * 0.55 + Vector3(0.0, 0.34, 0.0)
			var lc: Color = leaf if k == 0 else leaf_light
			b.add_triangle_colors(r - side * 0.05, r + side * 0.05, lp, leaf, lc, lc, Vector3(0.0, 1.0, 0.0) + d * 0.3)
	var mesh := b.commit()
	_mesh_cache["reed"] = mesh
	return mesh


## 卵石 / 小石块：两三个压扁的低模团块。
static func build_pebble_mesh() -> ArrayMesh:
	if _mesh_cache.has("pebble"):
		return _mesh_cache["pebble"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var g1 := Color(0.52, 0.45, 0.34)
	var g2 := Color(0.39, 0.35, 0.28)
	var g3 := Color(0.61, 0.52, 0.37)
	_add_blob(b, Vector3(0.0, 0.10, 0.0), 0.30, 0.16, 0.10, 6, g1, 0.0)
	_add_blob(b, Vector3(0.30, 0.07, 0.12), 0.18, 0.12, 0.08, 5, g3, 0.5)
	_add_blob(b, Vector3(-0.22, 0.06, -0.16), 0.16, 0.10, 0.07, 5, g2, 0.9)
	var mesh := b.commit()
	_mesh_cache["pebble"] = mesh
	return mesh


## 低模云团：横向压扁的双团块（用于远山云海 / 天际线）。
static func build_cloud_puff_mesh() -> ArrayMesh:
	if _mesh_cache.has("cloud_puff"):
		return _mesh_cache["cloud_puff"] as ArrayMesh
	var b := LowPolyBuilder.new()
	# 顶部亮、底部偏蓝灰
	var c1 := Color(0.80, 0.86, 0.88, 0.68)
	var top_c := Color(0.90, 0.93, 0.93, 0.76)
	_add_blob(b, Vector3(0.0, 0.0, 0.0), 1.0, 0.64, 0.44, 7, c1, 0.0)
	_add_blob(b, Vector3(0.95, 0.08, 0.15), 0.74, 0.48, 0.34, 6, top_c, 0.4)
	_add_blob(b, Vector3(-0.92, 0.04, -0.12), 0.68, 0.44, 0.30, 6, c1, 0.8)
	var mesh := b.commit()
	_mesh_cache["cloud_puff"] = mesh
	return mesh


## 低模草丛：交错斜出的尖草叶（每簇 5–8 片，带根深梢浅的顶点色渐变）。
static func build_grass_tuft_mesh(kind: int) -> ArrayMesh:
	var key := "grass_tuft_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var base_col := Color(0.17, 0.30, 0.18)
	var tip_col := Color(0.50, 0.60, 0.33)
	if kind == 1:
		base_col = Color(0.09, 0.22, 0.15)
		tip_col = Color(0.28, 0.44, 0.26)
	elif kind == 2:
		base_col = Color(0.18, 0.30, 0.17)
		tip_col = Color(0.58, 0.60, 0.34)
	var mid_col := base_col.lerp(tip_col, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed_salt(9101 + kind * 31)
	var blade_count := 6 if kind == 0 else (5 if kind == 1 else 8)
	for i in blade_count:
		var angle := TAU * float(i) / float(blade_count) + rng.randf_range(-0.42, 0.42)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var base_r := rng.randf_range(0.02, 0.12)
		var h := rng.randf_range(0.34, 0.68) * (1.0 - 0.14 * float(kind == 1)) * (1.12 if kind == 2 else 1.0)
		var lean := rng.randf_range(0.10, 0.32)
		var half_w := rng.randf_range(0.036, 0.066)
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
		var h := 0.44 if kind != 1 else 0.34
		if kind == 2:
			h = 0.52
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
	var stem := Color(0.14, 0.31, 0.17)
	var stem_light := Color(0.26, 0.46, 0.24)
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
	b.add_box(center + Vector3(0.0, 0.035, 0.0), Vector3(0.052, 0.045, 0.052), Color(0.88, 0.74, 0.28), 0.6)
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
