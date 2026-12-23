extends Node3D

## 青丘原低模地形节点：生成地形网格、碰撞、水面与地标占位物。
## 在 scenes/main.tscn 中挂载到 Terrain 节点；terrain_seed 可配置，默认 20261223。

@export var terrain_seed: int = 20261223

var generator: QingqiuTerrainGenerator
var _spawn_position := Vector3.ZERO
var _player: CharacterBody3D
var _respawn_check := 0.0
var _prop_material: StandardMaterial3D
var _water_material: StandardMaterial3D
var _waterfall_material: StandardMaterial3D
var _foam_material: StandardMaterial3D
var _visual_tree_points: Array[Vector2] = []
var _wildflower_count: int = 0


## 低模平面着色网格构建器：逐面法线与顶点色。
class FlatMeshBuilder:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3 = Vector3.ZERO) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 0.000001:
			return
		n = n.normalized()
		if outward != Vector3.ZERO and n.dot(outward) < 0.0:
			var tmp := b
			b = c
			c = tmp
			n = -n
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		normals.append(n)
		normals.append(n)
		normals.append(n)
		colors.append(color)
		colors.append(color)
		colors.append(color)

	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3 = Vector3.ZERO) -> void:
		add_triangle(a, b, c, color, outward)
		add_triangle(a, c, d, color, outward)

	func add_box(center: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
		var basis := Basis(Vector3.UP, yaw)
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var hz := size.z * 0.5
		var local_pts := [
			Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
			Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
		]
		var pts: Array[Vector3] = []
		for p in local_pts:
			pts.append(center + basis * p)
		var faces := [
			[0, 1, 2, 3, Vector3(0, 0, -1)],
			[5, 4, 7, 6, Vector3(0, 0, 1)],
			[4, 0, 3, 7, Vector3(-1, 0, 0)],
			[1, 5, 6, 2, Vector3(1, 0, 0)],
			[3, 2, 6, 7, Vector3(0, 1, 0)],
			[4, 5, 1, 0, Vector3(0, -1, 0)],
		]
		for f in faces:
			var out_local: Vector3 = f[4]
			var shade := 0.86
			if out_local.y > 0.5:
				shade = 1.0
			elif out_local.y < -0.5:
				shade = 0.62
			elif out_local.x < 0.0 or out_local.z < 0.0:
				shade = 0.78
			var face_col := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
			add_quad(pts[f[0]], pts[f[1]], pts[f[2]], pts[f[3]], face_col, basis * out_local)

	func add_prism(base: Vector3, radius_bottom: float, radius_top: float, height: float, segments: int, color: Color, yaw: float = 0.0, cap_top: bool = true) -> void:
		var top_center := base + Vector3(0.0, height, 0.0)
		for i in segments:
			var a0 := yaw + TAU * float(i) / float(segments)
			var a1 := yaw + TAU * float(i + 1) / float(segments)
			var dir0 := Vector3(cos(a0), 0.0, sin(a0))
			var dir1 := Vector3(cos(a1), 0.0, sin(a1))
			var b0 := base + dir0 * radius_bottom
			var b1 := base + dir1 * radius_bottom
			var t0 := top_center + dir0 * radius_top
			var t1 := top_center + dir1 * radius_top
			var outward := (dir0 + dir1).normalized()
			var shade := 0.92 if (i % 2) == 0 else 0.82
			var face_col := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
			add_quad(b0, b1, t1, t0, face_col, outward)
			if cap_top and radius_top > 0.001:
				var cap_col := Color(minf(color.r * 1.06, 1.0), minf(color.g * 1.06, 1.0), minf(color.b * 1.06, 1.0), color.a)
				add_triangle(top_center, t0, t1, cap_col, Vector3.UP)

	func add_cone(base_center: Vector3, radius: float, height: float, segments: int, color: Color, yaw: float = 0.0) -> void:
		var apex := base_center + Vector3(0.0, height, 0.0)
		for i in segments:
			var a0 := yaw + TAU * float(i) / float(segments)
			var a1 := yaw + TAU * float(i + 1) / float(segments)
			var dir0 := Vector3(cos(a0), 0.0, sin(a0))
			var dir1 := Vector3(cos(a1), 0.0, sin(a1))
			var p0 := base_center + dir0 * radius
			var p1 := base_center + dir1 * radius
			var outward := (dir0 + dir1).normalized() + Vector3(0.0, 0.35, 0.0)
			var shade := 1.0 - 0.10 * float(i % 3)
			var face_col := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
			add_triangle(p0, p1, apex, face_col, outward)

	func commit() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


func _ready() -> void:
	build()


func build() -> void:
	generator = QingqiuTerrainGenerator.new(terrain_seed)
	_spawn_position = generator.get_spawn_position()
	_build_ground()
	_build_water()
	_build_waterfall()
	_build_summit_altar()
	_build_beach_rocks()
	_build_forest()
	_build_grass()
	_build_bounds()
	_snap_reference_props()
	_place_player()


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_respawn_check += delta
	if _respawn_check < 0.25:
		return
	_respawn_check = 0.0
	if _player.global_position.y < -20.0:
		_player.global_position = _spawn_position + Vector3(0.0, 0.2, 0.0)
		_player.velocity = Vector3.ZERO


func _build_ground() -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "TerrainMesh"
	mesh_instance.mesh = generator.build_mesh()
	mesh_instance.material_override = generator.build_material()
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mesh_instance)

	var body := StaticBody3D.new()
	body.name = "Ground"
	var collision := CollisionShape3D.new()
	collision.name = "TerrainCollision"
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(generator.build_collision_faces())
	concave.backface_collision = true
	collision.shape = concave
	body.add_child(collision)
	add_child(body)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(132.0, 156.0)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var water := MeshInstance3D.new()
	water.name = "WaterSurface"
	water.mesh = plane
	water.material_override = _get_water_material()
	water.position = Vector3(
		QingqiuTerrainGenerator.POND_CENTER.x,
		QingqiuTerrainGenerator.WATER_LEVEL,
		QingqiuTerrainGenerator.POND_CENTER.y
	)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _build_waterfall() -> void:
	var pond_x := QingqiuTerrainGenerator.POND_CENTER.x
	var z := QingqiuTerrainGenerator.POND_CENTER.y
	var top_h := generator.ground_height(QingqiuTerrainGenerator.WATERFALL_TOP.x, z)
	var rock_builder := FlatMeshBuilder.new()
	var rock_main := Color(0.30, 0.47, 0.52)
	var rock_dark := Color(0.20, 0.34, 0.41)
	var rock_light := Color(0.46, 0.61, 0.63)
	var rock_ochre := Color(0.64, 0.45, 0.27)
	var moss_dark := Color(0.12, 0.34, 0.22)
	var moss_mid := Color(0.22, 0.46, 0.26)
	# 瀑布崖体：低模岩塔 + 肩部岩块 + 赭石基岩，压住水潭西缘
	rock_builder.add_prism(Vector3(pond_x - 38.2, -0.6, z), 6.6, 4.8, 11.7, 7, rock_main, 0.15, true)
	rock_builder.add_prism(Vector3(pond_x - 41.5, -0.6, z - 4.5), 5.2, 3.8, 13.7, 6, rock_dark, -0.35, true)
	rock_builder.add_prism(Vector3(pond_x - 35.8, -0.6, z + 4.7), 4.4, 3.0, 7.7, 6, rock_light, 0.55, true)
	rock_builder.add_prism(Vector3(pond_x - 36.0, -0.6, z - 4.8), 4.0, 2.8, 6.7, 6, rock_main, 0.95, true)
	# 基岩大石（赭石 / 浅岩色），压住水线
	rock_builder.add_prism(Vector3(pond_x - 33.6, 0.1, z - 4.2), 2.6, 1.5, 3.4, 5, rock_ochre, -0.3, true)
	rock_builder.add_prism(Vector3(pond_x - 33.4, 0.0, z + 4.7), 2.4, 1.6, 2.9, 5, rock_light, 0.35, true)
	rock_builder.add_prism(Vector3(pond_x - 34.8, 0.0, z + 1.8), 1.7, 1.0, 1.8, 5, rock_dark, 0.8, true)
	# 肩部苔藓 / 小灌木，衔接青绿山林
	rock_builder.add_prism(Vector3(pond_x - 35.8, 7.05, z + 4.7), 2.7, 1.9, 0.5, 6, moss_mid, 0.2, true)
	rock_builder.add_prism(Vector3(pond_x - 36.0, 6.05, z - 4.8), 2.4, 1.7, 0.45, 6, moss_dark, 0.6, true)
	rock_builder.add_cone(Vector3(pond_x - 37.6, 7.35, z + 5.4), 1.05, 2.0, 6, moss_dark, 0.3)
	rock_builder.add_cone(Vector3(pond_x - 38.4, 6.45, z - 5.2), 0.9, 1.7, 6, moss_mid, 0.7)
	var rocks := MeshInstance3D.new()
	rocks.name = "WaterfallCliff"
	rocks.mesh = rock_builder.commit()
	rocks.material_override = _get_prop_material()
	add_child(rocks)

	# 瀑布水帘：自崖顶跌入水潭的半透明水带
	var fall_builder := FlatMeshBuilder.new()
	var ribbon_x_top := pond_x - 32.4
	var ribbon_x_bottom := pond_x - 29.6
	var top_y := minf(top_h, 11.4)
	var bottom_y := QingqiuTerrainGenerator.WATER_LEVEL + 0.12
	var half_width := 2.3
	var segs := 4
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var y0 := lerpf(top_y, bottom_y, t0)
		var y1 := lerpf(top_y, bottom_y, t1)
		var x0 := lerpf(ribbon_x_top, ribbon_x_bottom, t0)
		var x1 := lerpf(ribbon_x_top, ribbon_x_bottom, t1)
		var p0 := Vector3(x0, y0, z - half_width)
		var p1 := Vector3(x0, y0, z + half_width)
		var p2 := Vector3(x1, y1, z + half_width)
		var p3 := Vector3(x1, y1, z - half_width)
		var col := Color(0.84, 0.94, 0.97).lerp(Color(0.93, 0.98, 1.0), t0)
		fall_builder.add_quad(p0, p1, p2, p3, col, Vector3(1.0, 0.0, 0.4))
	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	fall.mesh = fall_builder.commit()
	fall.material_override = _get_waterfall_material()
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)

	# 潭面落水白沫
	var foam := MeshInstance3D.new()
	foam.name = "WaterfallFoam"
	var foam_mesh := PlaneMesh.new()
	foam_mesh.size = Vector2(11.0, 9.0)
	foam.mesh = foam_mesh
	foam.material_override = _get_foam_material()
	foam.position = Vector3(pond_x - 27.2, QingqiuTerrainGenerator.WATER_LEVEL + 0.06, z)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)


