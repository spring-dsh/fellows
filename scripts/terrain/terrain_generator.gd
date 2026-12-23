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
const SUMMIT_HEIGHT: float = 63.5

# 青绿山水色板
const COLOR_BASE := Color(0.52, 0.72, 0.54)
const COLOR_MEADOW := Color(0.72, 0.94, 0.58)
const COLOR_MEADOW_LIGHT := Color(0.92, 0.98, 0.62)
const COLOR_FOREST := Color(0.32, 0.64, 0.40)
const COLOR_MOUNTAIN := Color(0.45, 0.70, 0.80)
const COLOR_MOUNTAIN_HIGH := Color(0.85, 0.91, 0.93)
const COLOR_CLIFF := Color(0.38, 0.50, 0.58)
const COLOR_BEACH := Color(0.98, 0.82, 0.55)
const COLOR_BEACH_LIGHT := Color(1.0, 0.93, 0.70)
const COLOR_POND_BED := Color(0.12, 0.42, 0.50)
const COLOR_SHORE := Color(0.68, 0.75, 0.54)
const COLOR_SUMMIT := Color(0.92, 0.94, 0.95)

var seed_value: int = DEFAULT_SEED
var heights: PackedFloat32Array = PackedFloat32Array()

var _noise_low: FastNoiseLite
var _noise_detail: FastNoiseLite
var _noise_ridge: FastNoiseLite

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


## 预计算 129×129 的高度网格，供网格、碰撞与出生点采样使用。
func generate() -> void:
	heights.resize(GRID_SIZE * GRID_SIZE)
	for iz in GRID_SIZE:
		var z := -HALF_SIZE + float(iz) * CELL_SIZE
		var row := iz * GRID_SIZE
		for ix in GRID_SIZE:
			var x := -HALF_SIZE + float(ix) * CELL_SIZE
			heights[row + ix] = _raw_height(x, z)


func get_seed() -> int:
	return seed_value


func get_triangle_count() -> int:
	return CELL_COUNT * CELL_COUNT * 2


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
		ground_height(SPAWN_POINT.x, SPAWN_POINT.y),
		SPAWN_POINT.y
	)


