class_name ProceduralTextures
extends RefCounted

## 运行时程序化贴图（无外部资源包）：
## - 512×256 植被图集（4×2 个 128×128 象限：阔叶 / 松针 / 竹叶 / 草叶 / 蕨叶 / 高草 / 阔叶B / 草叶B）
## - 柔边云团、径向雾片、粒子水雾、纸纹噪点。
## 全部结果按 key 缓存为 ImageTexture，尺寸均 ≤ 512×512；首次生成约数百毫秒，之后复用。

const ATLAS_W := 512
const ATLAS_H := 256
const Q := 128

const RECT_BROAD := Rect2(0.0, 0.0, 0.25, 0.5)
const RECT_NEEDLE := Rect2(0.25, 0.0, 0.25, 0.5)
const RECT_BAMBOO := Rect2(0.5, 0.0, 0.25, 0.5)
const RECT_GRASS := Rect2(0.75, 0.0, 0.25, 0.5)
const RECT_FERN := Rect2(0.0, 0.5, 0.25, 0.5)
const RECT_REED := Rect2(0.25, 0.5, 0.25, 0.5)
const RECT_BROAD_B := Rect2(0.5, 0.5, 0.25, 0.5)
const RECT_GRASS_B := Rect2(0.75, 0.5, 0.25, 0.5)

static var _cache: Dictionary = {}


static func get_atlas() -> ImageTexture:
	if not _cache.has("atlas"):
		_cache["atlas"] = _build_atlas()
	return _cache["atlas"] as ImageTexture


static func get_cloud_soft() -> ImageTexture:
	if not _cache.has("cloud"):
		_cache["cloud"] = _build_cloud_soft()
	return _cache["cloud"] as ImageTexture


static func get_mist_radial() -> ImageTexture:
	if not _cache.has("mist"):
		_cache["mist"] = _build_mist_radial()
	return _cache["mist"] as ImageTexture


static func get_particle_soft() -> ImageTexture:
	if not _cache.has("particle"):
		_cache["particle"] = _build_particle_soft()
	return _cache["particle"] as ImageTexture


static func get_paper() -> ImageTexture:
	if not _cache.has("paper"):
		_cache["paper"] = _build_paper()
	return _cache["paper"] as ImageTexture


# ============================================================================
# 内部：128×128 浮点画布（RGBA，标准 over 混合）
# ============================================================================

class FloatCanvas:
	var px: PackedFloat32Array = PackedFloat32Array()

	func _init() -> void:
		px.resize(Q * Q * 4)

	func over(x: int, y: int, r: float, g: float, b: float, a: float) -> void:
		if x < 0 or y < 0 or x >= Q or y >= Q or a <= 0.0005:
			return
		var i := (y * Q + x) * 4
		var da: float = px[i + 3]
		var oa: float = a + da * (1.0 - a)
		if oa <= 0.0005:
			return
		var inv: float = 1.0 / oa
		px[i] = (r * a + px[i] * da * (1.0 - a)) * inv
		px[i + 1] = (g * a + px[i + 1] * da * (1.0 - a)) * inv
		px[i + 2] = (b * a + px[i + 2] * da * (1.0 - a)) * inv
		px[i + 3] = oa


static func _hash2(x: float, y: float, seed_v: int) -> float:
	var h: float = sin(x * 127.1 + y * 311.7 + float(seed_v) * 17.13) * 43758.5453
	return h - floorf(h)


static func _value_noise(x: float, y: float, seed_v: int) -> float:
	var ix: float = floorf(x)
	var iy: float = floorf(y)
	var fx: float = x - ix
	var fy: float = y - iy
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash2(ix, iy, seed_v)
	var b: float = _hash2(ix + 1.0, iy, seed_v)
	var c: float = _hash2(ix, iy + 1.0, seed_v)
	var d: float = _hash2(ix + 1.0, iy + 1.0, seed_v)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func _fbm(x: float, y: float, seed_v: int, octaves: int = 4) -> float:
	var v := 0.0
	var amp := 0.5
	var fx := x
	var fy := y
	for i in octaves:
		v += amp * _value_noise(fx, fy, seed_v + i * 13)
		fx *= 2.03
		fy *= 2.03
		amp *= 0.5
	return v


