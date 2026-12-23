class_name QingqiuTerrainGenerator
extends RefCounted

## 青丘原低模地形生成器。
##
## 使用固定 seed 的 FastNoiseLite + 解析高度函数，生成 512m × 512m、4m 网格的
## 平面着色地形网格（128×128 格，共 32768 个三角面），同一 seed 的结果完全一致。
## 坐标约定：+X 为东，+Z 为南，+Y 为高度。

const DEFAULT_SEED: int = 20261223
const MAP_SIZE: float = 512.0
const HALF_SIZE: float = 256.0
const CELL_SIZE: float = 4.0
const CELL_COUNT: int = 128
const GRID_SIZE: int = 129
# 渲染 / 碰撞用的加密网格（2.048m，250×250 格，125000 三角 ≤ 13 万预算）。
# 旧的 4m 网格（heights / ground_height）保留用于所有布局判定，保证 240 资源点、
# 190 视觉树与 50 棵桂树的 X/Z 位置逐点不变。
const RENDER_CELL_SIZE: float = 2.048
const RENDER_CELL_COUNT: int = 250
const RENDER_GRID_SIZE: int = 251
const TERRAIN_SHADER_PATH := "res://scripts/visuals/terrain.gdshader"

const WATER_LEVEL: float = 3.0
const BASE_HEIGHT: float = 6.0
const SPAWN_HEIGHT: float = 4.0

# 五地标区域中心（X, Z）
const BEACH_CENTER := Vector2(114.0, 124.0)      # 石滩（东南低处，出生点）
const MEADOW_CENTER := Vector2(5.0, 12.0)        # 青丘草甸（中部）
const FOREST_CENTER := Vector2(-82.0, -72.0)     # 招摇林（西北起伏）
const POND_CENTER := Vector2(-145.0, 62.0)       # 飞瀑潭（西侧低洼）
const MOUNTAIN_CENTER := Vector2(-150.0, -150.0) # 青丘山（西北高地）
const WATERFALL_TOP := Vector2(-189.0, 62.0)     # 瀑布崖顶（水潭西侧）

const SPAWN_POINT := Vector2(100.0, 110.0)  # 石滩西北缘，面向草甸与青丘山
const ALTAR_POINT := MOUNTAIN_CENTER

const MEADOW_RADIUS: float = 135.0
const FOREST_RADIUS: float = 95.0
const MOUNTAIN_RADIUS: float = 120.0
const POND_RADIUS: float = 64.0
const BEACH_RADIUS: float = 52.0
const WATERFALL_RADIUS: float = 52.0
const SPAWN_FLAT_RADIUS: float = 12.0
const SUMMIT_RADIUS: float = 30.0
const SUMMIT_FLAT_RADIUS: float = 16.0
const SUMMIT_HEIGHT: float = 80.0

# 青绿山水色板（降饱和：石绿 / 青绿 / 赭黄，避免荧光绿）
const COLOR_BASE := Color(0.48, 0.62, 0.40)             # 草地基础石绿
const COLOR_MEADOW := Color(0.58, 0.72, 0.43)           # 草甸石绿
const COLOR_MEADOW_LIGHT := Color(0.78, 0.80, 0.48)     # 草甸黄绿斑块
const COLOR_MEADOW_OCHRE := Color(0.86, 0.72, 0.45)     # 草甸赭黄斑块
const COLOR_FOREST := Color(0.18, 0.34, 0.26)           # 林下深绿
const COLOR_FOREST_LIGHT := Color(0.27, 0.44, 0.29)     # 林下透光绿
const COLOR_MOUNTAIN := Color(0.34, 0.50, 0.58)         # 山体青蓝
const COLOR_MOUNTAIN_HIGH := Color(0.54, 0.66, 0.72)    # 高海拔浅青
const COLOR_CLIFF := Color(0.55, 0.43, 0.31)            # 崖壁赭石
const COLOR_CLIFF_LIGHT := Color(0.72, 0.56, 0.38)      # 崖壁亮赭
const COLOR_CLIFF_DARK := Color(0.38, 0.33, 0.28)       # 崖壁岩层暗带
const COLOR_BEACH := Color(1.0, 0.87, 0.63)             # 石滩浅赭
const COLOR_BEACH_LIGHT := Color(1.0, 0.94, 0.74)       # 石滩亮沙
const COLOR_POND_BED := Color(0.09, 0.27, 0.34)         # 水潭深底
const COLOR_SHALLOW := Color(0.40, 0.60, 0.56)          # 水边浅青
const COLOR_SHORE := Color(0.90, 0.83, 0.66)            # 水边浅沙
const COLOR_SUMMIT := Color(0.94, 0.95, 0.96)           # 山顶月白积雪

