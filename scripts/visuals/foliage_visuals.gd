class_name FoliageVisuals
extends RefCounted

## 低模水墨风格的树木 / 竹丛 / 巨树 / 蕨类 / 灌木 / 草丛 / 小花 / 芦苇 / 卵石 / 云团程序化网格与材质。
## 树冠改用程序化叶卡图集（运行时生成的 ImageTexture）+ 十字交叉叶卡与深色团簇核心；
## 草 / 蕨 / 芦苇改为带 alpha 的程序化草叶卡片；云团改为柔边径向渐变贴图卡片。
## 供地形节点与可砍桂树复用。

const FOLIAGE_SHADER_PATH := "res://scripts/visuals/foliage.gdshader"
const GRASS_SHADER_PATH := "res://scripts/visuals/grass_wind.gdshader"
const CLOUD_SHADER_PATH := "res://scripts/visuals/cloud.gdshader"

static var _material_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func get_foliage_material() -> ShaderMaterial:
	if not _material_cache.has("foliage"):
		var mat := ShaderMaterial.new()
		mat.shader = load(FOLIAGE_SHADER_PATH)
		mat.set_shader_parameter("atlas_tex", ProceduralTextures.get_atlas())
		_material_cache["foliage"] = mat
	return _material_cache["foliage"] as ShaderMaterial


## 林间树木专用材质：与叶卡材质相同，但实体部分采样 bark_conifer 树皮贴图 + 苔藓。
static func get_forest_material() -> ShaderMaterial:
	if not _material_cache.has("forest"):
		var mat := ShaderMaterial.new()
		mat.shader = load(FOLIAGE_SHADER_PATH)
		mat.set_shader_parameter("atlas_tex", ProceduralTextures.get_atlas())
		mat.set_shader_parameter("bark_tex", AITextures.get_texture("bark"))
		mat.set_shader_parameter("bark_strength", 0.88)
		mat.set_shader_parameter("moss_strength", 0.34)
		_material_cache["forest"] = mat
	return _material_cache["forest"] as ShaderMaterial


static func get_grass_material(sway_strength: float = 0.07) -> ShaderMaterial:
	var key := "grass_%d" % int(round(sway_strength * 1000.0))
	if not _material_cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load(GRASS_SHADER_PATH)
		mat.set_shader_parameter("sway_strength", sway_strength)
		mat.set_shader_parameter("atlas_tex", ProceduralTextures.get_atlas())
		_material_cache[key] = mat
	return _material_cache[key] as ShaderMaterial


## 云团材质：柔边云团贴图 + 顶点色渐变（不受光，半透明深度不写入）；可按透明度缓存多份。
static func get_cloud_material(opacity: float = 0.72) -> ShaderMaterial:
	var key := "cloud_%d" % int(round(opacity * 1000.0))
	if not _material_cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load(CLOUD_SHADER_PATH)
		mat.set_shader_parameter("cloud_tex", ProceduralTextures.get_cloud_soft())
		mat.set_shader_parameter("opacity", opacity)
		_material_cache[key] = mat
	return _material_cache[key] as ShaderMaterial


# ============================================================================
# 顶点色工具：alpha=0 表示不透明实体（不走贴图 / alpha scissor），alpha=1 表示走图集叶卡
# ============================================================================

static func _s(color: Color) -> Color:
	return Color(color.r, color.g, color.b, 0.0)


static func _c(color: Color, alpha: float = 1.0) -> Color:
	return Color(color.r, color.g, color.b, alpha)


static func _shade(color: Color, factor: float) -> Color:
	return Color(
		clampf(color.r * factor, 0.0, 1.0),
		clampf(color.g * factor, 0.0, 1.0),
		clampf(color.b * factor, 0.0, 1.0),
		color.a
	)


## 不规则低模团簇（实体，alpha=0），用于树冠 / 灌木 / 云团核心。
static func _add_blob(b: LowPolyBuilder, center: Vector3, radius: float, height_top: float, height_bottom: float, segments: int, color: Color, yaw: float) -> void:
	var col: Color = _s(color)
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
		b.add_triangle(p0, p1, top, _shade(col, shade), outward)
		b.add_triangle(p1, p0, bottom, _shade(col, 0.74), Vector3(outward.x, -0.55, outward.z))


## 单张叶卡：以 center 为中心，按 yaw / pitch / roll 旋转；贴图取自图集 rect。
static func _add_card(b: LowPolyBuilder, center: Vector3, width: float, height: float, yaw: float, pitch: float, roll: float, color_bottom: Color, color_top: Color, rect: Rect2, alpha: float = 1.0) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var hw := width * 0.5
	var hh := height * 0.5
	var bl := center + basis * Vector3(-hw, -hh, 0.0)
	var br := center + basis * Vector3(hw, -hh, 0.0)
	var tr := center + basis * Vector3(hw, hh, 0.0)
	var tl := center + basis * Vector3(-hw, hh, 0.0)
	var u0 := rect.position.x
	var u1 := rect.position.x + rect.size.x
	var v0 := rect.position.y
	var v1 := rect.position.y + rect.size.y
	var cb: Color = _c(_shade(color_bottom, 0.92), alpha)
	var ct: Color = _c(_shade(color_top, 1.04), alpha)
	var outward := basis * Vector3(0.0, 0.0, 1.0)
	b.add_quad_uv(bl, br, tr, tl, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0), cb, cb, ct, ct, outward)


## 十字交叉叶卡（2–3 张）。
static func _add_cross_cards(b: LowPolyBuilder, center: Vector3, width: float, height: float, yaw: float, pitch: float, color_bottom: Color, color_top: Color, rect: Rect2, count: int = 2, alpha: float = 1.0) -> void:
	for i in count:
		var a := yaw + PI * float(i) / float(count)
		var roll := 0.18 * sin(float(i) * 2.3 + yaw)
		_add_card(b, center, width, height, a, pitch, roll, color_bottom, color_top, rect, alpha)