func _build_summit_altar() -> void:
	var center := QingqiuTerrainGenerator.MOUNTAIN_CENTER
	var base_y := generator.ground_height(center.x, center.y)
	var builder := FlatMeshBuilder.new()
	var stone := Color(0.90, 0.94, 0.96)
	var stone_dark := Color(0.68, 0.78, 0.84)
	var ochre := Color(0.96, 0.80, 0.50)
	var origin := Vector3(center.x, base_y - 0.2, center.y)
	builder.add_prism(origin, 7.4, 6.8, 1.2, 8, stone, 0.0, true)
	builder.add_prism(origin + Vector3(0.0, 1.05, 0.0), 4.4, 4.1, 0.55, 8, stone_dark, 0.2, true)
	# 四角石柱
	for i in 4:
		var angle := PI * 0.25 + PI * 0.5 * float(i)
		var px := center.x + cos(angle) * 5.6
		var pz := center.y + sin(angle) * 5.6
		var py := generator.ground_height(px, pz) - 0.2
		builder.add_box(Vector3(px, py + 2.6, pz), Vector3(1.2, 5.2, 1.2), stone_dark, angle)
		builder.add_box(Vector3(px, py + 5.4, pz), Vector3(1.7, 0.5, 1.7), stone, angle)
	# 祭坛中心石台
	builder.add_box(Vector3(center.x, base_y + 2.1, center.y), Vector3(2.4, 1.5, 2.4), ochre, 0.4)
	var altar := MeshInstance3D.new()
	altar.name = "SummitAltar"
	altar.mesh = builder.commit()
	altar.material_override = _get_prop_material()
	add_child(altar)