# 青丘山主峰之外的五座次级峰（相对 MOUNTAIN_CENTER 的 X/Z 偏移、高度、半径）
const MOUNTAIN_PEAKS: Array[Array] = [
	[-38.0, -20.0, 15.0, 34.0],
	[26.0, -34.0, 12.5, 30.0],
	[-12.0, 34.0, 11.0, 28.0],
	[-44.0, 24.0, 9.0, 25.0],
	[40.0, 18.0, 8.0, 24.0],
]

var seed_value: int = DEFAULT_SEED
var heights: PackedFloat32Array = PackedFloat32Array()
var render_heights: PackedFloat32Array = PackedFloat32Array()

var _noise_low: FastNoiseLite
var _noise_detail: FastNoiseLite
var _noise_ridge: FastNoiseLite
var _noise_peaks: FastNoiseLite

var _build_vertices: PackedVector3Array
var _build_normals: PackedVector3Array
var _build_colors: PackedColorArray
var _build_rng: RandomNumberGenerator


func _init(p_seed: int = DEFAULT_SEED) -> void:
	seed_value = p_seed
	_setup_noise()
	generate()


func _setup_noise() -> void:
	_noise_low = FastNoiseLite.new()
	_noise_low.seed = seed_value
	_noise_low.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_low.frequency = 0.0065
	_noise_low.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_low.fractal_octaves = 4
	_noise_low.fractal_lacunarity = 2.0
	_noise_low.fractal_gain = 0.5

	_noise_detail = FastNoiseLite.new()
	_noise_detail.seed = seed_value + 17
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise_detail.frequency = 0.022
	_noise_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_detail.fractal_octaves = 2
	_noise_detail.fractal_lacunarity = 2.0
	_noise_detail.fractal_gain = 0.5

	_noise_ridge = FastNoiseLite.new()
	_noise_ridge.seed = seed_value + 53
	_noise_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_ridge.frequency = 0.012
	_noise_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise_ridge.fractal_octaves = 4
	_noise_ridge.fractal_lacunarity = 2.0
	_noise_ridge.fractal_gain = 0.5

	_noise_peaks = FastNoiseLite.new()
	_noise_peaks.seed = seed_value + 71
	_noise_peaks.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise_peaks.frequency = 0.021
	_noise_peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise_peaks.fractal_octaves = 3
	_noise_peaks.fractal_lacunarity = 2.0
	_noise_peaks.fractal_gain = 0.45


## 预计算旧 4m 布局网格（129×129）与加密渲染网格（251×251）的高度。
func generate() -> void:
	heights.resize(GRID_SIZE * GRID_SIZE)
	for iz in GRID_SIZE:
		var z := -HALF_SIZE + float(iz) * CELL_SIZE
		var row := iz * GRID_SIZE
		for ix in GRID_SIZE:
			var x := -HALF_SIZE + float(ix) * CELL_SIZE
			heights[row + ix] = _raw_height(x, z)
	render_heights.resize(RENDER_GRID_SIZE * RENDER_GRID_SIZE)
	for iz in RENDER_GRID_SIZE:
		var z := -HALF_SIZE + float(iz) * RENDER_CELL_SIZE
		var row := iz * RENDER_GRID_SIZE
		for ix in RENDER_GRID_SIZE:
			var x := -HALF_SIZE + float(ix) * RENDER_CELL_SIZE
			render_heights[row + ix] = _raw_height(x, z)