## 从地面锚点斜伸的卡片（蕨叶 / 草叶）。
static func _add_anchored_card(b: LowPolyBuilder, base: Vector3, yaw: float, width: float, height: float, tilt: float, color_base: Color, color_tip: Color, rect: Rect2, alpha: float = 1.0) -> void:
	var d := Vector3(cos(yaw), 0.0, sin(yaw))
	var right := Vector3(-sin(yaw), 0.0, cos(yaw))
	var up := Vector3.UP
	var hw := width * 0.5
	var lean := d * sin(tilt) * height
	var rise := up * cos(tilt) * height
	var bl := base - right * hw
	var br := base + right * hw
	var tr := base + lean + rise + right * hw
	var tl := base + lean + rise - right * hw
	var u0 := rect.position.x
	var u1 := rect.position.x + rect.size.x
	var v0 := rect.position.y
	var v1 := rect.position.y + rect.size.y
	var cb: Color = _c(color_base, alpha)
	var ct: Color = _c(color_tip, alpha)
	var outward := d + Vector3(0.0, 0.6, 0.0)
	b.add_quad_uv(bl, br, tr, tl, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0), cb, cb, ct, ct, outward)


## 树叶调色板（5 阶墨绿：内层深、外层亮）＋ 少量秋色（赭黄 / 琥珀）。
static func _leaf_colors() -> Array[Color]:
	return [
		Color(0.035, 0.09, 0.06),
		Color(0.05, 0.135, 0.085),
		Color(0.08, 0.20, 0.115),
		Color(0.135, 0.285, 0.16),
		Color(0.21, 0.37, 0.20),
	]

const LEAF_AUTUMN := Color(0.48, 0.36, 0.13)
const LEAF_AUTUMN_LIGHT := Color(0.65, 0.46, 0.18)


## 一簇树叶：深色实心内核 + 多张向四周散开的较小叶卡（外层 / 高处更亮）。
## 用小叶簇叠加替代 2–3 张巨大叶卡，让树冠有层层叠叠的叶片层次，同时保留团簇体积。
static func _add_leaf_cluster(b: LowPolyBuilder, center: Vector3, r: float, col_inner: Color, col_outer: Color, rect: Rect2, cards: int, seed: float, upright: float = 0.6) -> void:
	_add_blob(b, center, r * 0.58, r * 0.50, r * 0.44, 6, _shade(col_inner, 0.74), seed)
	for i in cards:
		var t := (float(i) + 0.5) / float(cards)
		var a := t * TAU * 2.37 + seed
		var elev := lerpf(-0.55, 0.90, fposmod(seed * 0.37 + t * 1.618, 1.0))
		var dir := Vector3(cos(a) * cos(elev * 0.9), sin(elev) * upright + 0.16, sin(a) * cos(elev * 0.9)).normalized()
		var cc := center + dir * r * 0.60
		var cw := r * lerpf(0.64, 0.84, fposmod(t * 2.7 + seed, 1.0))
		var ch := r * lerpf(0.56, 0.74, fposmod(t * 1.9 + seed * 0.5, 1.0))
		var yaw := a + 0.35 * sin(t * 6.0 + seed)
		var pitch := lerpf(-0.28, 0.55, fposmod(t * 3.1 + seed, 1.0))
		var roll := 0.32 * sin(t * 5.0 + seed)
		var lit := clampf(0.25 + 0.45 * (elev + 0.55) + 0.30 * t, 0.0, 1.0)
		var c_lo := col_inner.lerp(col_outer, lit * 0.55)
		var c_hi := col_inner.lerp(col_outer, clampf(lit * 0.92 + 0.16, 0.0, 1.0))
		_add_card(b, cc, cw, ch, yaw, pitch, roll, _shade(c_lo, 0.84), _shade(c_hi, 1.07), rect)