func _build_beach_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 7
	var builder := FlatMeshBuilder.new()
	var colors := [
		Color(0.85, 0.70, 0.50),
		Color(0.72, 0.61, 0.48),
		Color(0.96, 0.84, 0.62),
		Color(0.62, 0.56, 0.48),
	]
	var center := QingqiuTerrainGenerator.BEACH_CENTER
	var placed := 0
	var attempts := 0
	while placed < 16 and attempts < 120:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(10.0, 50.0)
		var p := center + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 244.0 or absf(p.y) > 244.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.5:
			continue
		var radius := rng.randf_range(0.7, 2.1)
		var size := Vector3(radius * rng.randf_range(1.1, 1.8), radius * rng.randf_range(0.7, 1.1), radius * rng.randf_range(1.0, 1.6))
		var yaw := rng.randf() * TAU
		var col: Color = colors[rng.randi_range(0, colors.size() - 1)]
		builder.add_box(Vector3(p.x, h + size.y * 0.15, p.y), size, col, yaw)
		placed += 1
	var rocks := MeshInstance3D.new()
	rocks.name = "BeachRocks"
	rocks.mesh = builder.commit()
	rocks.material_override = _get_prop_material()
	add_child(rocks)


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 101
	_visual_tree_points.clear()
	# 两种树形：三层锥形针叶树 + 多团簇阔叶树；RNG 调用顺序与 v0.1.5 完全一致，
	# 保证 190 棵视觉树位置与可砍桂树避让结果不变。
	var conifers: Array[Transform3D] = []
	var clusters: Array[Transform3D] = []
	var target := 190
	var attempts := 0
	while conifers.size() + clusters.size() < target and attempts < 2200:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 6.0)
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 244.0 or absf(p.y) > 244.0:
			continue
		if generator.region_weight(p, "forest") < 0.28:
			continue
		if generator.region_weight(p, "mountain") > 0.55:
			continue
		if p.distance_to(QingqiuTerrainGenerator.POND_CENTER) < 58.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.8 or h > 38.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.62:
			continue
		var s := rng.randf_range(0.9, 1.65)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
		var tree_transform := Transform3D(basis, Vector3(p.x, h - 0.15, p.y))
		_visual_tree_points.append(p)
		var idx := conifers.size() + clusters.size()
		if idx % 5 < 3:
			conifers.append(tree_transform)
		else:
			clusters.append(tree_transform)

	var foliage_material: Material = FoliageVisuals.get_foliage_material()
	_add_multimesh("ForestTrees", conifers, FoliageVisuals.build_forest_tree_mesh(0), foliage_material, true)
	_add_multimesh("ForestTreesClusters", clusters, FoliageVisuals.build_forest_tree_mesh(1), foliage_material, true)