func get_seed() -> int:
	return seed_value


## 渲染与碰撞网格的三角数（2.048m 加密网格：250×250×2 = 125000）。
func get_triangle_count() -> int:
	return RENDER_CELL_COUNT * RENDER_CELL_COUNT * 2


## 加密渲染网格（2.048m）上的精确表面高度；物体贴地、出生点与碰撞均使用此高度。
func surface_height(x: float, z: float) -> float:
	var fx := clampf((x + HALF_SIZE) / RENDER_CELL_SIZE, 0.0, float(RENDER_CELL_COUNT))
	var fz := clampf((z + HALF_SIZE) / RENDER_CELL_SIZE, 0.0, float(RENDER_CELL_COUNT))
	var ix := mini(int(floor(fx)), RENDER_CELL_COUNT - 1)
	var iz := mini(int(floor(fz)), RENDER_CELL_COUNT - 1)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var i00 := iz * RENDER_GRID_SIZE + ix
	var h00 := render_heights[i00]
	var h10 := render_heights[i00 + 1]
	var h01 := render_heights[i00 + RENDER_GRID_SIZE]
	var h11 := render_heights[i00 + RENDER_GRID_SIZE + 1]
	if ((ix + iz) & 1) == 0:
		if tx + tz <= 1.0:
			return h00 + (h10 - h00) * tx + (h01 - h00) * tz
		var u := 1.0 - tx
		var v := 1.0 - tz
		return h11 + (h01 - h11) * u + (h10 - h11) * v
	if tz >= tx:
		return h00 + (h11 - h00) * tx + (h01 - h00) * (tz - tx)
	return h00 + (h10 - h00) * (tx - tz) + (h11 - h00) * tz


## 解析高度函数；与网格采样高度一致（误差只在三角面插值范围内）。
func height_at(x: float, z: float) -> float:
	return _raw_height(x, z)


## 按地形网格三角面精确插值取高度，用于摆放物体与出生点。
func ground_height(x: float, z: float) -> float:
	var fx := clampf((x + HALF_SIZE) / CELL_SIZE, 0.0, float(CELL_COUNT))
	var fz := clampf((z + HALF_SIZE) / CELL_SIZE, 0.0, float(CELL_COUNT))
	var ix := mini(int(floor(fx)), CELL_COUNT - 1)
	var iz := mini(int(floor(fz)), CELL_COUNT - 1)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var i00 := iz * GRID_SIZE + ix
	var h00 := heights[i00]
	var h10 := heights[i00 + 1]
	var h01 := heights[i00 + GRID_SIZE]
	var h11 := heights[i00 + GRID_SIZE + 1]
	if ((ix + iz) & 1) == 0:
		# 对角线 (1,0)-(0,1)
		if tx + tz <= 1.0:
			return h00 + (h10 - h00) * tx + (h01 - h00) * tz
		var u := 1.0 - tx
		var v := 1.0 - tz
		return h11 + (h01 - h11) * u + (h10 - h11) * v
	# 对角线 (0,0)-(1,1)
	if tz >= tx:
		return h00 + (h11 - h00) * tx + (h01 - h00) * (tz - tx)
	return h00 + (h10 - h00) * (tx - tz) + (h11 - h00) * tz


func get_spawn_position() -> Vector3:
	return Vector3(
		SPAWN_POINT.x,
		surface_height(SPAWN_POINT.x, SPAWN_POINT.y),
		SPAWN_POINT.y
	)


