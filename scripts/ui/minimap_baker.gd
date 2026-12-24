class_name MinimapBaker
extends RefCounted

## 小地图俯视底图烘焙（512×512，1m/px，覆盖青丘原 -256..256）。
## 读取地形加密表面高度 + TerrainSplat 的生物群系 / 路径权重，生成手绘地图感的俯视图：
## - 林冠深绿 / 草甸黄绿 / 石滩浅沙 / 山岩青灰 / 山顶月白 的大色块；
## - 西北向光的山体明暗、崖壁提亮、10m 等高线、纸质颗粒；
## - 水面按深浅分层 + 岸线浅滩 / 浪沫过渡 + 路径土色与压实亮心；
## - 190 个视觉树点画成深色树冠（带受光点与投影）。
## 只做一次性烘焙，运行时缓存；像素数据直接写字节数组，避免逐像素 get_pixel 的开销。

const SIZE := 512
const HALF := 256.0

static var _cached: ImageTexture


static func get_map(generator: QingqiuTerrainGenerator, tree_points: Array = []) -> ImageTexture:
	if _cached != null:
		return _cached
	_cached = _bake(generator, tree_points)
	return _cached


static func _bake(generator: QingqiuTerrainGenerator, tree_points: Array) -> ImageTexture:
	var textures: Dictionary = TerrainSplat.get_textures(generator)
	var splat_tex: ImageTexture = textures["splat"]
	var path_tex: ImageTexture = textures["path"]
	var splat_img := splat_tex.get_image()
	var path_img := path_tex.get_image()
	if splat_img.is_compressed():
		splat_img.decompress()
	if path_img.is_compressed():
		path_img.decompress()
	if splat_img.get_format() != Image.FORMAT_RGBA8:
		splat_img.convert(Image.FORMAT_RGBA8)
	if path_img.get_format() != Image.FORMAT_RGBA8:
		path_img.convert(Image.FORMAT_RGBA8)
	var splat := splat_img.get_data()
	var path_mask := path_img.get_data()

	# 高度网格（SIZE+1，便于求中心差分坡度阴影）
	var hs := PackedFloat32Array()
	hs.resize((SIZE + 1) * (SIZE + 1))
	for iy in SIZE + 1:
		var z := -HALF + float(iy)
		var row := iy * (SIZE + 1)
		for ix in SIZE + 1:
			hs[row + ix] = generator.surface_height(-HALF + float(ix), z)

	var palette := _make_palette()
	var c_water_deep: Color = palette["water_deep"]
	var c_water_mid: Color = palette["water_mid"]
	var c_water_light: Color = palette["water_light"]
	var c_shore: Color = palette["shore"]
	var c_foam: Color = palette["foam"]
	var c_forest: Color = palette["forest"]
	var c_forest_light: Color = palette["forest_light"]
	var c_meadow: Color = palette["meadow"]
	var c_meadow_light: Color = palette["meadow_light"]
	var c_meadow_ochre: Color = palette["meadow_ochre"]
	var c_beach: Color = palette["beach"]
	var c_beach_light: Color = palette["beach_light"]
	var c_rock: Color = palette["rock"]
	var c_rock_high: Color = palette["rock_high"]
	var c_snow: Color = palette["snow"]
	var c_path: Color = palette["path"]
	var c_path_light: Color = palette["path_light"]
	var water := QingqiuTerrainGenerator.WATER_LEVEL

	# 不规则色斑噪声（比固定正弦更自然；每像素一次内置噪声调用，成本可接受）
	var patch_noise := FastNoiseLite.new()
	patch_noise.seed = 20261223
	patch_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patch_noise.frequency = 0.012
	patch_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	patch_noise.fractal_octaves = 3
	patch_noise.fractal_lacunarity = 2.0
	patch_noise.fractal_gain = 0.5

	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 3)
	var stride := SIZE + 1
	for iy in SIZE:
		var z := -HALF + float(iy) + 0.5
		var row := iy * stride
		var splat_row := iy * SIZE * 4
		var out_row := iy * SIZE * 3
		for ix in SIZE:
			var x := -HALF + float(ix) + 0.5
			var i := row + ix
			var h := hs[i]
			# 注意：高度网格 stride 是 SIZE+1，而 splat / path 贴图是 SIZE 宽，索引必须分开算。
			var si := splat_row + ix * 4
			var wf := float(splat[si]) * 0.0039215686
			var wb := float(splat[si + 2]) * 0.0039215686
			var wr := float(splat[si + 3]) * 0.0039215686

			# 大尺度色斑（草甸黄绿 / 赭黄、林下透光）
			var patch := clampf(0.5 + 0.5 * patch_noise.get_noise_2d(x, z), 0.0, 1.0)
			# 用色斑噪声只扰动区域边缘，得到自然的林缘 / 滩缘 / 山脚，而不是标准圆斑。
			var edge_noise := (patch - 0.5) * 0.30
			var wf_eff := clampf(wf + edge_noise * smoothstep(0.02, 0.32, wf), 0.0, 1.0)
			var wb_eff := clampf(wb + edge_noise * smoothstep(0.02, 0.32, wb), 0.0, 1.0)
			var wr_eff := clampf(wr + edge_noise * 0.85 * smoothstep(0.02, 0.32, wr), 0.0, 1.0)
			var meadow_col := c_meadow.lerp(c_meadow_light, smoothstep(0.40, 0.84, patch) * 0.62)
			meadow_col = meadow_col.lerp(c_meadow_ochre, smoothstep(0.66, 0.94, 1.0 - patch) * 0.34)
			var forest_col := c_forest.lerp(c_forest_light, smoothstep(0.30, 0.86, patch) * 0.62)
			var col := meadow_col.lerp(forest_col, smoothstep(0.04, 0.82, wf_eff))
			if wb > 0.002:
				col = col.lerp(c_beach.lerp(c_beach_light, patch * 0.55), smoothstep(0.05, 0.82, wb_eff))
			if wr > 0.002:
				col = col.lerp(c_rock, smoothstep(0.08, 0.78, wr_eff))

			# 高海拔：青灰岩 → 月白积雪
			if h > 36.0:
				col = col.lerp(c_rock_high, smoothstep(36.0, 68.0, h) * (0.30 + wr * 0.55))
			if h > 58.0:
				col = col.lerp(c_snow, smoothstep(58.0, 80.0, h) * 0.92)

			# 坡度：西北向光山体明暗；陡崖带出一点岩色
			var gx := 0.0
			var gz := 0.0
			if ix >= 2 and ix <= SIZE - 3:
				gx = (hs[i + 2] - hs[i - 2]) * 0.25
			if iy >= 2 and iy <= SIZE - 3:
				gz = (hs[i + stride * 2] - hs[i - stride * 2]) * 0.25
			var shade := clampf(1.0 + (gx + gz) * 0.085, 0.56, 1.36)
			var slope := clampf(sqrt(gx * gx + gz * gz), 0.0, 8.0)
			if slope > 1.3 and h > water + 0.2:
				col = col.lerp(c_rock, clampf((slope - 1.3) * 0.16, 0.0, 0.38))

			# 水面 / 岸线
			if h <= water + 1.15:
				if h <= water:
					var depth := clampf((water - h) / 5.2, 0.0, 1.0)
					col = c_water_mid.lerp(c_water_deep, smoothstep(0.06, 0.72, depth))
					col = col.lerp(c_water_light, (1.0 - smoothstep(0.0, 0.5, depth)) * 0.55)
					# 水面波光
					var wave := 0.5 + 0.5 * sin(x * 0.9 + z * 0.32 + sin(z * 0.19) * 1.8)
					col = col.lerp(c_water_light, wave * 0.07)
					# 近岸浪沫
					col = col.lerp(c_foam, (1.0 - smoothstep(0.0, 0.22, depth)) * 0.42)
					shade = lerpf(1.0, shade, 0.35)
				else:
					var shore_t := 1.0 - smoothstep(0.0, 1.15, h - water)
					col = col.lerp(c_shore, shore_t * 0.80)
					col = col.lerp(c_foam, (1.0 - smoothstep(0.0, 0.32, h - water)) * 0.30)

			# 招摇林土路：压过草色，中心更亮（踩实的土心）
			if h > water + 0.2:
				var pw := float(path_mask[si]) * 0.0039215686
				# 路径只有约 3m 宽，在小地图上略作膨胀，让土路色块一眼可见。
				if pw < 0.62:
					var p_best := pw
					if ix > 0:
						p_best = maxf(p_best, float(path_mask[si - 4]) * 0.0039215686)
					if ix < SIZE - 1:
						p_best = maxf(p_best, float(path_mask[si + 4]) * 0.0039215686)
					if iy > 0:
						p_best = maxf(p_best, float(path_mask[si - SIZE * 4]) * 0.0039215686)
					if iy < SIZE - 1:
						p_best = maxf(p_best, float(path_mask[si + SIZE * 4]) * 0.0039215686)
					pw = p_best
				if pw > 0.02:
					col = col.lerp(c_path, smoothstep(0.08, 0.62, pw) * 0.92)
					col = col.lerp(c_path_light, smoothstep(0.55, 0.94, pw) * 0.40)

			# 10m 等高线（只落在陆地上，很克制）
			if h > water + 1.5:
				var hmod := fposmod(h, 10.0)
				var contour := minf(hmod, 10.0 - hmod)
				if contour < 0.17:
					col = col.darkened(0.09)

			# 山体明暗 + 纸质颗粒
			col = Color(col.r * shade, col.g * shade, col.b * shade)
			var grain := sin(float(ix) * 12.9898 + float(iy) * 78.233) * 43758.5453
			grain -= floor(grain)
			var gv := 0.965 + grain * 0.07
			var o := out_row + ix * 3
			data[o] = int(clampf(col.r * gv, 0.0, 1.0) * 255.0)
			data[o + 1] = int(clampf(col.g * gv, 0.0, 1.0) * 255.0)
			data[o + 2] = int(clampf(col.b * gv, 0.0, 1.0) * 255.0)

	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, data)
	_paint_tree_canopies(img, tree_points)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_palette() -> Dictionary:
	return {
		"water_deep": Color(0.10, 0.26, 0.33),
		"water_mid": Color(0.17, 0.37, 0.41),
		"water_light": Color(0.36, 0.56, 0.53),
		"shore": Color(0.72, 0.65, 0.47),
		"foam": Color(0.88, 0.88, 0.80),
		"forest": Color(0.16, 0.27, 0.18),
		"forest_light": Color(0.27, 0.40, 0.24),
		"meadow": Color(0.45, 0.55, 0.31),
		"meadow_light": Color(0.58, 0.64, 0.38),
		"meadow_ochre": Color(0.60, 0.52, 0.31),
		"beach": Color(0.68, 0.58, 0.40),
		"beach_light": Color(0.80, 0.70, 0.48),
		"rock": Color(0.40, 0.44, 0.44),
		"rock_high": Color(0.56, 0.60, 0.60),
		"snow": Color(0.86, 0.87, 0.83),
		"path": Color(0.58, 0.43, 0.26),
		"path_light": Color(0.72, 0.57, 0.36),
	}