## 草甸 / 林下草丛与零星小花：MultiMesh 批量铺设（共 ~5200 簇草 + ~240 株小花）。
func _build_grass() -> void:
	_build_meadow_grass()
	_build_forest_grass()
	_build_wildflowers()


func _build_meadow_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 303
	var transforms: Array[Transform3D] = []
	var target := 4400
	var attempts := 0
	while transforms.size() < target and attempts < 50000:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * (QingqiuTerrainGenerator.MEADOW_RADIUS - 4.0)
		var p := QingqiuTerrainGenerator.MEADOW_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if not _is_grass_point_ok(p, 0):
			continue
		var h := generator.ground_height(p.x, p.y)
		var s := rng.randf_range(0.90, 1.60)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.22), s))
		transforms.append(Transform3D(basis, Vector3(p.x, h - 0.03, p.y)))
	_add_multimesh("MeadowGrass", transforms, FoliageVisuals.build_grass_tuft_mesh(0), FoliageVisuals.get_grass_material(0.07), false)


func _build_forest_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 404
	var transforms: Array[Transform3D] = []
	var target := 1600
	var attempts := 0
	while transforms.size() < target and attempts < 25000:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 6.0)
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if not _is_grass_point_ok(p, 1):
			continue
		var near_trunk := false
		for tree_point in _visual_tree_points:
			if p.distance_to(tree_point) < 0.95:
				near_trunk = true
				break
		if near_trunk:
			continue
		var h := generator.ground_height(p.x, p.y)
		var s := rng.randf_range(0.82, 1.48)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.2), s))
		transforms.append(Transform3D(basis, Vector3(p.x, h - 0.03, p.y)))
	_add_multimesh("ForestGrass", transforms, FoliageVisuals.build_grass_tuft_mesh(1), FoliageVisuals.get_grass_material(0.055), false)