func landmark_points() -> Dictionary:
	return {
		"石滩": Vector3(BEACH_CENTER.x, surface_height(BEACH_CENTER.x, BEACH_CENTER.y), BEACH_CENTER.y),
		"青丘草甸": Vector3(MEADOW_CENTER.x, surface_height(MEADOW_CENTER.x, MEADOW_CENTER.y), MEADOW_CENTER.y),
		"招摇林": Vector3(FOREST_CENTER.x, surface_height(FOREST_CENTER.x, FOREST_CENTER.y), FOREST_CENTER.y),
		"飞瀑潭": Vector3(POND_CENTER.x, surface_height(POND_CENTER.x, POND_CENTER.y), POND_CENTER.y),
		"青丘山": Vector3(MOUNTAIN_CENTER.x, surface_height(MOUNTAIN_CENTER.x, MOUNTAIN_CENTER.y), MOUNTAIN_CENTER.y),
	}


func region_weight(point: Vector2, region: String) -> float:
	match region:
		"beach":
			return _region_weight(point, BEACH_CENTER, BEACH_RADIUS)
		"meadow":
			return _region_weight(point, MEADOW_CENTER, MEADOW_RADIUS)
		"forest":
			return _region_weight(point, FOREST_CENTER, FOREST_RADIUS)
		"pond":
			return _region_weight(point, POND_CENTER, POND_RADIUS)
		"mountain":
			return _region_weight(point, MOUNTAIN_CENTER, MOUNTAIN_RADIUS)
		"summit":
			return _region_weight(point, MOUNTAIN_CENTER, SUMMIT_RADIUS)
	return 0.0


