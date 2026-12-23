class_name MinimapBaker
extends RefCounted

## 小地图俯视底图烘焙（512×512，1m/px，覆盖青丘原 -256..256）。
## 读取地形加密表面高度 + TerrainSplat 的生物群系 / 路径权重，生成带山地阴影的俯视图；
## 再把 190 个视觉树点画成深色树点。只做一次性烘焙，运行时缓存。

const SIZE := 512
const HALF := 256.0

static var _cached: ImageTexture


static func get_map(generator: QingqiuTerrainGenerator, tree_points: Array = []) -> ImageTexture:
	if _cached != null:
		return _cached
	_cached = _bake(generator, tree_points)
	return _cached


static func _bake(generator: QingqiuTerrainGenerator, tree_points: Array) -> ImageTexture:
	var splat_tex: ImageTexture = TerrainSplat.get_textures(generator)["splat"]
	var path_tex: ImageTexture = TerrainSplat.get_textures(generator)["path"]
	var splat_img := splat_tex.get_image()
	var path_img := path_tex.get_image()
	if splat_img.is_compressed():
		splat_img.decompress()
	if path_img.is_compressed():
		path_img.decompress()

	# 先采样高度网格（SIZE+1 以便求坡度阴影）
	var hs := PackedFloat32Array()
	hs.resize((SIZE + 1) * (SIZE + 1))
	for iy in SIZE + 1:
		var z := -HALF + float(iy)
		for ix in SIZE + 1:
			var x := -HALF + float(ix)
			hs[iy * (SIZE + 1) + ix] = generator.surface_height(x, z)

	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var water := QingqiuTerrainGenerator.WATER_LEVEL
	var c_water := Color(0.14, 0.33, 0.36)
	var c_shallow := Color(0.28, 0.47, 0.43)
	var c_forest := Color(0.22, 0.31, 0.17)
	var c_meadow := Color(0.42, 0.50, 0.27)
	var c_sand := Color(0.63, 0.57, 0.40)
	var c_rock := Color(0.42, 0.45, 0.43)
	var c_snow := Color(0.82, 0.84, 0.83)
	var c_path := Color(0.56, 0.45, 0.31)
	var c_gold := Color(0.72, 0.56, 0.22)
	for iy in SIZE:
		var z := -HALF + float(iy) + 0.5
		for ix in SIZE:
			var x := -HALF + float(ix) + 0.5
			var h := hs[iy * (SIZE + 1) + ix]
			var sx := (hs[iy * (SIZE + 1) + ix + 1] - hs[iy * (SIZE + 1) + ix - 1]) if ix > 0 and ix < SIZE - 1 else 0.0
			var sz := (hs[(iy + 1) * (SIZE + 1) + ix] - hs[(iy - 1) * (SIZE + 1) + ix]) if iy > 0 and iy < SIZE - 1 else 0.0
			var w := splat_img.get_pixel(ix, iy)
			var wf := w.r
			var wm := w.g
			var wb := w.b
			var wr := w.a
			var col := c_meadow
			col = col.lerp(c_forest, clampf(wf * 1.15, 0.0, 1.0))
			col = col.lerp(c_sand, clampf(wb * 1.2, 0.0, 1.0))
			col = col.lerp(c_rock, clampf(wr * 1.15, 0.0, 1.0))
			if h > 58.0:
				col = col.lerp(c_snow, smoothstep(58.0, 76.0, h))
			if h <= water + 0.05:
				var depth := clampf((water - h) / 5.0, 0.0, 1.0)
				col = c_shallow.lerp(c_water, depth)
			# 山地阴影（西北向光，东南向暗）
			var slope := (sx * 0.7 + sz * 0.7) / 2.0
			var shade := clampf(1.0 - slope * 0.16, 0.68, 1.24)
			# 轻微颗粒
			var n := sin(x * 0.73 + z * 1.31) * 0.5 + sin(x * 1.9 - z * 0.87) * 0.5
			shade *= 0.96 + n * 0.05
			col = Color(col.r * shade, col.g * shade, col.b * shade)
			# 招摇林土路
			var pw := path_img.get_pixel(ix, iy).r
			if pw > 0.25 and h > water + 0.2:
				col = col.lerp(c_path, smoothstep(0.25, 0.8, pw) * 0.9)
			img.set_pixel(ix, iy, col)
	# 视觉树点：森林里点出深色树冠点，让密林层次可读
	for tp in tree_points:
		var p: Vector2 = tp
		var px := int(floor(p.x + HALF))
		var py := int(floor(p.y + HALF))
		if px < 1 or py < 1 or px >= SIZE - 1 or py >= SIZE - 1:
			continue
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if abs(ox) + abs(oy) > 1:
					continue
				var c := img.get_pixel(px + ox, py + oy)
				var dot := c_gold if (px + py) % 11 == 0 else Color(0.12, 0.19, 0.10)
				img.set_pixel(px + ox, py + oy, c.lerp(dot, 0.72))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