static func _paint_tree_canopies(img: Image, tree_points: Array) -> void:
	var canopy := Color(0.10, 0.17, 0.10)
	var canopy_light := Color(0.44, 0.56, 0.30)
	var canopy_warm := Color(0.58, 0.58, 0.30)
	var index := 0
	for tp in tree_points:
		index += 1
		var p: Vector2 = tp
		var px := int(floor(p.x + HALF))
		var py := int(floor(p.y + HALF))
		if px < 4 or py < 4 or px >= SIZE - 4 or py >= SIZE - 4:
			continue
		# 投影
		_merge_pixel(img, px + 1, py + 1, Color(0.0, 0.0, 0.0), 0.34)
		# 树冠十字（3×3）
		for off in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_merge_pixel(img, px + off.x, py + off.y, canopy, 0.76)
		# 受光点
		_merge_pixel(img, px - 1, py - 1, canopy_light if index % 3 != 0 else canopy_warm, 0.62)
		# 少数大树再加一圈冠幅，让林冠有疏密层次
		if index % 4 == 0:
			for off in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1)]:
				_merge_pixel(img, px + off.x, py + off.y, canopy, 0.58)
			_merge_pixel(img, px - 2, py - 2, canopy_light, 0.5)
		_merge_pixel(img, px, py - 2, canopy_light, 0.32)


static func _merge_pixel(img: Image, x: int, y: int, col: Color, amount: float) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	var c := img.get_pixel(x, y)
	img.set_pixel(x, y, c.lerp(col, amount))