static func _c_scale(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), c.a)


## 画一根带圆头的渐细“胶囊”——用于草叶 / 枝干。
static func _capsule(cv: FloatCanvas, x0: float, y0: float, x1: float, y1: float, r0: float, r1: float, col: Color, alpha: float = 1.0) -> void:
	var rmax := maxf(r0, r1) + 1.5
	var minx := int(floorf(minf(x0, x1) - rmax))
	var maxx := int(ceilf(maxf(x0, x1) + rmax))
	var miny := int(floorf(minf(y0, y1) - rmax))
	var maxy := int(ceilf(maxf(y0, y1) + rmax))
	var dx := x1 - x0
	var dy := y1 - y0
	var len2 := maxf(dx * dx + dy * dy, 0.0001)
	for py in range(maxi(miny, 0), mini(maxy + 1, Q)):
		for px in range(maxi(minx, 0), mini(maxx + 1, Q)):
			var cx := float(px) + 0.5
			var cy := float(py) + 0.5
			var t := clampf(((cx - x0) * dx + (cy - y0) * dy) / len2, 0.0, 1.0)
			var qx := x0 + dx * t
			var qy := y0 + dy * t
			var d := sqrt((cx - qx) * (cx - qx) + (cy - qy) * (cy - qy))
			var rad := lerpf(r0, r1, t)
			var cov := clampf(rad - d + 0.5, 0.0, 1.0) * alpha
			if cov > 0.001:
				cv.over(px, py, col.r, col.g, col.b, cov)


## 叶片：两端略尖的椭圆，带中脉与明暗。
static func _leaf(cv: FloatCanvas, cx: float, cy: float, length: float, width: float, angle: float, col: Color, alpha: float = 1.0, vein: bool = true) -> void:
	var ca := cos(angle)
	var sa := sin(angle)
	var half_l := length * 0.5
	var half_w := width * 0.5
	var rbound := half_l + 2.0
	var minx := int(floorf(cx - rbound))
	var maxx := int(ceilf(cx + rbound))
	var miny := int(floorf(cy - rbound))
	var maxy := int(ceilf(cy + rbound))
	for py in range(maxi(miny, 0), mini(maxy + 1, Q)):
		for px in range(maxi(minx, 0), mini(maxx + 1, Q)):
			var dx := (float(px) + 0.5) - cx
			var dy := (float(py) + 0.5) - cy
			var u := (dx * ca + dy * sa) / half_l
			var v := (-dx * sa + dy * ca) / half_w
			if absf(u) > 1.0 or absf(v) > 1.0:
				continue
			# 叶形：宽度随轴向收尖
			var profile := pow(maxf(1.0 - u * u, 0.0), 0.68)
			var edge := profile - absf(v)
			if edge < -0.18:
				continue
			var cov := clampf(edge / 0.14, 0.0, 1.0) * alpha
			if cov <= 0.001:
				continue
			var shade := 0.86 + 0.18 * (1.0 - absf(v) / maxf(profile, 0.01)) + 0.10 * u
			if vein and absf(v) < 0.075:
				shade *= 0.80
			# 侧脉细节
			if vein and absf(v) > 0.20 and absf(fposmod(u * 5.0 + absf(v) * 1.6, 1.0) - 0.5) < 0.08:
				shade *= 0.90
			cv.over(px, py, clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0), cov)


static func _grass_blade(cv: FloatCanvas, base_x: float, base_y: float, height: float, sway: float, width: float, angle_deg: float, col: Color, alpha: float = 1.0) -> void:
	var ang := deg_to_rad(angle_deg)
	var dir := Vector2(sin(ang), -cos(ang))
	var segs := 6
	var prev := Vector2(base_x, base_y)
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var curve := Vector2(sway * t * t * 26.0, 0.0)
		var p := Vector2(base_x, base_y) + dir * height * t + curve
		var r0 := maxf(width * (1.0 - float(i - 1) / float(segs)) * 0.5, 0.28)
		var r1 := maxf(width * (1.0 - t) * 0.5, 0.18)
		# 叶基略暗、梢部略亮并偏暖（同一根草叶内部也有渐变）
		var c := _c_scale(col, 0.78 + 0.34 * t)
		c = Color(minf(c.r * (1.0 + 0.06 * t), 1.0), c.g, c.b * (1.0 - 0.05 * t))
		_capsule(cv, prev.x, prev.y, p.x, p.y, r0, r1, c, alpha)
		prev = p