func _is_grass_point_ok(p: Vector2, kind: int) -> bool:
	if absf(p.x) > QingqiuTerrainGenerator.HALF_SIZE - 8.0 or absf(p.y) > QingqiuTerrainGenerator.HALF_SIZE - 8.0:
		return false
	if generator.region_weight(p, "pond") > 0.12:
		return false
	if generator.region_weight(p, "mountain") > 0.32:
		return false
	if generator.region_weight(p, "beach") > 0.34:
		return false
	if kind == 0:
		if generator.region_weight(p, "meadow") < 0.30:
			return false
	else:
		if generator.region_weight(p, "forest") < 0.32:
			return false
	var h := generator.ground_height(p.x, p.y)
	if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.9 or h > 34.0:
		return false
	var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
	var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
	return Vector2(dhx, dhz).length() / 4.0 <= 0.90


const WILDFLOWER_COLORS: Array[Color] = [
	Color(0.94, 0.94, 0.86),  # 月白
	Color(0.96, 0.84, 0.32),  # 鹅黄
	Color(0.40, 0.55, 0.85),  # 靛蓝
	Color(0.84, 0.28, 0.20),  # 朱砂
]
const WILDFLOWER_NAMES: Array[String] = [
	"WildflowersWhite", "WildflowersYellow", "WildflowersBlue", "WildflowersCinnabar",
]


func _build_wildflowers() -> void:
	for ci in WILDFLOWER_COLORS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = terrain_seed + 505 + ci * 37
		var transforms: Array[Transform3D] = []
		var target := 110
		var attempts := 0
		while transforms.size() < target and attempts < 7000:
			attempts += 1
			var angle := rng.randf() * TAU
			var dist := sqrt(rng.randf()) * (QingqiuTerrainGenerator.MEADOW_RADIUS - 12.0)
			var p := QingqiuTerrainGenerator.MEADOW_CENTER + Vector2(cos(angle), sin(angle)) * dist
			if not _is_flower_point_ok(p):
				continue
			var h := generator.ground_height(p.x, p.y)
			var s := rng.randf_range(0.85, 1.35)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
			transforms.append(Transform3D(basis, Vector3(p.x, h, p.y)))
		_add_multimesh(
			WILDFLOWER_NAMES[ci],
			transforms,
			FoliageVisuals.build_flower_mesh(WILDFLOWER_COLORS[ci], ci),
			FoliageVisuals.get_grass_material(0.022),
			false
		)
		_wildflower_count += transforms.size()


func _is_flower_point_ok(p: Vector2) -> bool:
	if absf(p.x) > QingqiuTerrainGenerator.HALF_SIZE - 8.0 or absf(p.y) > QingqiuTerrainGenerator.HALF_SIZE - 8.0:
		return false
	if generator.region_weight(p, "meadow") < 0.40:
		return false
	if generator.region_weight(p, "forest") > 0.35:
		return false
	if generator.region_weight(p, "mountain") > 0.25:
		return false
	if generator.region_weight(p, "beach") > 0.28:
		return false
	if generator.region_weight(p, "pond") > 0.08:
		return false
	var h := generator.ground_height(p.x, p.y)
	if h < QingqiuTerrainGenerator.WATER_LEVEL + 1.5 or h > 18.0:
		return false
	var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
	var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
	return Vector2(dhx, dhz).length() / 4.0 <= 0.75