func landmark_points() -> Dictionary:
	return {
		"石滩": Vector3(BEACH_CENTER.x, ground_height(BEACH_CENTER.x, BEACH_CENTER.y), BEACH_CENTER.y),
		"青丘草甸": Vector3(MEADOW_CENTER.x, ground_height(MEADOW_CENTER.x, MEADOW_CENTER.y), MEADOW_CENTER.y),
		"招摇林": Vector3(FOREST_CENTER.x, ground_height(FOREST_CENTER.x, FOREST_CENTER.y), FOREST_CENTER.y),
		"飞瀑潭": Vector3(POND_CENTER.x, ground_height(POND_CENTER.x, POND_CENTER.y), POND_CENTER.y),
		"青丘山": Vector3(MOUNTAIN_CENTER.x, ground_height(MOUNTAIN_CENTER.x, MOUNTAIN_CENTER.y), MOUNTAIN_CENTER.y),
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

	var h := BASE_HEIGHT
	# 草甸平缓：压低噪声起伏
	h += low * 2.2 * (1.0 - meadow_w * 0.65)
	h += detail * 0.9 * (1.0 - meadow_w * 0.5) * (1.0 - pond_w)
	h += meadow_w * 2.6

	# 招摇林：中等起伏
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

	# 石滩：东南低台地
	h -= beach_w * 2.1
	h += detail * 1.2 * beach_w

	# 出生点整平
	h = lerpf(h, SPAWN_HEIGHT, spawn_flat)

	# 山顶祭坛平台整平
	var summit_flat := _region_weight(p, ALTAR_POINT, SUMMIT_FLAT_RADIUS)
	h = lerpf(h, SUMMIT_HEIGHT, summit_flat)

	# 水潭中心保证低于水面
	if pond_w > 0.55:
		h = minf(h, WATER_LEVEL - 1.5 * pond_w)
	return h


func _face_color(center: Vector3, normal: Vector3, rng: RandomNumberGenerator) -> Color:
	var p := Vector2(center.x, center.z)
	var meadow_w := _region_weight(p, MEADOW_CENTER, MEADOW_RADIUS)
	var forest_w := _region_weight(p, FOREST_CENTER, FOREST_RADIUS)
	var mountain_w := _region_weight(p, MOUNTAIN_CENTER, MOUNTAIN_RADIUS)
	var pond_w := _region_weight(p, POND_CENTER, POND_RADIUS)
	var beach_w := _region_weight(p, BEACH_CENTER, BEACH_RADIUS)
	var summit_w := _region_weight(p, ALTAR_POINT, SUMMIT_RADIUS)

	var patch := clampf(_noise_detail.get_noise_2d(center.x * 0.5, center.z * 0.5) * 0.5 + 0.5, 0.0, 1.0)
	var meadow_mix := clampf(meadow_w * 1.25, 0.0, 1.0)
	var col := COLOR_BASE.lerp(COLOR_MEADOW, meadow_mix)
	# 草甸鹅黄绿斑块
	col = col.lerp(COLOR_MEADOW_LIGHT, patch * 0.35 * meadow_mix)

	# 招摇林地表
	col = col.lerp(COLOR_FOREST, clampf(forest_w * 1.35, 0.0, 1.0))

	# 青丘山：随海拔由青蓝过渡到浅青灰
	var altitude := clampf((center.y - 18.0) / 34.0, 0.0, 1.0)
	var mountain_col := COLOR_MOUNTAIN.lerp(COLOR_MOUNTAIN_HIGH, altitude * 0.85)
	var mountain_mix := clampf(maxf(mountain_w * 1.5, (center.y - 24.0) / 18.0), 0.0, 1.0)
	col = col.lerp(mountain_col, mountain_mix)

	# 陡坡露岩
	var steep := clampf((0.86 - normal.y) / 0.30, 0.0, 1.0)
	col = col.lerp(COLOR_CLIFF, steep * 0.72)

	# 石滩赭色
	var beach_col := COLOR_BEACH.lerp(COLOR_BEACH_LIGHT, patch * 0.45)
	col = col.lerp(beach_col, clampf(beach_w * 1.35, 0.0, 1.0))

	# 飞瀑潭水岸与水底
	col = col.lerp(COLOR_SHORE, clampf(pond_w * 1.2, 0.0, 1.0) * 0.55)
	if center.y < WATER_LEVEL + 1.2:
		var depth := clampf((WATER_LEVEL + 1.2 - center.y) / 6.0, 0.0, 1.0)
		col = col.lerp(COLOR_POND_BED, clampf(maxf(depth, pond_w * 0.6), 0.0, 1.0))

	# 山顶祭坛区浅色岩面
	col = col.lerp(COLOR_SUMMIT, clampf(summit_w * 1.2, 0.0, 1.0))

	# 逐面轻微明暗抖动，强化低模小三角面
	var v := rng.randf_range(0.90, 1.10)
	return Color(clampf(col.r * v, 0.0, 1.0), clampf(col.g * v, 0.0, 1.0), clampf(col.b * v, 0.0, 1.0), 1.0)


## 生成平面着色地形网格：每个三角面独立 3 个顶点，带逐面法线与顶点色。
func build_mesh() -> ArrayMesh:
	var tri_count := get_triangle_count()
	var vert_count := tri_count * 3
	_build_vertices = PackedVector3Array()
	_build_normals = PackedVector3Array()
	_build_colors = PackedColorArray()
	_build_vertices.resize(vert_count)
	_build_normals.resize(vert_count)
	_build_colors.resize(vert_count)
	_build_rng = RandomNumberGenerator.new()
	_build_rng.seed = seed_value

	var w := 0
	for iz in CELL_COUNT:
		var z0 := -HALF_SIZE + float(iz) * CELL_SIZE
		var z1 := z0 + CELL_SIZE
		for ix in CELL_COUNT:
			var x0 := -HALF_SIZE + float(ix) * CELL_SIZE
			var x1 := x0 + CELL_SIZE
			var i00 := iz * GRID_SIZE + ix
			var h00 := heights[i00]
			var h10 := heights[i00 + 1]
			var h01 := heights[i00 + GRID_SIZE]
			var h11 := heights[i00 + GRID_SIZE + 1]
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)
			if ((ix + iz) & 1) == 0:
				w = _write_face(w, p00, p10, p01)
				w = _write_face(w, p10, p11, p01)
			else:
				w = _write_face(w, p00, p10, p11)
				w = _write_face(w, p00, p11, p01)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _build_vertices
	arrays[Mesh.ARRAY_NORMAL] = _build_normals
	arrays[Mesh.ARRAY_COLOR] = _build_colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _write_face(w: int, a: Vector3, b: Vector3, c: Vector3) -> int:
	var n := (b - a).cross(c - a)
	if n.length_squared() <= 0.0000001:
		# 退化三角面兜底
		n = Vector3.UP
	else:
		n = n.normalized()
	if n.y < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	var col := _face_color((a + b + c) / 3.0, n, _build_rng)
	for v in [a, b, c]:
		_build_vertices[w] = v
		_build_normals[w] = n
		_build_colors[w] = col
		w += 1
	return w


## 与渲染网格完全一致的碰撞三角面（朝上）。
func build_collision_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	faces.resize(get_triangle_count() * 3)
	var w := 0
	for iz in CELL_COUNT:
		var z0 := -HALF_SIZE + float(iz) * CELL_SIZE
		var z1 := z0 + CELL_SIZE
		for ix in CELL_COUNT:
			var x0 := -HALF_SIZE + float(ix) * CELL_SIZE
			var x1 := x0 + CELL_SIZE
			var i00 := iz * GRID_SIZE + ix
			var p00 := Vector3(x0, heights[i00], z0)
			var p10 := Vector3(x1, heights[i00 + 1], z0)
			var p01 := Vector3(x0, heights[i00 + GRID_SIZE], z1)
			var p11 := Vector3(x1, heights[i00 + GRID_SIZE + 1], z1)
			if ((ix + iz) & 1) == 0:
				w = _write_collision_face(faces, w, p00, p10, p01)
				w = _write_collision_face(faces, w, p10, p11, p01)
			else:
				w = _write_collision_face(faces, w, p00, p10, p11)
				w = _write_collision_face(faces, w, p00, p11, p01)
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


func build_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.roughness = 0.95
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