# ============================================================================
# 植被图集
# ============================================================================

static func _paint_broad(cv: FloatCanvas, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4101 + variant * 71
	var base := Color(0.93, 0.99, 0.84) if variant == 0 else Color(0.88, 0.97, 0.80)
	# 主枝
	_capsule(cv, 64.0, 124.0, 64.0, 60.0, 2.2, 1.2, Color(0.72, 0.78, 0.60))
	var count := 12 if variant == 0 else 10
	for i in count:
		var a := -PI * 0.5 + (float(i) / float(count - 1) - 0.5) * PI * 1.7 + rng.randf_range(-0.14, 0.14)
		var dist := rng.randf_range(20.0, 46.0)
		var cx := 64.0 + cos(a) * dist
		var cy := 62.0 + sin(a) * dist * 0.86
		cx = clampf(cx, 20.0, 108.0)
		cy = clampf(cy, 20.0, 106.0)
		var length := rng.randf_range(28.0, 44.0)
		var width := rng.randf_range(12.0, 18.0)
		var leaf_angle := a + rng.randf_range(-0.35, 0.35)
		var shade := rng.randf_range(0.80, 1.04)
		_leaf(cv, cx, cy, length, width, leaf_angle, _c_scale(base, shade))
	# 填充几片小嫩叶
	for i in 3:
		var a := rng.randf_range(-2.7, -0.45)
		var dist := rng.randf_range(10.0, 28.0)
		var cx := clampf(64.0 + cos(a) * dist, 20.0, 108.0)
		var cy := clampf(58.0 + sin(a) * dist, 24.0, 100.0)
		_leaf(cv, cx, cy, rng.randf_range(22.0, 32.0), rng.randf_range(10.0, 14.0), a + rng.randf_range(-0.4, 0.4), _c_scale(base, rng.randf_range(0.92, 1.10)))


static func _paint_needle(cv: FloatCanvas) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5207
	var base := Color(0.88, 0.97, 0.86)
	# 6 组松针扇面：针叶更细、更密、更长，叶卡缩小后仍能读出针叶层次
	for s in 6:
		var t := float(s) / 5.0
		var bx := lerpf(24.0, 104.0, t) + rng.randf_range(-4.0, 4.0)
		var by := 118.0 - absf(t - 0.5) * 26.0
		var main_ang := -PI * 0.5 + (t - 0.5) * 0.62
		_capsule(cv, bx, 126.0, bx + cos(main_ang) * 30.0, by + sin(main_ang) * 22.0, 1.2, 0.55, Color(0.62, 0.70, 0.52))
		var hub := Vector2(bx + cos(main_ang) * 26.0, by - 8.0 + rng.randf_range(-4.0, 4.0))
		hub.x = clampf(hub.x, 14.0, 114.0)
		hub.y = clampf(hub.y, 22.0, 98.0)
		var needles := 17
		for i in needles:
			var a := main_ang + (float(i) / float(needles - 1) - 0.5) * 2.15 + rng.randf_range(-0.10, 0.10)
			var ln := rng.randf_range(22.0, 40.0)
			var ex := clampf(hub.x + cos(a) * ln, 4.0, 124.0)
			var ey := clampf(hub.y + sin(a) * ln * 0.92 + rng.randf_range(-2.0, 4.0), 4.0, 120.0)
			var shade := rng.randf_range(0.78, 1.06)
			_capsule(cv, hub.x, hub.y, ex, ey, 0.95, 0.30, _c_scale(base, shade))
		# 顶部短针
		for i in 7:
			var a2 := main_ang + rng.randf_range(-1.1, 1.1)
			var ln2 := rng.randf_range(13.0, 24.0)
			_capsule(cv, hub.x, hub.y, clampf(hub.x + cos(a2) * ln2, 4.0, 124.0), clampf(hub.y + sin(a2) * ln2, 4.0, 120.0), 0.8, 0.28, _c_scale(base, rng.randf_range(0.76, 1.0)))


static func _paint_bamboo(cv: FloatCanvas) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6311
	var base := Color(0.90, 0.99, 0.82)
	_capsule(cv, 64.0, 126.0, 62.0, 86.0, 1.8, 1.0, Color(0.62, 0.74, 0.48))
	for i in 7:
		var t := float(i) / 6.0
		var a := -PI * 0.5 + (t - 0.5) * 1.85 + rng.randf_range(-0.08, 0.08)
		var root := Vector2(62.0 + (t - 0.5) * 8.0, 92.0 - absf(t - 0.5) * 10.0)
		var ln := rng.randf_range(46.0, 72.0)
		var cx := root.x + cos(a) * ln * 0.55
		var cy := root.y + sin(a) * ln * 0.55
		cx = clampf(cx, 16.0, 112.0)
		cy = clampf(cy, 16.0, 80.0)
		_leaf(cv, cx, cy, minf(ln, 78.0), rng.randf_range(8.5, 12.5), a + rng.randf_range(-0.15, 0.15), _c_scale(base, rng.randf_range(0.82, 1.06)), 1.0, true)


static func _paint_grass(cv: FloatCanvas, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7403 + variant * 97
	var base := Color(0.90, 0.99, 0.84) if variant == 0 else Color(0.96, 0.99, 0.78)
	# 细、短、更密的草叶：34 / 28 根主叶 + 16 根根部短叶，细长弯曲避免“尖刺感”
	var blades := 34 if variant == 0 else 28
	for i in blades:
		var x := 64.0 + rng.randf_range(-42.0, 42.0)
		var h := rng.randf_range(34.0, 104.0)
		if variant == 1:
			h *= 1.12
		var sway := rng.randf_range(-1.7, 1.7)
		var width := rng.randf_range(1.5, 2.8)
		var ang := rng.randf_range(-15.0, 15.0)
		var shade := rng.randf_range(0.76, 1.08)
		var col := _c_scale(base, shade)
		# 25% 草叶偏黄绿 / 枯黄，让草丛颜色不再单一
		if rng.randf() < 0.25:
			col = Color(col.r, col.g * rng.randf_range(0.90, 0.97), col.b * rng.randf_range(0.66, 0.84))
		_grass_blade(cv, x, 127.0, h, sway, width, ang, col, 1.0)
	# 根部短草填底，让草丛根部更密、不再是一撮孤立尖刺
	for i in 16:
		var x := 64.0 + rng.randf_range(-44.0, 44.0)
		var w := rng.randf_range(1.3, 2.4)
		var col2 := _c_scale(base, rng.randf_range(0.66, 0.94))
		if rng.randf() < 0.22:
			col2 = Color(col2.r, col2.g * 0.93, col2.b * 0.74)
		_grass_blade(cv, x, 127.0, rng.randf_range(14.0, 36.0), rng.randf_range(-1.6, 1.6), w, rng.randf_range(-22.0, 22.0), col2, 1.0)


static func _paint_fern(cv: FloatCanvas) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8501
	var base := Color(0.86, 0.97, 0.78)
	# 中央叶轴（略弯）
	var points: Array[Vector2] = []
	for i in 9:
		var t := float(i) / 8.0
		points.append(Vector2(64.0 + sin(t * 1.6) * 7.0, 126.0 - t * 112.0))
	for i in points.size() - 1:
		_capsule(cv, points[i].x, points[i].y, points[i + 1].x, points[i + 1].y, 2.0 - float(i) * 0.14, 1.9 - float(i + 1) * 0.14, Color(0.66, 0.78, 0.52))
	# 羽片：沿叶轴成对伸出，越靠近梢部越短
	for i in range(1, 8):
		var t := float(i) / 8.0
		var p := Vector2(64.0 + sin(t * 1.6) * 7.0, 126.0 - t * 112.0)
		var ln := lerpf(34.0, 12.0, t)
		for side: float in [-1.0, 1.0]:
			var a := -PI * 0.5 + side * (1.12 - t * 0.42) + rng.randf_range(-0.08, 0.08)
			var cx := p.x + cos(a) * ln * 0.5
			var cy := p.y + sin(a) * ln * 0.5 * 0.92
			cx = clampf(cx, 10.0, 118.0)
			cy = clampf(cy, 8.0, 122.0)
			_leaf(cv, cx, cy, ln, maxf(ln * 0.34, 5.5), a, _c_scale(base, rng.randf_range(0.82, 1.04)), 1.0, false)


static func _paint_reed(cv: FloatCanvas) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9601
	var base := Color(0.90, 0.97, 0.78)
	for i in 8:
		var x := 64.0 + rng.randf_range(-22.0, 22.0)
		_grass_blade(cv, x, 127.0, rng.randf_range(70.0, 118.0), rng.randf_range(-1.8, 1.8), rng.randf_range(3.2, 5.4), rng.randf_range(-16.0, 16.0), _c_scale(base, rng.randf_range(0.82, 1.05)), 1.0)


static func _build_atlas() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(ATLAS_W * ATLAS_H * 4)
	data.fill(0)
	var rects := [
		[0, 0, RECT_BROAD], [1, 0, RECT_NEEDLE], [2, 0, RECT_BAMBOO], [3, 0, RECT_GRASS],
		[0, 1, RECT_FERN], [1, 1, RECT_REED], [2, 1, RECT_BROAD_B], [3, 1, RECT_GRASS_B],
	]
	for item in rects:
		var qx: int = int(item[0])
		var qy: int = int(item[1])
		var cv := FloatCanvas.new()
		match qx + qy * 4:
			0:
				_paint_broad(cv, 0)
			1:
				_paint_needle(cv)
			2:
				_paint_bamboo(cv)
			3:
				_paint_grass(cv, 0)
			4:
				_paint_fern(cv)
			5:
				_paint_reed(cv)
			6:
				_paint_broad(cv, 1)
			7:
				_paint_grass(cv, 1)
		var ox := qx * Q
		var oy := qy * Q
		for y in Q:
			for x in Q:
				var si := (y * Q + x) * 4
				var di := ((oy + y) * ATLAS_W + (ox + x)) * 4
				var a: float = cv.px[si + 3]
				if a <= 0.001:
					continue
				data[di] = int(clampf(cv.px[si], 0.0, 1.0) * 255.0)
				data[di + 1] = int(clampf(cv.px[si + 1], 0.0, 1.0) * 255.0)
				data[di + 2] = int(clampf(cv.px[si + 2], 0.0, 1.0) * 255.0)
				data[di + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(ATLAS_W, ATLAS_H, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ============================================================================
# 云 / 雾 / 粒子 / 纸纹
# ============================================================================

static func _build_cloud_soft() -> ImageTexture:
	var size := 128
	var data := PackedByteArray()
	data.resize(size * size * 4)
	# 横向铺展的层状云片：多个扁椭圆云团叠合成一条云带，再用 fbm 侵蚀出絮状边缘，
	# 避免规则圆球 / 棉球感；底部略冷、顶部略亮。
	var blobs := [
		[0.50, 0.56, 0.44, 0.20], [0.27, 0.58, 0.27, 0.15], [0.73, 0.55, 0.29, 0.16],
		[0.43, 0.46, 0.25, 0.14], [0.63, 0.63, 0.24, 0.12], [0.38, 0.64, 0.22, 0.10],
		[0.86, 0.61, 0.16, 0.09], [0.14, 0.62, 0.15, 0.08],
	]
	for y in size:
		for x in size:
			var u := (float(x) + 0.5) / float(size)
			var v := (float(y) + 0.5) / float(size)
			var dens := 0.0
			for b in blobs:
				var dx := (u - float(b[0])) / float(b[2])
				var dy := (v - float(b[1])) / float(b[3])
				var dd := sqrt(dx * dx + dy * dy)
				dens = maxf(dens, 1.0 - smoothstep(0.30, 1.0, dd))
			var n := _fbm(u * 4.6 + 3.1, v * 8.2 - 1.7, 141, 4)
			var n2 := _fbm(u * 9.5 + 0.4, v * 15.0 + 2.2, 173, 3)
			var wisp := dens * (0.52 + n * 0.86) * (0.86 + n2 * 0.34)
			var a := smoothstep(0.20, 0.66, wisp)
			# 边界淡出，避免贴图边缘被裁出直线
			var edge := smoothstep(0.0, 0.10, u) * smoothstep(0.0, 0.10, 1.0 - u) * smoothstep(0.0, 0.14, v) * smoothstep(0.0, 0.14, 1.0 - v)
			a *= edge
			# 上亮下冷：顶部受晨光，底部偏蓝灰
			var top_w := 1.0 - smoothstep(0.32, 0.82, v)
			var bright := 0.80 + 0.20 * top_w + (n - 0.5) * 0.12
			var warm := 0.06 * top_w
			var i := (y * size + x) * 4
			data[i] = int(clampf((0.93 + warm) * bright, 0.0, 1.0) * 255.0)
			data[i + 1] = int(clampf((0.95 + warm * 0.5) * bright, 0.0, 1.0) * 255.0)
			data[i + 2] = int(clampf(0.98 * bright, 0.0, 1.0) * 255.0)
			data[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _build_mist_radial() -> ImageTexture:
	var size := 128
	var data := PackedByteArray()
	data.resize(size * size * 4)
	for y in size:
		for x in size:
			var u := ((float(x) + 0.5) / float(size) - 0.5) * 2.0
			var v := ((float(y) + 0.5) / float(size) - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			# 径向渐变 + 轻微不规则边缘（避免呆板正圆）
			var n := _fbm(u * 2.2 + 8.0, v * 2.2 - 3.0, 211, 3)
			var rr := r * (0.88 + 0.22 * n)
			var a := 1.0 - smoothstep(0.18, 1.0, rr)
			a = a * a * (3.0 - 2.0 * a)
			var i := (y * size + x) * 4
			data[i] = 255
			data[i + 1] = 255
			data[i + 2] = 255
			data[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _build_particle_soft() -> ImageTexture:
	var size := 64
	var data := PackedByteArray()
	data.resize(size * size * 4)
	for y in size:
		for x in size:
			var u := ((float(x) + 0.5) / float(size) - 0.5) * 2.0
			var v := ((float(y) + 0.5) / float(size) - 0.5) * 2.0
			var r := clampf(sqrt(u * u + v * v), 0.0, 1.0)
			var a := pow(1.0 - r, 1.8)
			var i := (y * size + x) * 4
			data[i] = 255
			data[i + 1] = 255
			data[i + 2] = 255
			data[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _build_paper() -> ImageTexture:
	var size := 256
	var data := PackedByteArray()
	data.resize(size * size * 4)
	for y in size:
		for x in size:
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			# 大尺度纸浆云斑 + 中尺度颗粒 + 细纤维
			var n1 := _fbm(u * 5.0, v * 5.0, 311, 4)
			var n2 := _fbm(u * 24.0 + 4.0, v * 24.0 - 2.0, 337, 3)
			var grain := _hash2(float(x) * 1.37, float(y) * 2.11, 353)
			var fiber := 0.5 + 0.5 * sin((u * 17.0 + v * 9.0) * 6.283 + n1 * 5.0)
			var val := 0.50 + (n1 - 0.5) * 0.34 + (n2 - 0.5) * 0.20 + (grain - 0.5) * 0.10 + (fiber - 0.5) * 0.06
			val = clampf(val, 0.0, 1.0)
			var i := (y * size + x) * 4
			data[i] = int(val * 255.0)
			data[i + 1] = int(clampf(val * 0.985 + 0.008, 0.0, 1.0) * 255.0)
			data[i + 2] = int(clampf(val * 0.955 + 0.018, 0.0, 1.0) * 255.0)
			data[i + 3] = 255
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