func _add_multimesh(node_name: String, transforms: Array[Transform3D], mesh: ArrayMesh, material: Material, cast_shadow: bool) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## 统计接口（供校验与 docs/art.md 性能数据使用）。
func get_forest_tree_count() -> int:
	var total := 0
	for node_name in ["ForestTrees", "ForestTreesClusters"]:
		var node := get_node_or_null(node_name) as MultiMeshInstance3D
		if node != null and node.multimesh != null:
			total += node.multimesh.instance_count
	return total


func get_grass_clump_count() -> int:
	var total := 0
	for node_name in ["MeadowGrass", "ForestGrass"]:
		var node := get_node_or_null(node_name) as MultiMeshInstance3D
		if node != null and node.multimesh != null:
			total += node.multimesh.instance_count
	return total


func get_wildflower_count() -> int:
	return _wildflower_count


## 供采集系统避让原有 190 棵视觉树（仅返回平面坐标 (X, Z)）。
func get_visual_tree_points() -> Array[Vector2]:
	return _visual_tree_points.duplicate()


func _build_bounds() -> void:
	var body := StaticBody3D.new()
	body.name = "WorldBounds"
	var limit := QingqiuTerrainGenerator.HALF_SIZE - 1.5
	var wall_height := 130.0
	var wall_y := 50.0
	var specs := [
		[Vector3(0.0, wall_y, -limit), Vector3(QingqiuTerrainGenerator.MAP_SIZE, wall_height, 2.0)],
		[Vector3(0.0, wall_y, limit), Vector3(QingqiuTerrainGenerator.MAP_SIZE, wall_height, 2.0)],
		[Vector3(-limit, wall_y, 0.0), Vector3(2.0, wall_height, QingqiuTerrainGenerator.MAP_SIZE)],
		[Vector3(limit, wall_y, 0.0), Vector3(2.0, wall_height, QingqiuTerrainGenerator.MAP_SIZE)],
	]
	for spec in specs:
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1]
		collision.shape = box
		collision.position = spec[0]
		body.add_child(collision)
	add_child(body)


func _snap_reference_props() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var crate := parent.get_node_or_null("Crate") as Node3D
	if crate != null:
		crate.position = Vector3(
			crate.position.x,
			generator.ground_height(crate.position.x, crate.position.z) + 0.75,
			crate.position.z
		)
	var pillar := parent.get_node_or_null("PillarA") as Node3D
	if pillar != null:
		pillar.position = Vector3(
			pillar.position.x,
			generator.ground_height(pillar.position.x, pillar.position.z) + 1.5,
			pillar.position.z
		)


func _place_player() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_player = parent.get_node_or_null("Player") as CharacterBody3D
	if _player == null:
		return
	_player.global_position = _spawn_position + Vector3(0.0, 0.2, 0.0)
	_player.velocity = Vector3.ZERO


func _get_prop_material() -> StandardMaterial3D:
	if _prop_material == null:
		_prop_material = StandardMaterial3D.new()
		_prop_material.vertex_color_use_as_albedo = true
		_prop_material.vertex_color_is_srgb = false
		_prop_material.roughness = 0.95
		_prop_material.metallic = 0.0
		_prop_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_prop_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _prop_material


func _get_water_material() -> StandardMaterial3D:
	if _water_material == null:
		_water_material = StandardMaterial3D.new()
		_water_material.albedo_color = Color(0.10, 0.47, 0.53, 0.60)
		_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_material.roughness = 0.18
		_water_material.metallic = 0.0
		_water_material.emission_enabled = true
		_water_material.emission = Color(0.02, 0.10, 0.12)
		_water_material.emission_energy_multiplier = 0.2
		_water_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _water_material


func _get_waterfall_material() -> StandardMaterial3D:
	if _waterfall_material == null:
		_waterfall_material = StandardMaterial3D.new()
		_waterfall_material.albedo_color = Color(0.86, 0.95, 0.98, 0.9)
		_waterfall_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_waterfall_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_waterfall_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _waterfall_material


func _get_foam_material() -> StandardMaterial3D:
	if _foam_material == null:
		_foam_material = StandardMaterial3D.new()
		_foam_material.albedo_color = Color(0.82, 0.94, 0.96, 0.55)
		_foam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_foam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_foam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _foam_material