## 190 棵视觉树：variant 0 针叶树，1 多团簇阔叶树，2 伞盖古木，3 虬枝老松。
## 叶卡尺寸整体减小、张数增加：针叶 12 层轮生枝每层 5 张小卡，阔叶每簇 5 张散开小叶卡，
## 外层 / 顶部更亮、内层深色核心压暗，绿色 5 阶并混入少量赭黄秋色。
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
	var autumn: Color = LEAF_AUTUMN
	var autumn_light: Color = LEAF_AUTUMN_LIGHT

	if variant == 0:
		# 高大针叶树：笔直高干（bark_conifer 贴图）+ 12 层轮生松针枝（每层 5 张较小叶卡）。
		# 基础高约 10.6m，招摇林里再按 1.45–2.25 倍纵向缩放成 15–25m 的高大针叶林林冠层。
		b.add_prism(Vector3.ZERO, 0.74, 0.54, 0.55, 8, _s(trunk_dark), 0.3, false)
		b.add_prism(Vector3(0.0, 0.45, 0.0), 0.54, 0.32, 4.6, 9, _s(trunk), 0.0, false)
		b.add_prism(Vector3(0.0, 4.9, 0.0), 0.32, 0.20, 4.3, 8, _s(trunk), 0.22, false)
		b.add_prism(Vector3(0.0, 9.1, 0.0), 0.20, 0.05, 1.55, 7, _s(trunk_light), 0.1, false)
		var tiers := 12
		for t in tiers:
			var u := float(t) / float(tiers - 1)
			var y := lerpf(3.95, 10.05, u)
			var w := lerpf(2.55, 1.0, pow(u, 0.82))
			var h := lerpf(1.65, 1.0, u)
			var base_col: Color = leaf_deep.lerp(leaf_light, clampf(u * 0.95, 0.0, 1.0))
			var top_col: Color = leaf_dark.lerp(leaf_tip, clampf(u, 0.0, 1.0))
			# 深色小核心，保证树冠内部不透光
			if t < 8:
				_add_blob(b, Vector3(0.0, y + 0.25, 0.0), w * 0.30, h * 0.34, h * 0.34, 5, _shade(base_col, 0.70), float(t) * 0.7)
			var n := 5 if t < 9 else 4
			for k in n:
				var a := TAU * float(k) / float(n) + float(t) * 0.66
				var off := Vector3(cos(a), 0.0, sin(a)) * (w * 0.26)
				var cw := w * (0.92 + 0.10 * sin(float(t * 3 + k) * 1.7))
				var ch := h * (1.05 + 0.12 * cos(float(t * 2 + k) * 1.3))
				var cb := base_col
				var ct := top_col
				# 少量秋色针叶枝（赭黄），打破单一绿色
				if (t == 4 or t == 5) and k == 1:
					cb = Color(0.33, 0.25, 0.10)
					ct = Color(0.58, 0.42, 0.16)
				_add_card(b, Vector3(0.0, y + h * 0.36, 0.0) + off, cw, ch, a, 0.42 + 0.12 * float(t % 2),
					0.26 * (1.0 if k % 2 == 0 else -1.0), _shade(cb, 0.82 + 0.08 * u), _shade(ct, 1.02 + 0.06 * u),
					ProceduralTextures.RECT_NEEDLE)
	elif variant == 1:
		# 阔叶团簇树：9 个小叶簇（8 绿 2 秋）+ 深色内核，每簇 5 张散开小叶卡
		b.add_prism(Vector3.ZERO, 0.64, 0.42, 0.42, 7, _s(trunk_dark), 0.2, false)
		b.add_prism(Vector3(0.0, 0.30, 0.0), 0.42, 0.20, 3.3, 7, _s(trunk), 0.0, false)
		b.add_box(Vector3(0.48, 2.65, 0.08), Vector3(1.35, 0.17, 0.17), _s(trunk_light), 0.38)
		b.add_box(Vector3(-0.46, 2.85, -0.14), Vector3(1.25, 0.16, 0.16), _s(trunk_light), -0.52)
		b.add_box(Vector3(0.05, 3.25, -0.42), Vector3(0.17, 0.15, 1.05), _s(trunk_light), 0.8)
		b.add_box(Vector3(-0.10, 3.60, 0.46), Vector3(0.15, 0.14, 0.95), _s(trunk), 0.55)
		var clusters := [
			[Vector3(-0.95, 3.50, 0.30), 1.55, leaf_dark],
			[Vector3(0.95, 3.66, -0.20), 1.48, leaf_mid],
			[Vector3(0.05, 4.58, 0.28), 1.66, leaf_mid],
			[Vector3(0.0, 3.10, -0.78), 1.30, leaf_deep],
			[Vector3(-0.34, 4.18, 0.90), 1.22, leaf_light],
			[Vector3(0.30, 5.40, -0.05), 1.10, leaf_light],
			[Vector3(0.58, 4.78, 0.55), 0.94, leaf_tip],
			[Vector3(-0.64, 5.02, -0.55), 0.90, autumn],
			[Vector3(0.86, 4.22, 0.62), 0.72, autumn_light],
		]
		for ci in clusters.size():
			var c: Array = clusters[ci]
			var col: Color = c[2]
			var inner: Color = _shade(col, 0.56) if ci < 7 else Color(0.30, 0.21, 0.08)
			_add_leaf_cluster(b, c[0], float(c[1]), inner, col, ProceduralTextures.RECT_BROAD, 5, float(ci) * 1.7)
	elif variant == 2:
		# 伞盖古木：高干 + 分层平展小叶卡，伞盖由两层平卡 + 四周 4 张斜立小叶卡组成
		b.add_prism(Vector3.ZERO, 0.58, 0.38, 0.44, 7, _s(trunk_dark), 0.1, false)
		b.add_prism(Vector3(0.0, 0.34, 0.0), 0.38, 0.16, 4.35, 7, _s(trunk), 0.0, false)
		b.add_prism(Vector3(0.05, 4.55, 0.0), 0.17, 0.08, 2.55, 6, _s(trunk_light), 0.3, false)
		b.add_box(Vector3(0.50, 4.45, 0.10), Vector3(1.50, 0.14, 0.15), _s(trunk_light), 0.30)
		b.add_box(Vector3(-0.48, 5.05, -0.12), Vector3(1.40, 0.13, 0.14), _s(trunk_light), -0.42)
		var layers := [
			[Vector3(0.0, 4.95, 0.0), 2.35, leaf_dark],
			[Vector3(-1.15, 5.50, 0.20), 1.72, leaf_mid],
			[Vector3(1.20, 5.62, -0.20), 1.68, leaf_mid],
			[Vector3(0.05, 6.25, 0.12), 2.10, leaf_mid],
			[Vector3(-0.78, 6.75, -0.40), 1.38, leaf_light],
			[Vector3(0.86, 6.95, 0.30), 1.30, leaf_tip],
			[Vector3(-0.30, 7.32, 0.58), 1.02, autumn],
		]
		for li in layers.size():
			var l: Array = layers[li]
			var center: Vector3 = l[0]
			var r: float = l[1]
			var col: Color = l[2]
			_add_blob(b, center, r * 0.52, r * 0.18, r * 0.16, 7, _shade(col, 0.68), float(li) * 0.7)
			# 两片接近水平展开的小叶卡（俯视有伞盖感）
			for k in 2:
				_add_card(b, center + Vector3(0.0, 0.10, 0.0), r * 1.55, r * 1.02, float(li) * 1.1 + float(k) * PI * 0.5,
					1.12, 0.12 * (1.0 if k == 0 else -1.0), _shade(col, 0.80), _shade(col, 1.04), ProceduralTextures.RECT_BROAD)
			# 四周 4 张斜立小叶卡：给伞盖厚度与层次
			for k in 4:
				var a := float(k) * TAU / 4.0 + float(li) * 0.8
				var off := Vector3(cos(a), 0.0, sin(a)) * r * 0.42
				var c2: Color = col.lerp(autumn_light, 0.22) if li == 5 else col
				_add_card(b, center + off + Vector3(0.0, 0.18, 0.0), r * 0.78, r * 0.62, a + 0.4, 0.42,
					0.18 * sin(float(k)), _shade(col, 0.80), _shade(c2, 1.06), ProceduralTextures.RECT_BROAD)
	elif variant == 3:
		# 虬枝老松：弯曲树干 + 平顶松针小枝簇（每垫 5 张细小针叶卡 + 2 张平展卡）
		b.add_prism(Vector3.ZERO, 0.68, 0.46, 0.48, 7, _s(trunk_dark), 0.2, false)
		b.add_prism(Vector3(0.0, 0.36, 0.0), 0.46, 0.30, 1.80, 7, _s(trunk), 0.0, false)
		b.add_prism(Vector3(0.25, 2.0, -0.12), 0.30, 0.23, 1.65, 7, _s(trunk), 0.3, false)
		b.add_prism(Vector3(0.42, 3.45, -0.22), 0.23, 0.15, 2.05, 6, _s(trunk_light), 0.1, false)
		b.add_box(Vector3(1.15, 2.65, 0.12), Vector3(1.80, 0.16, 0.16), _s(trunk_light), 0.18)
		b.add_box(Vector3(-0.80, 3.25, 0.22), Vector3(1.65, 0.15, 0.15), _s(trunk_light), -0.30)
		b.add_box(Vector3(0.30, 4.15, 0.85), Vector3(0.15, 0.13, 1.55), _s(trunk_light), 0.5)
		var pads := [
			[Vector3(1.55, 3.05, 0.30), 1.50, leaf_dark],
			[Vector3(-1.38, 3.65, 0.35), 1.46, leaf_mid],
			[Vector3(0.38, 4.15, 1.10), 1.26, leaf_mid],
			[Vector3(0.25, 4.95, -0.20), 1.95, leaf_dark],
			[Vector3(-0.35, 5.45, 0.20), 1.32, leaf_light],
			[Vector3(0.85, 5.85, -0.25), 1.02, autumn],
		]
		for pi in pads.size():
			var p: Array = pads[pi]
			var center: Vector3 = p[0]
			var r: float = p[1]
			var col: Color = p[2]
			var inner: Color = _shade(col, 0.64) if pi != 5 else Color(0.30, 0.22, 0.09)
			_add_blob(b, center, r * 0.50, r * 0.16, r * 0.14, 7, _shade(inner, 0.86), float(pi) * 0.8)
			for k in 2:
				_add_card(b, center + Vector3(0.0, 0.12, 0.0), r * 1.45, r * 0.95, float(pi) * 0.9 + float(k) * PI * 0.5,
					1.12, 0.12 * (1.0 if k == 0 else -1.0), _shade(col, 0.80), _shade(col, 1.05), ProceduralTextures.RECT_NEEDLE)
			for k in 5:
				var a := float(k) * TAU / 5.0 + float(pi) * 0.7
				var off := Vector3(cos(a), 0.0, sin(a)) * r * 0.38
				_add_card(b, center + off + Vector3(0.0, 0.26, 0.0), r * 0.72, r * 0.58, a + 0.4, 0.36,
					0.16 * sin(float(k)), _shade(col, 0.82), _shade(col, 1.06), ProceduralTextures.RECT_NEEDLE)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