func _region_weight(point: Vector2, center: Vector2, radius: float) -> float:
	var t := clampf(1.0 - point.distance_to(center) / radius, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _raw_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var meadow_w := _region_weight(p, MEADOW_CENTER, MEADOW_RADIUS)
	var forest_w := _region_weight(p, FOREST_CENTER, FOREST_RADIUS)
	var mountain_w := _region_weight(p, MOUNTAIN_CENTER, MOUNTAIN_RADIUS)
	var pond_w := _region_weight(p, POND_CENTER, POND_RADIUS)
	var beach_w := _region_weight(p, BEACH_CENTER, BEACH_RADIUS)
	var waterfall_w := _region_weight(p, WATERFALL_TOP, WATERFALL_RADIUS)
	var spawn_flat := _region_weight(p, SPAWN_POINT, SPAWN_FLAT_RADIUS)

	var low := _noise_low.get_noise_2d(x, z)
	var detail := _noise_detail.get_noise_2d(x, z)
	var ridge := clampf(_noise_ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
	var peaks := clampf(_noise_peaks.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)

	var h := BASE_HEIGHT
	# 草甸平缓：压低噪声起伏
	h += low * 2.2 * (1.0 - meadow_w * 0.65)
	h += detail * 0.9 * (1.0 - meadow_w * 0.5) * (1.0 - pond_w)
	h += meadow_w * 2.6

	# 招摇林：中等起伏（高度公式保持不变，确保 190 棵视觉树与 50 棵可砍桂树布局稳定）
	h += forest_w * 14.0
	h += detail * 3.0 * forest_w
	h += low * 4.0 * forest_w

	# 青丘山：陡峭高山 + 山脊噪声
	var mountain_core := pow(mountain_w, 1.65)
	h += mountain_core * 58.0
	h += ridge * 7.5 * mountain_core
	h += detail * 3.2 * mountain_w

	# 飞瀑潭：低洼水盆 + 西侧瀑布崖
	h -= pond_w * 12.5
	h += waterfall_w * 9.5
	h += detail * 1.4 * waterfall_w

	# 青丘山次级峰簇：在主峰周围塑出多峰 / 陡崖轮廓（远离 summit flat 处生效）
	var peak_mask := smoothstep(0.62, 0.85, mountain_w)
	if peak_mask > 0.0:
		for peak in MOUNTAIN_PEAKS:
			var px: float = MOUNTAIN_CENTER.x + float(peak[0])
			var pz: float = MOUNTAIN_CENTER.y + float(peak[1])
			var pd := Vector2(x - px, z - pz).length()
			var pr: float = float(peak[3])
			var g := exp(-pow(pd / pr, 2.0) * 1.7)
			h += float(peak[2]) * g * peak_mask

	# 石滩：东南低台地
	h -= beach_w * 2.1
	h += detail * 1.2 * beach_w

	# --- 美术完善：更自然的起伏（在远离招摇林资源布局处生效，保持 50 棵桂树位置不变） ---
	# 草甸：进一步压平噪声，叠加很缓的丘陵起伏；forest_w >= 0.20 区域完全不变。
	var meadow_delta_mask := meadow_w * clampf(1.0 - smoothstep(0.05, 0.20, forest_w), 0.0, 1.0)
	if meadow_delta_mask > 0.0:
		var roll := sin(x * 0.042 + low * 2.2) * 0.34 + cos(z * 0.036 - low * 1.7) * 0.28
		h += meadow_delta_mask * (roll - low * 0.42 - detail * 0.30)

	# 青丘山：只在 mountain_w >= 0.60 的高处加山脊线、山嘴与峰簇（其余区域高度不变）。
	var mountain_delta_mask := smoothstep(0.60, 0.80, mountain_w)
	if mountain_delta_mask > 0.0:
		var angle := atan2(z - MOUNTAIN_CENTER.y, x - MOUNTAIN_CENTER.x)
		var spur := pow(maxf(0.0, sin(angle * 5.0 + low * 3.0)), 3.0)
		var spike := pow(peaks, 1.6)
		h += mountain_delta_mask * mountain_core * (ridge * 5.0 + spur * 4.5 + spike * 8.0)

	# 石滩：很轻的沙地起伏，让台地不死板。
	var beach_delta := beach_w * (1.0 - spawn_flat) * (1.0 - meadow_w * 0.5)
	if beach_delta > 0.0:
		h += beach_delta * (sin(x * 0.09 + low * 1.5) * 0.16 + cos(z * 0.11 - low) * 0.13)

	# 飞瀑潭：水线附近做出很缓的浅滩过渡（远离瀑布崖处生效）。
	var shelf := smoothstep(0.20, 0.42, pond_w) * (1.0 - smoothstep(0.48, 0.70, pond_w))
	shelf *= (1.0 - waterfall_w)
	if shelf > 0.0:
		h = lerpf(h, WATER_LEVEL - 0.35, shelf * 0.35)

	# 出生点整平
	h = lerpf(h, SPAWN_HEIGHT, spawn_flat)

	# 山顶祭坛平台整平：13m 半径内完全整平，向外 24m 平滑过渡到山体
	var altar_dist := p.distance_to(ALTAR_POINT)
	var summit_flat := 1.0 - smoothstep(13.0, 24.0, altar_dist)
	h = lerpf(h, SUMMIT_HEIGHT, summit_flat)

	# 水潭中心保证低于水面
	if pond_w > 0.55:
		h = minf(h, WATER_LEVEL - 1.5 * pond_w)
	return h


## 顶点色（青绿山水色板 + 草甸 / 林下 / 崖壁 / 水底分带 + 雪线），alpha 存顶点 AO。
func _vertex_color(x: float, z: float, altitude: float, normal: Vector3, ao: float) -> Color:
	var p := Vector2(x, z)
	var meadow_w := _region_weight(p, MEADOW_CENTER, MEADOW_RADIUS)
	var forest_w := _region_weight(p, FOREST_CENTER, FOREST_RADIUS)
	var mountain_w := _region_weight(p, MOUNTAIN_CENTER, MOUNTAIN_RADIUS)
	var pond_w := _region_weight(p, POND_CENTER, POND_RADIUS)
	var beach_w := _region_weight(p, BEACH_CENTER, BEACH_RADIUS)
	var summit_w := _region_weight(p, ALTAR_POINT, SUMMIT_RADIUS)

	var patch := clampf(_noise_detail.get_noise_2d(x * 0.5, z * 0.5) * 0.5 + 0.5, 0.0, 1.0)
	var meadow_mix := clampf(meadow_w * 1.3, 0.0, 1.0)
	var col := COLOR_BASE.lerp(COLOR_MEADOW, meadow_mix)
	# 草甸分带：大尺度黄绿斑块 + 赭黄斑块（浅绿 / 黄绿 / 赭黄交错）
	var band := clampf(_noise_detail.get_noise_2d(x * 0.35 + 120.0, z * 0.35 - 80.0) * 0.5 + 0.5, 0.0, 1.0)
	var ochre_band := clampf(_noise_low.get_noise_2d(x * 1.7 + 310.0, z * 1.7 + 150.0) * 0.5 + 0.5, 0.0, 1.0)
	col = col.lerp(COLOR_MEADOW_LIGHT, smoothstep(0.45, 0.68, band) * 0.72 * meadow_mix)
	col = col.lerp(COLOR_MEADOW_OCHRE, smoothstep(0.50, 0.72, ochre_band) * 0.62 * meadow_mix)
	# 草甸中等尺度色斑（约 25–35m），让近景草甸有黄绿 / 赭黄层次
	var patch_small := clampf(_noise_peaks.get_noise_2d(x * 1.15 + 55.0, z * 1.15 - 20.0) * 0.5 + 0.5, 0.0, 1.0)
	col = col.lerp(COLOR_MEADOW_LIGHT, smoothstep(0.48, 0.70, patch_small) * 0.58 * meadow_mix)
	col = col.lerp(COLOR_MEADOW_OCHRE, smoothstep(0.66, 0.85, patch_small) * 0.52 * meadow_mix)
	# 草地大范围色带（非林下 / 非山体处也有浅绿 / 赭黄变化）
	var open_mix := clampf(1.0 - meadow_mix, 0.0, 1.0)
	col = col.lerp(COLOR_BASE.lerp(COLOR_MEADOW_LIGHT, 0.55), smoothstep(0.46, 0.68, band) * 0.42 * open_mix)
	col = col.lerp(COLOR_MEADOW_OCHRE, smoothstep(0.58, 0.78, ochre_band) * 0.40 * open_mix)

	# 招摇林地表：林下深绿 + 透光浅绿斑块
	var forest_mix := clampf(forest_w * 1.4, 0.0, 1.0)
	col = col.lerp(COLOR_FOREST, forest_mix)
	col = col.lerp(COLOR_FOREST_LIGHT, smoothstep(0.40, 0.70, band) * 0.36 * forest_mix)

	# 青丘山：随海拔青蓝 → 浅青 → 月白积雪（雪线随坡度与噪声自然起伏）
	var high := clampf((altitude - 22.0) / 34.0, 0.0, 1.0)
	var snow_noise := (_noise_detail.get_noise_2d(x * 1.3 + 77.0, z * 1.3 - 31.0) * 0.5 + 0.5)
	var snow_line := 56.0 + snow_noise * 7.0
	var snow := smoothstep(snow_line, snow_line + 10.0, altitude) * (0.40 + 0.60 * clampf(normal.y, 0.0, 1.0))
	# 雪线以下山体青色，立面上部向浅青过渡
	var mountain_col := COLOR_MOUNTAIN.lerp(COLOR_MOUNTAIN_HIGH, high * 0.80)
	mountain_col = mountain_col.lerp(COLOR_SUMMIT, clampf(snow, 0.0, 1.0) * 0.88)
	var mountain_mix := clampf(maxf(smoothstep(0.35, 0.85, mountain_w) * 0.95, (altitude - 28.0) / 20.0), 0.0, 1.0)
	col = col.lerp(mountain_col, mountain_mix)

	# 陡坡崖壁：赭石 + 岩层条带（按海拔 + 噪声分层，暗带 / 亮带）
	var steep := clampf((0.84 - normal.y) / 0.26, 0.0, 1.0)
	var strata := 0.5 + 0.5 * sin(altitude * 0.95 + snow_noise * 5.0 + patch * 1.6)
	var cliff_col := COLOR_CLIFF.lerp(COLOR_CLIFF_LIGHT, strata * 0.72)
	cliff_col = cliff_col.lerp(COLOR_CLIFF_DARK, smoothstep(0.72, 0.95, 1.0 - strata) * 0.55)
	col = col.lerp(cliff_col, steep * 0.82 * (1.0 - clampf(snow, 0.0, 1.0) * 0.82))

	# 石滩赭色 + 近水湿沙深一档
	var beach_col := COLOR_BEACH.lerp(COLOR_BEACH_LIGHT, patch * 0.55)
	col = col.lerp(beach_col, clampf(beach_w * 1.35, 0.0, 1.0))

	# 飞瀑潭：水边浅沙 → 浅青 → 深青水底
	var shore_band := clampf(1.0 - absf(altitude - (WATER_LEVEL + 0.35)) / 1.6, 0.0, 1.0)
	var shore_mix := clampf(pond_w * 3.0, 0.0, 1.0) * shore_band
	col = col.lerp(COLOR_SHORE, shore_mix * 0.9)
	if altitude < WATER_LEVEL + 0.35:
		var depth := clampf((WATER_LEVEL + 0.35 - altitude) / 5.0, 0.0, 1.0)
		col = col.lerp(COLOR_SHALLOW, smoothstep(0.0, 0.28, depth))
		col = col.lerp(COLOR_POND_BED, smoothstep(0.22, 0.80, depth) * clampf(maxf(pond_w * 1.2, depth), 0.0, 1.0))

	# 山顶祭坛区：月白积雪岩面
	var summit_mix := clampf(summit_w * 1.15, 0.0, 1.0) * smoothstep(66.0, 76.0, altitude)
	col = col.lerp(COLOR_SUMMIT, summit_mix)

	# 逐顶点轻微水墨斑驳（取代逐面随机，避免出现大块纯色三角）
	var mottle := clampf(_noise_peaks.get_noise_2d(x * 2.4 + 13.0, z * 2.4 - 7.0) * 0.5 + 0.5, 0.0, 1.0)
	var v := 0.93 + 0.12 * mottle
	return Color(
		clampf(col.r * v, 0.0, 1.0),
		clampf(col.g * v, 0.0, 1.0),
		clampf(col.b * v, 0.0, 1.0),
		clampf(ao, 0.0, 1.0)
	)


## 顶点 AO：邻域平均高度高于自身（沟壑 / 山脚）变暗，山脊略提亮；陡坡再压暗。
func _vertex_ao(ix: int, iz: int, h: float, normal: Vector3) -> float:
	var avg := 0.0
	var count := 0
	for r in [2, 5]:
		var rr: int = r
		for o in [Vector2i(-rr, 0), Vector2i(rr, 0), Vector2i(0, -rr), Vector2i(0, rr),
				Vector2i(-rr, -rr), Vector2i(rr, -rr), Vector2i(-rr, rr), Vector2i(rr, rr)]:
			var ox: int = clampi(ix + int(o.x), 0, RENDER_GRID_SIZE - 1)
			var oz: int = clampi(iz + int(o.y), 0, RENDER_GRID_SIZE - 1)
			avg += render_heights[oz * RENDER_GRID_SIZE + ox]
			count += 1
	avg /= float(count)
	var concave := maxf(0.0, avg - h)
	var ridge := maxf(0.0, h - avg)
	var ao := 1.0 - concave * 0.20 + ridge * 0.05
	# 坡度遮蔽：越陡越暗（山脚 / 崖壁体积感）
	ao *= lerpf(0.86, 1.0, clampf(normal.y, 0.0, 1.0))
	return clampf(ao, 0.52, 1.06)


## 生成加密平滑地形网格：251×251 共享顶点 + 平滑法线 + 顶点色（alpha=AO）+ 125000 三角。
func build_mesh() -> ArrayMesh:
	var count := RENDER_GRID_SIZE * RENDER_GRID_SIZE
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	var cell := RENDER_CELL_SIZE
	var rg := RENDER_GRID_SIZE
	for iz in rg:
		var z := -HALF_SIZE + float(iz) * cell
		for ix in rg:
			var x := -HALF_SIZE + float(ix) * cell
			var i := iz * rg + ix
			var h := render_heights[i]
			var ixm := maxi(ix - 1, 0)
			var ixp := mini(ix + 1, rg - 1)
			var izm := maxi(iz - 1, 0)
			var izp := mini(iz + 1, rg - 1)
			var dx := (render_heights[iz * rg + ixp] - render_heights[iz * rg + ixm]) / (float(ixp - ixm) * cell)
			var dz := (render_heights[izp * rg + ix] - render_heights[izm * rg + ix]) / (float(izp - izm) * cell)
			var normal := Vector3(-dx, 1.0, -dz).normalized()
			var ao := _vertex_ao(ix, iz, h, normal)
			vertices[i] = Vector3(x, h, z)
			normals[i] = normal
			colors[i] = _vertex_color(x, z, h, normal, ao)

	var indices := PackedInt32Array()
	indices.resize(RENDER_CELL_COUNT * RENDER_CELL_COUNT * 6)
	var w := 0
	for iz in RENDER_CELL_COUNT:
		for ix in RENDER_CELL_COUNT:
			var i00 := iz * rg + ix
			var i10 := i00 + 1
			var i01 := i00 + rg
			var i11 := i01 + 1
			if ((ix + iz) & 1) == 0:
				# 对角线 (1,0)-(0,1)，法线朝上
				indices[w] = i00
				indices[w + 1] = i01
				indices[w + 2] = i10
				indices[w + 3] = i10
				indices[w + 4] = i01
				indices[w + 5] = i11
			else:
				# 对角线 (0,0)-(1,1)
				indices[w] = i00
				indices[w + 1] = i01
				indices[w + 2] = i11
				indices[w + 3] = i00
				indices[w + 4] = i11
				indices[w + 5] = i10
			w += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 与渲染网格完全一致的碰撞三角面（朝上，加密 2.048m 网格）。
func build_collision_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	var tri_count := RENDER_CELL_COUNT * RENDER_CELL_COUNT * 2
	faces.resize(tri_count * 3)
	var w := 0
	var cell := RENDER_CELL_SIZE
	var rg := RENDER_GRID_SIZE
	for iz in RENDER_CELL_COUNT:
		var z0 := -HALF_SIZE + float(iz) * cell
		var z1 := z0 + cell
		for ix in RENDER_CELL_COUNT:
			var x0 := -HALF_SIZE + float(ix) * cell
			var x1 := x0 + cell
			var i00 := iz * rg + ix
			var h00 := render_heights[i00]
			var h10 := render_heights[i00 + 1]
			var h01 := render_heights[i00 + rg]
			var h11 := render_heights[i00 + rg + 1]
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)
			if ((ix + iz) & 1) == 0:
				w = _write_collision_face(faces, w, p00, p01, p10)
				w = _write_collision_face(faces, w, p10, p01, p11)
			else:
				w = _write_collision_face(faces, w, p00, p01, p11)
				w = _write_collision_face(faces, w, p00, p11, p10)
	return faces


func _write_collision_face(faces: PackedVector3Array, w: int, a: Vector3, b: Vector3, c: Vector3) -> int:
	var n := (b - a).cross(c - a)
	if n.y < 0.0:
		var tmp := b
		b = c
		c = tmp
	faces[w] = a
	faces[w + 1] = b
	faces[w + 2] = c
	return w + 3


func build_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(TERRAIN_SHADER_PATH)
	mat.set_shader_parameter("paper_tex", ProceduralTextures.get_paper())
	var splat := TerrainSplat.get_textures(self)
	mat.set_shader_parameter("splat_tex", splat["splat"])
	mat.set_shader_parameter("path_tex", splat["path"])
	mat.set_shader_parameter("grass_tex", AITextures.get_texture("grass_meadow"))
	mat.set_shader_parameter("forest_tex", AITextures.get_texture("ground_forest"))
	mat.set_shader_parameter("sand_tex", AITextures.get_texture("ground_sand"))
	mat.set_shader_parameter("rock_tex", AITextures.get_texture("rock_moss"))
	return mat
