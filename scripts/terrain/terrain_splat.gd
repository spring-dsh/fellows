class_name TerrainSplat
extends RefCounted

## 地形贴图混合权重烘焙：
## - splat：R=招摇林林下、G=草甸、B=石滩沙地、A=青丘山岩地（512×512，1m/px）
## - path：R=招摇林踩出来的土路遮罩（512×512，1m/px）
## 仅用于地形 Shader 的新贴图体系混合；不改动高度、种子与任何布局。
## 路径控制点经探测避让 190 棵视觉树与 240 个资源点（最近树距约 2m）。

const SIZE := 512
const WORLD_SPAN := 512.0
const PATH_HALF_WIDTH := 1.55

const PATH_POINTS: Array[Vector2] = [
	Vector2(-110.0, -127.0),
	Vector2(-101.0, -116.0),
	Vector2(-94.0, -106.0),
	Vector2(-89.0, -98.0),
	Vector2(-86.0, -93.0),
	Vector2(-84.0, -89.0),
	Vector2(-82.2, -85.3),
	Vector2(-80.8, -82.0),
	Vector2(-79.8, -78.0),
	Vector2(-79.8, -74.8),
	Vector2(-79.8, -71.0),
	Vector2(-78.0, -69.5),
	Vector2(-74.0, -69.0),
]

static var _cache: Dictionary = {}


static func get_textures(generator: QingqiuTerrainGenerator) -> Dictionary:
	if _cache.has("splat") and _cache.has("path"):
		return _cache
	_cache["splat"] = _bake_splat(generator)
	_cache["path"] = _bake_path()
	return _cache


static func _bake_splat(generator: QingqiuTerrainGenerator) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	var step := WORLD_SPAN / float(SIZE)
	for iy in SIZE:
		var z := -256.0 + (float(iy) + 0.5) * step
		for ix in SIZE:
			var x := -256.0 + (float(ix) + 0.5) * step
			var p := Vector2(x, z)
			var wf := generator.region_weight(p, "forest")
			var wm := generator.region_weight(p, "meadow")
			var wb := generator.region_weight(p, "beach")
			var wr := generator.region_weight(p, "mountain")
			var wsum := maxf(wf + wm + wb + wr, 0.0001)
			wf /= wsum
			wm /= wsum
			wb /= wsum
			wr /= wsum
			# 越接近各区域中心权重越强；让权重之间平滑过渡
			var i := (iy * SIZE + ix) * 4
			data[i] = int(clampf(wf, 0.0, 1.0) * 255.0)
			data[i + 1] = int(clampf(wm, 0.0, 1.0) * 255.0)
			data[i + 2] = int(clampf(wb, 0.0, 1.0) * 255.0)
			data[i + 3] = int(clampf(wr, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_path() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	var step := WORLD_SPAN / float(SIZE)
	for iy in SIZE:
		var z := -256.0 + (float(iy) + 0.5) * step
		for ix in SIZE:
			var x := -256.0 + (float(ix) + 0.5) * step
			var p := Vector2(x, z)
			var d := distance_to_path(p)
			# 路径边缘用低频噪声做出不规则的踩踏边
			var edge_noise := sin(x * 0.37 + z * 0.21) * 0.32 + sin(x * 0.83 - z * 0.61 + 1.7) * 0.16
			var wobble := edge_noise + sin(x * 1.9 + z * 1.3) * 0.08
			var mask := 1.0 - smoothstep(PATH_HALF_WIDTH - 0.65, PATH_HALF_WIDTH + 0.75, d + wobble)
			# 路径两端渐隐，避免生硬截断
			var end_d := minf(
				p.distance_to(PATH_POINTS[0]),
				p.distance_to(PATH_POINTS[PATH_POINTS.size() - 1])
			)
			mask *= smoothstep(0.0, 1.0, clampf((end_d - 1.0) / 6.0, 0.0, 1.0))
			var i := (iy * SIZE + ix) * 4
			var v := int(clampf(mask, 0.0, 1.0) * 255.0)
			data[i] = v
			data[i + 1] = v
			data[i + 2] = v
			data[i + 3] = 255
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func distance_to_path(p: Vector2) -> float:
	var best := 1e9
	for i in PATH_POINTS.size() - 1:
		var a: Vector2 = PATH_POINTS[i]
		var b: Vector2 = PATH_POINTS[i + 1]
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.0001)
		var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		var q := a + ab * t
		best = minf(best, p.distance_to(q))
	return best


## 路径附近的草丛 / 蕨类 / 灌木 / 蘑菇 / 岩石避让判定。
static func near_path(p: Vector2, margin: float = 0.6) -> bool:
	return distance_to_path(p) < PATH_HALF_WIDTH + margin