## 可砍桂树：叶卡 + 团簇核心为金黄 / 桂黄 + 橙红桂果，和绿色视觉树一眼区分。
static func build_gui_tree_mesh() -> ArrayMesh:
	if _mesh_cache.has("gui_tree"):
		return _mesh_cache["gui_tree"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var trunk_dark := Color(0.25, 0.17, 0.10)
	var trunk := Color(0.37, 0.25, 0.14)
	var trunk_light := Color(0.49, 0.34, 0.19)
	var gold_deep := Color(0.46, 0.36, 0.12)
	var gold_dark := Color(0.64, 0.49, 0.16)
	var gold_mid := Color(0.80, 0.63, 0.22)
	var gold_light := Color(0.94, 0.78, 0.34)
	var gold_tip := Color(1.0, 0.89, 0.50)
	var fruit := Color(0.86, 0.40, 0.14)
	var fruit_light := Color(0.95, 0.57, 0.20)

	b.add_prism(Vector3.ZERO, 0.62, 0.42, 0.42, 7, _s(trunk_dark), 0.25, false)
	b.add_prism(Vector3(0.0, 0.30, 0.0), 0.42, 0.20, 3.2, 7, _s(trunk), 0.0, false)
	b.add_box(Vector3(0.45, 2.65, 0.06), Vector3(1.25, 0.17, 0.17), _s(trunk_light), 0.42)
	b.add_box(Vector3(-0.44, 2.85, -0.12), Vector3(1.20, 0.16, 0.16), _s(trunk_light), -0.5)
	var clusters := [
		[Vector3(-0.90, 3.50, 0.25), 1.55, gold_dark],
		[Vector3(0.92, 3.66, -0.18), 1.50, gold_mid],
		[Vector3(0.08, 4.58, 0.25), 1.68, gold_mid],
		[Vector3(0.0, 3.10, -0.75), 1.32, gold_deep],
		[Vector3(-0.30, 4.14, 0.88), 1.22, gold_light],
		[Vector3(0.28, 5.42, -0.05), 1.10, gold_light],
		[Vector3(0.52, 4.78, 0.50), 0.94, gold_tip],
		[Vector3(-0.62, 4.98, -0.55), 0.88, gold_light],
		[Vector3(0.86, 4.22, 0.62), 0.72, gold_tip],
	]
	for ci in clusters.size():
		var c: Array = clusters[ci]
		var center: Vector3 = c[0]
		var r: float = c[1]
		var col: Color = c[2]
		_add_leaf_cluster(b, center, r, _shade(col, 0.56), col, ProceduralTextures.RECT_BROAD_B, 5, float(ci) * 1.5)
	var fruits := [
		Vector3(-1.45, 3.55, 0.75), Vector3(-0.85, 4.95, 0.95), Vector3(1.25, 3.25, 0.55),
		Vector3(1.55, 4.45, -0.35), Vector3(0.25, 5.25, 0.65), Vector3(-0.55, 4.60, -1.05),
		Vector3(0.80, 5.85, 0.20), Vector3(-1.35, 4.20, -0.55), Vector3(1.05, 5.05, 0.75),
		Vector3(0.10, 3.35, 1.05), Vector3(-0.25, 5.90, -0.35), Vector3(1.65, 3.95, 0.15),
	]
	for i in fruits.size():
		var p: Vector3 = fruits[i]
		var col: Color = fruit if i % 2 == 0 else fruit_light
		b.add_ellipsoid(p, Vector3(0.14, 0.14, 0.14), 4, 6, _shade(_s(col), 1.15), _s(_shade(col, 0.72)), float(i) * 0.7)
	var mesh := b.commit()
	_mesh_cache["gui_tree"] = mesh
	return mesh


## 竹林单丛：5 根细长竹竿 + 竹节 + 顶部竹叶卡片（约 100 三角/丛）。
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
		b.add_prism(base, r0, r0 * 0.82, seg_h, 5, _s(stalk), float(i) * 0.4, false)
		b.add_prism(mid, r0 * 0.80, r1, seg_h, 5, _s(c_upper), float(i) * 0.4 + 0.2, false)
		b.add_prism(base + Vector3(0.0, seg_h - 0.06, 0.0), r0 * 1.28, r0 * 1.28, 0.08, 5, _s(node_col), 0.0, true)
		b.add_prism(mid + Vector3(0.0, seg_h - 0.06, 0.0), r0 * 1.15, r0 * 1.15, 0.08, 5, _s(node_col), 0.0, true)
		# 顶部竹叶卡片（十字两片）
		var lc: Color = leaf_dark if i % 2 == 0 else leaf_mid
		_add_cross_cards(b, top + Vector3(0.0, -0.25, 0.0), 1.18, 1.15, float(i) * 0.9 + 0.3, 0.12,
			_shade(lc, 0.80), _shade(leaf_light, 0.96), ProceduralTextures.RECT_BAMBOO, 2)
		# 中段小枝叶卡
		if i % 2 == 1:
			_add_cross_cards(b, mid + Vector3(0.0, 0.7, 0.0), 0.92, 0.92, float(i) * 1.3, 0.2,
				_shade(leaf_dark, 0.85), _shade(leaf_mid, 0.96), ProceduralTextures.RECT_BAMBOO, 2)
	var mesh := b.commit()
	_mesh_cache["bamboo"] = mesh
	return mesh


## 巨树：粗干、板根、舒展侧枝与多层巨型叶卡树冠（约 360 三角）。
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
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		b.add_box(d * 1.15 + Vector3(0.0, 0.55, 0.0), Vector3(0.65, 1.35, 1.95), _s(bark_dark), -a + PI * 0.5)
	b.add_prism(Vector3.ZERO, 1.20, 0.82, 3.2, 8, _s(bark_dark), 0.2, false)
	b.add_prism(Vector3(0.0, 3.0, 0.0), 0.82, 0.58, 4.2, 8, _s(bark), 0.0, false)
	b.add_prism(Vector3(0.15, 7.0, -0.1), 0.58, 0.38, 4.4, 7, _s(bark), 0.4, false)
	b.add_box(Vector3(2.05, 7.7, 0.35), Vector3(4.2, 0.42, 0.44), _s(bark_light), 0.35)
	b.add_box(Vector3(-2.15, 8.4, -0.45), Vector3(4.3, 0.40, 0.42), _s(bark_light), -0.42)
	b.add_box(Vector3(0.35, 9.2, -2.05), Vector3(0.44, 0.40, 4.2), _s(bark_light), 0.45)
	b.add_box(Vector3(0.25, 8.8, 2.15), Vector3(0.42, 0.38, 4.0), _s(bark_light), -0.38)
	b.add_box(Vector3(0.9, 10.7, 0.6), Vector3(3.0, 0.34, 0.34), _s(bark_light), 0.6)
	b.add_box(Vector3(-0.85, 11.0, 0.5), Vector3(2.8, 0.32, 0.34), _s(bark_light), -0.5)
	var clusters := [
		[Vector3(3.6, 9.0, 0.8), 3.0, leaf_dark],
		[Vector3(-3.7, 9.7, -0.5), 2.95, leaf_mid],
		[Vector3(0.5, 9.5, -3.5), 2.8, leaf_dark],
		[Vector3(0.4, 9.1, 3.6), 2.75, leaf_mid],
		[Vector3(-1.4, 12.0, 1.6), 2.85, leaf_mid],
		[Vector3(1.8, 12.3, -1.4), 2.75, leaf_light],
		[Vector3(0.0, 13.1, 0.2), 3.5, leaf_mid],
		[Vector3(2.3, 13.5, 1.9), 2.3, leaf_light],
		[Vector3(-2.4, 13.7, -1.5), 2.25, leaf_light],
		[Vector3(0.5, 15.0, 0.4), 2.45, leaf_tip],
		[Vector3(-0.9, 15.8, -0.6), 1.65, LEAF_AUTUMN],
		[Vector3(1.5, 10.5, 2.6), 2.0, LEAF_AUTUMN_LIGHT],
	]
	for ci in clusters.size():
		var c: Array = clusters[ci]
		var center: Vector3 = c[0]
		var r: float = c[1]
		var col: Color = c[2]
		var inner: Color = _shade(col, 0.60) if ci != 10 and ci != 11 else Color(0.30, 0.22, 0.08)
		_add_leaf_cluster(b, center, r, inner, col, ProceduralTextures.RECT_BROAD, 6, float(ci) * 1.2, 0.75)
	var mesh := b.commit()
	_mesh_cache["giant_tree"] = mesh
	return mesh


## 林下蕨类：7 片拱形羽叶卡片围成莲座（不再是几何条片）。
static func build_fern_mesh() -> ArrayMesh:
	if _mesh_cache.has("fern"):
		return _mesh_cache["fern"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var base_col := Color(0.08, 0.22, 0.13)
	var mid_col := Color(0.17, 0.36, 0.19)
	var tip_col := Color(0.36, 0.52, 0.28)
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.22
		var tilt := 0.62 + 0.20 * float(i % 2)
		var col_tip: Color = tip_col if i % 2 == 0 else mid_col
		_add_anchored_card(b, Vector3(0.0, -0.02, 0.0), a, 0.62, 0.92, tilt, base_col, col_tip, ProceduralTextures.RECT_FERN)
	# 中心短叶
	for i in 2:
		_add_anchored_card(b, Vector3(0.0, -0.02, 0.0), 1.2 + PI * float(i), 0.42, 0.62, 0.25, base_col, mid_col, ProceduralTextures.RECT_FERN)
	var mesh := b.commit()
	_mesh_cache["fern"] = mesh
	return mesh


## 林下 / 草甸灌木：深色小团簇内核 + 多组小叶卡 + 少量暖色秋叶（秋色改为叶卡，不再是大块橙色实体）。
static func build_shrub_mesh() -> ArrayMesh:
	if _mesh_cache.has("shrub"):
		return _mesh_cache["shrub"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stem := Color(0.20, 0.16, 0.10)
	var green_deep := Color(0.085, 0.22, 0.14)
	var green_mid := Color(0.15, 0.32, 0.19)
	var green_light := Color(0.26, 0.43, 0.24)
	var autumn := Color(0.55, 0.30, 0.14)
	var autumn_light := Color(0.74, 0.47, 0.19)
	b.add_prism(Vector3.ZERO, 0.09, 0.055, 0.42, 5, _s(stem), 0.0, false)
	# 内核缩小成 3 个深色小团，避免像橙色 / 绿色大石块
	_add_blob(b, Vector3(-0.36, 0.50, 0.08), 0.36, 0.30, 0.24, 6, green_deep, 0.0)
	_add_blob(b, Vector3(0.38, 0.54, -0.08), 0.34, 0.28, 0.23, 6, green_mid, 0.5)
	_add_blob(b, Vector3(0.04, 0.76, 0.18), 0.36, 0.30, 0.25, 6, green_mid, 0.9)
	_add_blob(b, Vector3(-0.16, 0.94, -0.12), 0.25, 0.21, 0.17, 5, green_light, 0.3)
	# 外圈叶卡：多张小叶簇 + 少量秋叶
	_add_cross_cards(b, Vector3(-0.28, 0.96, 0.06), 0.86, 0.78, 0.3, 0.16, _shade(green_deep, 0.84), _shade(green_light, 1.04), ProceduralTextures.RECT_BROAD, 2)
	_add_cross_cards(b, Vector3(0.40, 0.88, -0.12), 0.80, 0.72, 1.4, 0.10, _shade(green_mid, 0.84), _shade(green_light, 1.02), ProceduralTextures.RECT_BROAD_B, 2)
	_add_cross_cards(b, Vector3(0.02, 1.14, 0.12), 0.72, 0.66, 2.5, 0.18, _shade(green_mid, 0.86), _shade(green_light, 1.06), ProceduralTextures.RECT_BROAD, 2)
	_add_card(b, Vector3(0.62, 1.06, 0.25), 0.52, 0.46, 0.8, 0.15, 0.2, _shade(autumn, 0.85), _shade(autumn_light, 1.05), ProceduralTextures.RECT_BROAD_B)
	_add_card(b, Vector3(-0.60, 0.86, -0.22), 0.46, 0.42, 2.0, 0.12, -0.2, _shade(autumn, 0.82), _shade(autumn_light, 1.0), ProceduralTextures.RECT_BROAD)
	var mesh := b.commit()
	_mesh_cache["shrub"] = mesh
	return mesh


## 水边芦苇 / 水草：细茎 + 蒲棒 + 叶片卡片。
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
		b.add_prism(base, 0.035, 0.018, h, 4, _s(stalk_dark if i % 2 == 0 else stalk), float(i) * 0.5, false)
		if i < 3:
			b.add_prism(tip + Vector3(-0.05, -0.26, 0.0), 0.065, 0.045, 0.34, 4, _s(head), 0.4, true)
	_add_anchored_card(b, Vector3(0.0, 0.0, 0.0), 0.4, 0.85, 1.15, 0.16, stalk_dark, leaf, ProceduralTextures.RECT_REED, 0.95)
	_add_anchored_card(b, Vector3(0.0, 0.0, 0.0), 0.9, 0.85, 0.95, 0.30, stalk, leaf_light, ProceduralTextures.RECT_REED, 0.95)
	_add_anchored_card(b, Vector3(0.0, 0.0, 0.0), 1.6, 0.80, 0.9, 0.22, stalk_dark, leaf, ProceduralTextures.RECT_REED, 0.95)
	var mesh := b.commit()
	_mesh_cache["reed"] = mesh
	return mesh


## 林下蘑菇丛：4 朵高低错落的小蘑菇（实体，草/蕨材质，顶点色 alpha=0）。
static func build_mushroom_mesh() -> ArrayMesh:
	if _mesh_cache.has("mushroom"):
		return _mesh_cache["mushroom"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var caps := [
		Color(0.62, 0.19, 0.12), Color(0.72, 0.38, 0.16), Color(0.82, 0.68, 0.42), Color(0.50, 0.15, 0.10),
	]
	var stem_col := Color(0.86, 0.80, 0.62)
	var stem_dark := Color(0.62, 0.54, 0.38)
	var spots := [
		[Vector3(0.0, 0.0, 0.0), 0.26, 0.19],
		[Vector3(0.22, 0.0, 0.12), 0.17, 0.13],
		[Vector3(-0.20, 0.0, 0.14), 0.20, 0.15],
		[Vector3(0.05, 0.0, -0.22), 0.14, 0.11],
	]
	for i in spots.size():
		var o: Vector3 = spots[i][0]
		var h: float = spots[i][1]
		var r: float = spots[i][2]
		var col: Color = caps[i % caps.size()]
		b.add_prism(o + Vector3(0.0, 0.0, 0.0), r * 0.20, r * 0.15, h, 5, _s(stem_col if i % 2 == 0 else stem_dark), float(i) * 0.4, false)
		b.add_cone(o + Vector3(0.0, h - 0.02, 0.0), r, r * 0.72, 6, _s(col), float(i) * 0.6)
		# 菌盖下沿一圈浅色菌褶
		b.add_prism(o + Vector3(0.0, h - 0.04, 0.0), r * 0.88, r * 0.96, 0.025, 6, _s(Color(0.74, 0.64, 0.46)), float(i) * 0.6, false)
	var mesh := b.commit()
	_mesh_cache["mushroom"] = mesh
	return mesh


## 挂在枝干上的藤蔓：3 条垂枝 + 沿枝叶片卡（从 y=0 向下垂约 3m，alpha 叶卡 + 实体细茎）。
static func build_vine_mesh() -> ArrayMesh:
	if _mesh_cache.has("vine"):
		return _mesh_cache["vine"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stem := Color(0.19, 0.28, 0.13)
	var leaf_dark := Color(0.12, 0.27, 0.15)
	var leaf_mid := Color(0.22, 0.42, 0.20)
	var leaf_light := Color(0.38, 0.56, 0.28)
	var strands := [
		[Vector2(0.0, 0.0), 3.3, 0.0],
		[Vector2(0.52, 0.26), 2.8, 1.1],
		[Vector2(-0.45, 0.34), 2.5, 2.2],
	]
	for si in strands.size():
		var off: Vector2 = strands[si][0]
		var length: float = strands[si][1]
		var ang: float = strands[si][2]
		var drift := Vector3(sin(ang) * 0.18, 0.0, cos(ang) * 0.18)
		# 垂枝（4 边细茎，实体）
		b.add_prism(Vector3(off.x, -length, off.y), 0.016, 0.026, length, 4, _s(stem), ang, false)
		# 叶片卡沿垂枝错落分布
		var leaves := 5
		for li in leaves:
			var t := float(li + 1) / float(leaves + 1)
			var y := -length * t
			var lp := Vector3(off.x + drift.x * t * 1.6, y, off.y + drift.z * t * 1.6)
			var a := ang + float(li) * 1.37
			var col: Color = leaf_dark.lerp(leaf_mid, t) if li % 2 == 0 else leaf_mid.lerp(leaf_light, t)
			_add_card(b, lp, 0.62, 0.56, a, 0.24, 0.20 * (1.0 if li % 2 == 0 else -1.0),
				_shade(leaf_dark, 0.85), _shade(col, 1.04), ProceduralTextures.RECT_BROAD_B, 1.0)
		# 梢端小叶片
		_add_card(b, Vector3(off.x + drift.x * 1.6, -length, off.y + drift.z * 1.6), 0.48, 0.5, ang + 0.8, 0.1, 0.0,
			_shade(leaf_mid, 0.9), leaf_light, ProceduralTextures.RECT_BROAD, 1.0)
	var mesh := b.commit()
	_mesh_cache["vine"] = mesh
	return mesh


## 林下落叶层：5 片贴地的小叶片（图集叶卡 + 暖色顶点色），近看是散落的秋叶。
static func build_leaf_litter_mesh(kind: int = 0) -> ArrayMesh:
	var key := "leaf_litter_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var cols := [Color(0.46, 0.28, 0.11), Color(0.58, 0.40, 0.14), Color(0.38, 0.22, 0.09),
		Color(0.64, 0.48, 0.19), Color(0.33, 0.23, 0.12)]
	if kind == 1:
		cols = [Color(0.70, 0.54, 0.17), Color(0.78, 0.62, 0.23), Color(0.58, 0.40, 0.11),
			Color(0.82, 0.67, 0.28), Color(0.62, 0.44, 0.14)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9101 + kind * 31
	for i in 5:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.34)
		var pos := Vector3(cos(a) * d, 0.014 + float(i) * 0.004, sin(a) * d)
		var size := rng.randf_range(0.14, 0.24)
		var col: Color = cols[(i + kind) % cols.size()]
		_add_card(b, pos, size, size * rng.randf_range(0.72, 0.98), rng.randf() * TAU,
			1.44 + rng.randf_range(-0.16, 0.16), rng.randf_range(-0.25, 0.25),
			_shade(col, 0.80), _shade(col, 1.06), ProceduralTextures.RECT_BROAD_B, 1.0)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


## 林下枯枝：3 段细枝交错（实体盒体，贴地）。
static func build_twig_mesh() -> ArrayMesh:
	if _mesh_cache.has("twig"):
		return _mesh_cache["twig"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var c1 := Color(0.24, 0.17, 0.10)
	var c2 := Color(0.33, 0.24, 0.14)
	var c3 := Color(0.19, 0.14, 0.09)
	var specs := [
		[Vector3(0.0, 0.025, 0.0), Vector3(0.62, 0.032, 0.030), c1, 0.35],
		[Vector3(0.18, 0.045, 0.10), Vector3(0.42, 0.026, 0.024), c2, -0.62],
		[Vector3(-0.12, 0.055, -0.06), Vector3(0.34, 0.022, 0.020), c3, 1.15],
	]
	for sp in specs:
		b.add_box(sp[0], sp[1], sp[2], float(sp[3]))
	# 枝节小突起
	b.add_box(Vector3(-0.10, 0.07, -0.02), Vector3(0.12, 0.045, 0.055), c2, 0.5)
	var mesh := b.commit()
	_mesh_cache["twig"] = mesh
	return mesh


## 苔藓斑块：贴地的扁平低模苔团（2–3 个不规则团块，实体顶点色）。
static func build_moss_patch_mesh() -> ArrayMesh:
	if _mesh_cache.has("moss_patch"):
		return _mesh_cache["moss_patch"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var g_dark := Color(0.075, 0.165, 0.085)
	var g_mid := Color(0.11, 0.23, 0.11)
	var g_light := Color(0.17, 0.31, 0.14)
	_add_blob(b, Vector3(0.0, 0.025, 0.0), 0.46, 0.045, 0.03, 8, g_mid, 0.3)
	_add_blob(b, Vector3(0.38, 0.02, 0.18), 0.28, 0.04, 0.025, 7, g_dark, 1.1)
	_add_blob(b, Vector3(-0.28, 0.03, -0.16), 0.24, 0.05, 0.03, 6, g_light, 2.2)
	_add_blob(b, Vector3(0.12, 0.035, -0.30), 0.18, 0.04, 0.02, 6, g_dark, 0.7)
	var mesh := b.commit()
	_mesh_cache["moss_patch"] = mesh
	return mesh


## 卵石 / 小石块：两三个压扁的低模团块（实体）。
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


## 柔边云带：2 张横向铺展的交叉卡 + 1 张低角度平卡，使用程序化层状云贴图。
## 宽高比更大、透明度更低，远看是成片的云带而不是一颗颗棉球。
static func build_cloud_puff_mesh() -> ArrayMesh:
	if _mesh_cache.has("cloud_puff"):
		return _mesh_cache["cloud_puff"] as ArrayMesh
	var b := LowPolyBuilder.new()
	var c_low := Color(0.74, 0.82, 0.88, 0.62)
	var c_top := Color(0.98, 0.97, 0.93, 0.86)
	var rect := Rect2(0.0, 0.0, 1.0, 1.0)
	for i in 2:
		var a := PI * float(i) / 2.0 + 0.3
		_add_card(b, Vector3(0.0, 0.0, 0.0), 4.2, 1.35, a, 0.06 * (1.0 if i == 0 else -1.0), 0.0, c_low, c_top, rect, 1.0)
	# 平卡：俯视也有云层厚度（贴地感）
	_add_card(b, Vector3(0.0, 0.08, 0.0), 3.6, 2.0, 0.4, 1.32, 0.0, c_low, c_top, rect, 0.55)
	var mesh := b.commit()
	_mesh_cache["cloud_puff"] = mesh
	return mesh


## 草丛：3 张交叉草叶卡片（程序化草叶贴图），更细、更矮、成片铺。
## 三张卡片高低宽窄错落 + 轻微侧倾，避免整齐的一撮粗刺；顶点色由根部深绿渐变到梢部黄绿。
static func build_grass_tuft_mesh(kind: int) -> ArrayMesh:
	var key := "grass_tuft_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var base_col := Color(0.15, 0.29, 0.15)
	var tip_col := Color(0.62, 0.72, 0.36)
	var rect := ProceduralTextures.RECT_GRASS
	if kind == 1:
		base_col = Color(0.075, 0.17, 0.10)
		tip_col = Color(0.32, 0.48, 0.26)
	elif kind == 2:
		base_col = Color(0.24, 0.35, 0.15)
		tip_col = Color(0.82, 0.79, 0.42)
		rect = ProceduralTextures.RECT_GRASS_B
	var base_h := 0.34 if kind == 0 else (0.30 if kind == 1 else 0.38)
	var base_w := 0.70 if kind == 0 else (0.64 if kind == 1 else 0.76)
	var angles := [0.0, PI / 3.0 + 0.22, PI * 2.0 / 3.0 - 0.18]
	var h_factors := [0.92, 1.0, 0.80]
	var w_factors := [0.88, 1.0, 0.82]
	var rolls := [0.0, 0.10, -0.12]
	for i in 3:
		var a: float = angles[i]
		var h: float = base_h * float(h_factors[i])
		var w: float = base_w * float(w_factors[i])
		var off := Vector3(cos(a + 1.2) * 0.035, 0.0, sin(a + 1.2) * 0.035)
		_add_card(b, off + Vector3(0.0, h * 0.5, 0.0), w, h, a, 0.0, float(rolls[i]),
			_shade(base_col, 0.82), tip_col, rect, 1.0)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


static func terrain_seed_salt(v: int) -> int:
	# 固定盐值，保证草丛网格每次构建完全一致。
	return 20261223 + v


## 低模小花：细茎 + 四片菱形小花 + 花心，四种配色由调用方指定（实体，alpha=0）。
static func build_flower_mesh(petal_color: Color, kind: int = 0) -> ArrayMesh:
	var key := "flower_%d" % kind
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var b := LowPolyBuilder.new()
	var stem := Color(0.14, 0.31, 0.17)
	var stem_light := Color(0.26, 0.46, 0.24)
	var center := Vector3(0.0, 0.34, 0.0)
	b.add_prism(Vector3.ZERO, 0.022, 0.016, 0.34, 5, _s(stem), 0.0, false)
	for i in 4:
		var a := TAU * float(i) / 4.0 + float(kind) * 0.45
		var d := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-d.z, 0.0, d.x) * 0.060
		var base := center + d * 0.012
		var tip := center + d * 0.125 + Vector3(0.0, 0.035, 0.0)
		b.add_triangle_colors(
			base + side, base - side, tip,
			_s(_shade(petal_color, 0.88)), _s(_shade(petal_color, 0.88)), _s(_shade(petal_color, 1.08)),
			Vector3(0.0, 1.0, 0.0)
		)
	b.add_box(center + Vector3(0.0, 0.035, 0.0), Vector3(0.052, 0.045, 0.052), _s(Color(0.88, 0.74, 0.28)), 0.6)
	b.add_triangle_colors(
		Vector3(0.0, 0.06, 0.0), Vector3(0.10, 0.13, 0.04), Vector3(0.03, 0.21, 0.0),
		_s(stem), _s(stem_light), _s(stem_light), Vector3(0.4, 1.0, 0.2)
	)
	b.add_triangle_colors(
		Vector3(0.0, 0.05, 0.0), Vector3(-0.09, 0.12, -0.05), Vector3(-0.02, 0.19, 0.0),
		_s(stem), _s(stem_light), _s(stem_light), Vector3(-0.4, 1.0, -0.2)
	)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh
