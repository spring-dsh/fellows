extends Node3D

## 青丘原低模地形节点：生成地形网格、碰撞、水面、瀑布、祭坛、植被、远山与云雾。
## 在 scenes/main.tscn 中挂载到 Terrain 节点；terrain_seed 可配置，默认 20261223。

@export var terrain_seed: int = 20261223

const MIST_SHADER_PATH := "res://scripts/visuals/mist.gdshader"
const WATER_SHADER_PATH := "res://scripts/visuals/water.gdshader"
const WATERFALL_SHADER_PATH := "res://scripts/visuals/waterfall.gdshader"
const FOAM_SHADER_PATH := "res://scripts/visuals/water_foam.gdshader"
const DISTANT_MOUNTAIN_SHADER_PATH := "res://scripts/visuals/distant_mountain.gdshader"

var generator: QingqiuTerrainGenerator
var _spawn_position := Vector3.ZERO
var _player: CharacterBody3D
var _respawn_check := 0.0
var _prop_material: StandardMaterial3D
var _altar_glow_material: StandardMaterial3D
var _altar_ember_material: StandardMaterial3D
var _water_material: ShaderMaterial
var _waterfall_material: ShaderMaterial
var _waterfall_front_material: ShaderMaterial
var _waterfall_back_material: ShaderMaterial
var _foam_material: ShaderMaterial
var _distant_mountain_material: ShaderMaterial
var _water_mask_texture: ImageTexture
var _visual_tree_points: Array[Vector2] = []
var _giant_tree_points: Array[Vector2] = []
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

	## 逐顶点颜色三角形：用于远山层峦的自上而下墨色渐变。
	func add_triangle_grad(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, outward: Vector3 = Vector3.ZERO) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 0.000001:
			return
		n = n.normalized()
		if outward != Vector3.ZERO and n.dot(outward) < 0.0:
			var tmp := b
			b = c
			c = tmp
			var tc := cb
			cb = cc
			cc = tc
			n = -n
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		normals.append(n)
		normals.append(n)
		normals.append(n)
		colors.append(ca)
		colors.append(cb)
		colors.append(cc)

	func add_quad_grad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color, outward: Vector3 = Vector3.ZERO) -> void:
		add_triangle_grad(a, b, c, ca, cb, cc, outward)
		add_triangle_grad(a, c, d, ca, cc, cd, outward)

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
	_build_distant_mountains()
	_build_water()
	_build_waterfall()
	_build_summit_altar()
	_build_beach_rocks()
	_build_forest()
	_build_bamboo_and_giants()
	_build_understory()
	_build_forest_details()
	_build_forest_path_rocks()
	_build_path_edge_details()
	_build_grass()
	_build_shore_details()
	_build_mist_and_clouds()
	_build_sun_shafts()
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


# ============================================================================
# 远景：地图边界外的低模远山剪影 / 层峦（纯视觉，无碰撞）
# ============================================================================

func _build_distant_mountains() -> void:
	var builder := FlatMeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 900
	# 四圈层峦：由近到远逐渐变淡、变高、变亮；每圈由“主脊 + 前山低脊”两重连续山脊线组成，
	# 以层叠的水墨远山代替一个个独立的锥形晶体。
	var layers := [
		{"r": 430.0, "h": 52.0, "amp": 0.48, "seg": 150, "width": 0.15,
			"foot_c": Color(0.115, 0.195, 0.205), "mid_c": Color(0.17, 0.265, 0.27), "crest_c": Color(0.255, 0.355, 0.35),
			"snow": 0.0},
		{"r": 570.0, "h": 95.0, "amp": 0.44, "seg": 160, "width": 0.145,
			"foot_c": Color(0.19, 0.285, 0.325), "mid_c": Color(0.26, 0.365, 0.40), "crest_c": Color(0.36, 0.455, 0.47),
			"snow": 0.08},
		{"r": 740.0, "h": 148.0, "amp": 0.40, "seg": 170, "width": 0.14,
			"foot_c": Color(0.30, 0.40, 0.455), "mid_c": Color(0.385, 0.49, 0.535), "crest_c": Color(0.50, 0.59, 0.62),
			"snow": 0.20},
		{"r": 960.0, "h": 215.0, "amp": 0.36, "seg": 180, "width": 0.13,
			"foot_c": Color(0.43, 0.53, 0.60), "mid_c": Color(0.52, 0.62, 0.68), "crest_c": Color(0.66, 0.73, 0.76),
			"snow": 0.30},
	]
	for li in layers.size():
		var layer: Dictionary = layers[li]
		var r: float = layer["r"]
		var h: float = layer["h"]
		var phase := rng.randf() * TAU
		# 前山低脊（更近、更低、略暗），让层峦之间有前后遮挡
		_add_ridge_ring(builder, r * 0.82, h * 0.56, float(layer["amp"]) * 1.12, int(layer["seg"]),
			float(layer["width"]) * 0.82, phase + 1.7, Color(layer["foot_c"]) * 0.84,
			Color(layer["mid_c"]) * 0.84, Color(layer["crest_c"]) * 0.82, 0.0, 9)
		# 主脊
		_add_ridge_ring(builder, r, h, float(layer["amp"]), int(layer["seg"]), float(layer["width"]),
			phase, layer["foot_c"], layer["mid_c"], layer["crest_c"], float(layer["snow"]), 11)
	var mountains := MeshInstance3D.new()
	mountains.name = "DistantMountains"
	mountains.mesh = builder.commit()
	mountains.material_override = _get_distant_mountain_material()
	mountains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mountains)


## 一圈连续山脊：内坡（山脚→山腰→山脊线）+ 山脊线外坡，逐顶点墨色渐变。
func _add_ridge_ring(builder: FlatMeshBuilder, radius: float, height: float, amp: float, segs: int, width_ratio: float,
		phase: float, foot_col: Color, mid_col: Color, crest_col: Color, snow: float, seed_off: int) -> void:
	var ring: Array[Dictionary] = []
	for i in segs + 1:
		var a := TAU * float(i % segs) / float(segs)
		var n1 := sin(a * 3.0 + phase)
		var n2 := sin(a * 5.0 + phase * 1.9 + 1.1)
		var n3 := sin(a * 9.0 + phase * 0.7 + 2.6)
		var n4 := sin(a * 17.0 + phase * 2.3 + 0.4)
		var n5 := sin(a * 31.0 + phase + float(seed_off))
		# 山脊线：大峰 + 中峰 + 细碎起伏；幂函数让峰顶略尖、谷底更宽
		var peak := pow(0.5 + 0.5 * n1, 1.25) * 0.58 + pow(0.5 + 0.5 * n2, 1.5) * 0.26 + pow(0.5 + 0.5 * n3, 1.7) * 0.11 + n4 * 0.035 + n5 * 0.015
		var hh := height * clampf(0.30 + amp * peak * 1.55, 0.16, 1.22)
		# 山脊线随机向外/内偏移，避免完美同心圆
		var rr := radius * (1.0 + 0.035 * sin(a * 4.0 + phase * 1.3))
		ring.append({"a": a, "h": hh, "r": rr, "d": Vector2(cos(a), sin(a))})
	var base_y := -34.0
	var outer_w := radius * width_ratio
	var foot_r := radius - outer_w
	var mid_r := radius - outer_w * 0.42
	for i in segs:
		var p0: Dictionary = ring[i]
		var p1: Dictionary = ring[i + 1]
		var f0 := Vector3(p0["d"].x * foot_r, base_y, p0["d"].y * foot_r)
		var f1 := Vector3(p1["d"].x * foot_r, base_y, p1["d"].y * foot_r)
		var m0 := Vector3(p0["d"].x * mid_r, p0["h"] * 0.52, p0["d"].y * mid_r)
		var m1 := Vector3(p1["d"].x * mid_r, p1["h"] * 0.52, p1["d"].y * mid_r)
		var c0 := Vector3(p0["d"].x * p0["r"], p0["h"], p0["d"].y * p0["r"])
		var c1 := Vector3(p1["d"].x * p1["r"], p1["h"], p1["d"].y * p1["r"])
		var back_r := radius + outer_w * 0.55
		var b0 := Vector3(p0["d"].x * back_r, base_y + p0["h"] * 0.30, p0["d"].y * back_r)
		var b1 := Vector3(p1["d"].x * back_r, base_y + p1["h"] * 0.30, p1["d"].y * back_r)
		var shade0 := 0.94 + 0.08 * sin(p0["a"] * 11.0 + phase * 2.0)
		var shade1 := 0.94 + 0.08 * sin(p1["a"] * 11.0 + phase * 2.0)
		var foot0 := Color(foot_col.r * shade0, foot_col.g * shade0, foot_col.b * shade0)
		var foot1 := Color(foot_col.r * shade1, foot_col.g * shade1, foot_col.b * shade1)
		var mid0 := Color(mid_col.r * shade0, mid_col.g * shade0, mid_col.b * shade0)
		var mid1 := Color(mid_col.r * shade1, mid_col.g * shade1, mid_col.b * shade1)
		var crest0 := Color(crest_col.r * shade0, crest_col.g * shade0, crest_col.b * shade0)
		var crest1 := Color(crest_col.r * shade1, crest_col.g * shade1, crest_col.b * shade1)
		if snow > 0.001:
			var snow_mix0 := clampf((p0["h"] / height - 0.80) * 2.8, 0.0, 1.0) * snow
			var snow_mix1 := clampf((p1["h"] / height - 0.80) * 2.8, 0.0, 1.0) * snow
			crest0 = crest0.lerp(Color(0.82, 0.86, 0.87), snow_mix0)
			crest1 = crest1.lerp(Color(0.82, 0.86, 0.87), snow_mix1)
		var inward := Vector3(-(p0["d"].x + p1["d"].x), 0.25, -(p0["d"].y + p1["d"].y))
		builder.add_quad_grad(f0, f1, m1, m0, foot0, foot1, mid1, mid0, inward)
		builder.add_quad_grad(m0, m1, c1, c0, mid0, mid1, crest1, crest0, inward)
		# 山脊外侧（给远山一点厚度，避免薄片）
		var back0 := Color(foot0.r * 0.78, foot0.g * 0.78, foot0.b * 0.78)
		var back1 := Color(foot1.r * 0.78, foot1.g * 0.78, foot1.b * 0.78)
		var outw := Vector3(p0["d"].x + p1["d"].x, 0.2, p0["d"].y + p1["d"].y)
		builder.add_quad_grad(c0, c1, b1, b0, crest0 * 0.94, crest1 * 0.94, back1, back0, outw)


# ============================================================================
# 水面
# ============================================================================

func _build_water() -> void:
	_build_water_mask()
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


# ============================================================================
# 飞瀑潭：崖体 + 流动水帘 + 落水白沫 + 水雾
# ============================================================================

func _build_waterfall() -> void:
	var pond_x := QingqiuTerrainGenerator.POND_CENTER.x
	var z := QingqiuTerrainGenerator.POND_CENTER.y
	var top_h := generator.surface_height(QingqiuTerrainGenerator.WATERFALL_TOP.x, z)
	var rock_builder := FlatMeshBuilder.new()
	var rock_main := Color(0.42, 0.50, 0.50)
	var rock_dark := Color(0.30, 0.39, 0.42)
	var rock_light := Color(0.55, 0.60, 0.58)
	var rock_ochre := Color(0.30, 0.34, 0.34)
	var rock_ochre_light := Color(0.38, 0.41, 0.38)
	var moss_dark := Color(0.10, 0.25, 0.17)
	var moss_mid := Color(0.18, 0.35, 0.21)
	# 瀑布崖体：低模岩塔 + 肩部岩块 + 赭石基岩，压住水潭西缘
	rock_builder.add_prism(Vector3(pond_x - 38.2, -0.6, z), 6.6, 4.8, 11.7, 7, rock_main, 0.15, true)
	rock_builder.add_prism(Vector3(pond_x - 41.5, -0.6, z - 4.5), 5.2, 3.8, 13.7, 6, rock_dark, -0.35, true)
	rock_builder.add_prism(Vector3(pond_x - 35.8, -0.6, z + 4.7), 4.4, 3.0, 7.7, 6, rock_light, 0.55, true)
	rock_builder.add_prism(Vector3(pond_x - 36.0, -0.6, z - 4.8), 4.0, 2.8, 6.7, 6, rock_main, 0.95, true)
	# 崖顶两侧突出的岩肩，形成瀑布口
	rock_builder.add_prism(Vector3(pond_x - 33.8, 3.6, z - 3.2), 2.6, 1.7, 6.2, 6, rock_dark, 0.4, true)
	rock_builder.add_prism(Vector3(pond_x - 33.6, 4.0, z + 3.4), 2.5, 1.6, 5.8, 6, rock_main, 0.9, true)
	# 基岩大石（赭石 / 浅岩色），压住水线
	rock_builder.add_prism(Vector3(pond_x - 33.6, 0.1, z - 4.2), 2.6, 1.5, 3.4, 5, rock_ochre, -0.3, true)
	rock_builder.add_prism(Vector3(pond_x - 33.4, 0.0, z + 4.7), 2.4, 1.6, 2.9, 5, rock_ochre_light, 0.35, true)
	rock_builder.add_prism(Vector3(pond_x - 34.8, 0.0, z + 1.8), 1.7, 1.0, 1.8, 5, rock_dark, 0.8, true)
	rock_builder.add_prism(Vector3(pond_x - 31.6, 0.1, z - 5.2), 2.0, 1.2, 1.9, 5, rock_main, 0.1, true)
	rock_builder.add_prism(Vector3(pond_x - 31.4, 0.0, z + 5.6), 1.9, 1.1, 1.6, 5, rock_ochre, 0.6, true)
	# 肩部苔藓 / 小灌木，衔接青绿山林
	rock_builder.add_prism(Vector3(pond_x - 35.8, 7.05, z + 4.7), 2.7, 1.9, 0.5, 6, moss_mid, 0.2, true)
	rock_builder.add_prism(Vector3(pond_x - 36.0, 6.05, z - 4.8), 2.4, 1.7, 0.45, 6, moss_dark, 0.6, true)
	rock_builder.add_cone(Vector3(pond_x - 37.6, 7.35, z + 5.4), 1.05, 2.0, 6, moss_dark, 0.3)
	rock_builder.add_cone(Vector3(pond_x - 38.4, 6.45, z - 5.2), 0.9, 1.7, 6, moss_mid, 0.7)
	var rocks := MeshInstance3D.new()
	rocks.name = "WaterfallCliff"
	rocks.mesh = rock_builder.commit()
	rocks.material_override = _get_rock_material()
	add_child(rocks)

	# 崖脚 / 崖肩圆润苔石群：打散棱柱崖体的几何感，与水线衔接
	var boulder_b := LowPolyBuilder.new()
	var wb_rng := RandomNumberGenerator.new()
	wb_rng.seed = terrain_seed + 4242
	var wb_specs := [
		[Vector3(pond_x - 30.8, 0.2, z - 5.6), 2.1, 3.4], [Vector3(pond_x - 31.2, 0.1, z + 6.2), 1.9, 2.8],
		[Vector3(pond_x - 34.5, 2.2, z - 6.4), 2.4, 3.8], [Vector3(pond_x - 34.8, 2.8, z + 6.8), 2.2, 3.4],
		[Vector3(pond_x - 38.0, 3.4, z - 6.8), 2.6, 4.6], [Vector3(pond_x - 38.6, 3.0, z + 7.2), 2.5, 4.2],
		[Vector3(pond_x - 29.4, 0.0, z - 2.4), 1.5, 1.9], [Vector3(pond_x - 29.6, 0.0, z + 2.6), 1.4, 1.7],
		[Vector3(pond_x - 34.8, 0.2, z - 8.4), 2.9, 7.4], [Vector3(pond_x - 35.2, 0.2, z + 8.8), 2.7, 6.8],
		[Vector3(pond_x - 37.4, 0.2, z - 7.6), 2.6, 6.2], [Vector3(pond_x - 37.6, 0.2, z + 8.0), 2.5, 5.8],
	]
	for wi in wb_specs.size():
		var ws: Array = wb_specs[wi]
		var wp: Vector3 = ws[0]
		_add_boulder(boulder_b, wp, float(ws[1]), float(ws[2]), rock_main.lerp(rock_light, 0.4),
			rock_dark.lerp(rock_ochre, 0.35), wb_rng.randf() * TAU, wi + 21, true)
	var fall_boulders := MeshInstance3D.new()
	fall_boulders.name = "WaterfallBoulders"
	fall_boulders.mesh = boulder_b.commit()
	fall_boulders.material_override = _get_rock_material()
	add_child(fall_boulders)

	# 瀑布水帘（主帘 + 前层亮帘）：自崖顶跌入水潭的流动水带
	var ribbon_x_top := pond_x - 32.4
	var ribbon_x_bottom := pond_x - 28.6
	var top_y := minf(top_h, 11.4)
	var bottom_y := QingqiuTerrainGenerator.WATER_LEVEL + 0.12
	var back := MeshInstance3D.new()
	back.name = "WaterfallBack"
	back.mesh = _build_waterfall_ribbon(ribbon_x_top - 0.42, ribbon_x_bottom - 0.30, z, top_y + 0.15, bottom_y, 2.35, 12, 0.32)
	back.material_override = _get_waterfall_back_material()
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)

	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	fall.mesh = _build_waterfall_ribbon(ribbon_x_top, ribbon_x_bottom, z, top_y, bottom_y, 3.05, 12, 0.62)
	fall.material_override = _get_waterfall_material()
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)

	var front := MeshInstance3D.new()
	front.name = "WaterfallFront"
	front.mesh = _build_waterfall_ribbon(ribbon_x_top - 0.25, ribbon_x_bottom - 0.15, z, top_y, bottom_y, 1.75, 12, 0.82)
	front.material_override = _get_waterfall_front_material()
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(front)

	# 潭面落水白沫（流动扩散）
	var foam := MeshInstance3D.new()
	foam.name = "WaterfallFoam"
	var foam_mesh := PlaneMesh.new()
	foam_mesh.size = Vector2(15.0, 12.0)
	foam.mesh = foam_mesh
	foam.material_override = _get_foam_material()
	foam.position = Vector3(pond_x - 26.2, QingqiuTerrainGenerator.WATER_LEVEL + 0.06, z)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)

	# 瀑布落水处水雾（半透明轻雾）
	_add_mist_plane("WaterfallMist", Vector3(pond_x - 27.5, QingqiuTerrainGenerator.WATER_LEVEL + 1.2, z), Vector2(32.0, 24.0), 0.34,
		Color(0.92, 0.96, 0.97), 0.055, 0.06, 0.32, 0.24, 0.34)

	# 落水水花 / 升腾水雾粒子（CPUParticles3D）
	_add_waterfall_particles(pond_x, z)


func _build_waterfall_ribbon(x_top: float, x_bottom: float, z: float, top_y: float, bottom_y: float, half_width: float, segs: int, curve: float = 0.0) -> ArrayMesh:
	var fall_builder := FlatMeshBuilder.new()
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var y0 := lerpf(top_y, bottom_y, t0)
		var y1 := lerpf(top_y, bottom_y, t1)
		# 曲线水帘：中段向潭面鼓出，更接近自然抛物线
		var x0 := lerpf(x_top, x_bottom, t0) + sin(t0 * PI) * curve
		var x1 := lerpf(x_top, x_bottom, t1) + sin(t1 * PI) * curve
		var w0 := half_width * (0.84 + 0.18 * sin(t0 * PI) + 0.06 * t0)
		var w1 := half_width * (0.84 + 0.18 * sin(t1 * PI) + 0.06 * t1)
		var p0 := Vector3(x0, y0, z - w0)
		var p1 := Vector3(x0, y0, z + w0)
		var p2 := Vector3(x1, y1, z + w1)
		var p3 := Vector3(x1, y1, z - w1)
		var col := Color(0.84, 0.94, 0.97).lerp(Color(0.93, 0.98, 1.0), t0)
		fall_builder.add_quad(p0, p1, p2, p3, col, Vector3(1.0, 0.0, 0.4))
	return fall_builder.commit()


## 瀑布落水处水花 / 水雾粒子（CPUParticles3D，程序化柔边贴图）。
func _add_waterfall_particles(pond_x: float, z: float) -> void:
	var soft_tex: Texture2D = ProceduralTextures.get_particle_soft()
	var spray_mat := StandardMaterial3D.new()
	spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spray_mat.billboard_keep_scale = true
	spray_mat.albedo_texture = soft_tex
	spray_mat.albedo_color = Color(0.94, 0.98, 1.0, 0.92)
	spray_mat.vertex_color_use_as_albedo = true
	spray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	spray_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	spray_mat.disable_receive_shadows = true

	var spray_quad := QuadMesh.new()
	spray_quad.size = Vector2(0.55, 0.55)
	spray_quad.material = spray_mat
	var spray := CPUParticles3D.new()
	spray.name = "WaterfallSpray"
	spray.position = Vector3(pond_x - 26.4, QingqiuTerrainGenerator.WATER_LEVEL + 0.35, z)
	spray.mesh = spray_quad
	spray.amount = 96
	spray.lifetime = 1.6
	spray.preprocess = 1.2
	spray.local_coords = false
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(1.8, 0.25, 3.8)
	spray.direction = Vector3(0.35, 1.0, 0.05)
	spray.spread = 58.0
	spray.gravity = Vector3(0.0, -5.2, 0.0)
	spray.initial_velocity_min = 1.0
	spray.initial_velocity_max = 3.6
	spray.scale_amount_min = 0.35
	spray.scale_amount_max = 1.15
	spray.color = Color(0.94, 0.98, 1.0, 0.88)
	var spray_ramp := Gradient.new()
	spray_ramp.set_color(0, Color(0.95, 0.99, 1.0, 0.92))
	spray_ramp.set_color(1, Color(0.90, 0.96, 1.0, 0.0))
	spray_ramp.add_point(0.45, Color(0.95, 0.99, 1.0, 0.72))
	spray.color_ramp = spray_ramp
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)

	var mist_mat := spray_mat.duplicate() as StandardMaterial3D
	mist_mat.albedo_color = Color(0.88, 0.95, 0.97, 0.42)
	var mist_quad := QuadMesh.new()
	mist_quad.size = Vector2(1.0, 1.0)
	mist_quad.material = mist_mat
	var mist_particles := CPUParticles3D.new()
	mist_particles.name = "WaterfallMistParticles"
	mist_particles.position = Vector3(pond_x - 26.0, QingqiuTerrainGenerator.WATER_LEVEL + 0.9, z)
	mist_particles.mesh = mist_quad
	mist_particles.amount = 38
	mist_particles.lifetime = 4.6
	mist_particles.preprocess = 3.0
	mist_particles.local_coords = false
	mist_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist_particles.emission_box_extents = Vector3(3.0, 0.8, 4.6)
	mist_particles.direction = Vector3(0.25, 1.0, 0.0)
	mist_particles.spread = 68.0
	mist_particles.gravity = Vector3(0.12, 0.22, 0.0)
	mist_particles.initial_velocity_min = 0.25
	mist_particles.initial_velocity_max = 0.95
	mist_particles.scale_amount_min = 1.6
	mist_particles.scale_amount_max = 3.4
	mist_particles.color = Color(0.88, 0.95, 0.97, 0.42)
	var mist_ramp := Gradient.new()
	mist_ramp.set_color(0, Color(0.88, 0.95, 0.97, 0.0))
	mist_ramp.set_color(1, Color(0.88, 0.95, 0.97, 0.0))
	mist_ramp.add_point(0.22, Color(0.90, 0.96, 0.98, 0.55))
	mist_ramp.add_point(0.70, Color(0.90, 0.96, 0.98, 0.28))
	mist_particles.color_ramp = mist_ramp
	mist_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist_particles)


# ============================================================================
# 青丘山祭坛：三层石坛 + 四向石阶 + 八根石柱 + 玉璧 + 发光符文 + 火盆
# ============================================================================

func _build_summit_altar() -> void:
	var center := QingqiuTerrainGenerator.MOUNTAIN_CENTER
	var base_y := generator.ground_height(center.x, center.y)
	var builder := FlatMeshBuilder.new()
	var glow := FlatMeshBuilder.new()
	var embers := FlatMeshBuilder.new()
	var stone_dark := Color(0.34, 0.42, 0.49)
	var stone := Color(0.66, 0.72, 0.76)
	var stone_light := Color(0.86, 0.88, 0.89)
	var snow := Color(0.93, 0.94, 0.94)
	var stone_blue := Color(0.50, 0.58, 0.66)
	var jade := Color(0.36, 0.68, 0.58)
	var jade_light := Color(0.58, 0.84, 0.72)
	var jade_dark := Color(0.22, 0.48, 0.42)
	var origin := Vector3(center.x, base_y - 0.25, center.y)

	# 三层圆形台基（低多边形十二边，逐层收分）
	builder.add_prism(origin, 9.4, 9.0, 0.48, 12, stone_dark, 0.0, true)
	builder.add_prism(origin + Vector3(0.0, 0.45, 0.0), 8.7, 8.3, 0.44, 12, stone, 0.13, true)
	builder.add_prism(origin + Vector3(0.0, 0.86, 0.0), 7.9, 7.5, 0.44, 12, stone_light, 0.0, true)
	builder.add_prism(origin + Vector3(0.0, 1.27, 0.0), 6.9, 6.8, 0.24, 12, Color(0.56, 0.62, 0.67), 0.1, true)
	var top_y := base_y + 1.26 + 0.24

	# 四向石阶（每向 4 级），从地面升到上层平台
	var step_dirs := [
		Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0),
	]
	for dir in step_dirs:
		var yaw := atan2(dir.x, dir.z)
		for s in 4:
			var rr := 9.9 + float(3 - s) * 0.78
			var step_h := 0.34 + float(s) * 0.32
			var pos := Vector3(center.x + dir.x * rr, base_y - 0.2 + step_h * 0.5, center.y + dir.z * rr)
			var col: Color = stone if s % 2 == 0 else stone_blue
			builder.add_box(pos, Vector3(3.2, step_h, 0.84), col, yaw)

	# 八根石柱（柱础 + 柱身 + 柱头），沿上层平台一圈
	for i in 8:
		var angle := PI * 0.125 + PI * 0.25 * float(i)
		var radius := 5.9
		var px := center.x + cos(angle) * radius
		var pz := center.y + sin(angle) * radius
		var bottom := top_y
		var h := 3.5 if i % 2 == 0 else 3.0
		# 柱础
		builder.add_box(Vector3(px, bottom + 0.22, pz), Vector3(1.08, 0.44, 1.08), stone_dark, angle)
		# 柱身（微收分）
		builder.add_prism(Vector3(px, bottom + 0.42, pz), 0.36, 0.30, h, 6, stone, angle, false)
		# 柱头 + 顶石（积雪）
		builder.add_box(Vector3(px, bottom + 0.42 + h + 0.14, pz), Vector3(1.02, 0.28, 1.02), stone_light, angle)
		builder.add_box(Vector3(px, bottom + 0.42 + h + 0.36, pz), Vector3(0.66, 0.18, 0.66), snow, angle)
		# 柱身发光符文带（朝向平台中心的外侧四面）
		glow.add_box(Vector3(px, bottom + 0.42 + h * 0.62, pz), Vector3(0.66, 0.12, 0.66), Color(0.46, 0.86, 0.72), angle)
		# 柱身刻痕（暗色凹槽，增加细节）
		for k in 2:
			var yy := bottom + 0.9 + float(k) * 0.7
			builder.add_box(Vector3(px, yy, pz), Vector3(0.78, 0.07, 0.78), stone_blue, angle)

	# 中央基座 + 玉璧（竖立，朝东南主阶方向）
	var main_yaw := PI * 0.25  # 法线方向 (+X, +Z)
	builder.add_prism(Vector3(center.x, top_y - 0.02, center.y), 1.85, 1.65, 0.38, 8, stone_dark, 0.0, true)
	builder.add_prism(Vector3(center.x, top_y + 0.34, center.y), 1.35, 1.20, 0.62, 8, stone, 0.2, true)
	var ring_center := Vector3(center.x, top_y + 0.90 + 1.48, center.y)
	var axis := Vector3(sin(main_yaw), 0.0, cos(main_yaw))
	var right := Vector3(cos(main_yaw), 0.0, -sin(main_yaw))
	# 玉璧主体（外径 1.52 / 内径 0.68 / 厚 0.24）
	_add_ring(builder, ring_center, axis, right, 1.52, 0.68, 0.24, 16, jade, jade_light, jade_dark)
	# 玉璧正面发光符文圈 + 八枚符文点
	_add_ring(glow, ring_center + axis * 0.14, axis, right, 1.40, 1.30, 0.04, 16, Color(0.56, 0.93, 0.80), Color(0.70, 0.98, 0.86), Color(0.40, 0.80, 0.68))
	for i in 8:
		var a := TAU * float(i) / 8.0
		var rp := ring_center + right * cos(a) * 1.08 + Vector3(0.0, sin(a) * 1.08, 0.0) + axis * 0.14
		glow.add_box(rp, Vector3(0.11, 0.24, 0.05), Color(0.62, 0.96, 0.84), main_yaw)
	# 玉璧两侧立柱（夹持玉璧）
	for side: float in [-1.0, 1.0]:
		var sp: Vector3 = Vector3(center.x, top_y, center.y) + right * 1.95 * side
		builder.add_prism(sp, 0.34, 0.28, 2.2, 6, stone_blue, 0.0, false)
		builder.add_box(sp + Vector3(0.0, 2.28, 0.0), Vector3(0.8, 0.22, 0.8), snow, main_yaw)

	# 平台符文圈：12 枚径向符文条 + 内圈符点
	for i in 12:
		var a := TAU * float(i) / 12.0 + 0.13
		var dir := Vector3(cos(a), 0.0, sin(a))
		var rp := Vector3(center.x + dir.x * 5.15, top_y + 0.02, center.y + dir.z * 5.15)
		glow.add_box(rp, Vector3(0.16, 0.035, 0.66), Color(0.42, 0.82, 0.68), atan2(dir.x, dir.z))
		var ip := Vector3(center.x + dir.x * 4.35, top_y + 0.02, center.y + dir.z * 4.35)
		glow.add_box(ip, Vector3(0.20, 0.035, 0.20), Color(0.50, 0.88, 0.74), a)

	# 四角火盆（石台 + 暖光火盆）
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * float(i)
		var bx := center.x + cos(a) * 7.0
		var bz := center.y + sin(a) * 7.0
		builder.add_prism(Vector3(bx, base_y + 0.80, bz), 0.28, 0.22, 0.9, 5, stone_dark, 0.0, false)
		builder.add_box(Vector3(bx, base_y + 1.76, bz), Vector3(0.62, 0.18, 0.62), stone_blue, a)
		embers.add_box(Vector3(bx, base_y + 1.92, bz), Vector3(0.42, 0.22, 0.42), Color(1.0, 0.62, 0.26), a)
		embers.add_box(Vector3(bx, base_y + 2.18, bz), Vector3(0.22, 0.28, 0.22), Color(1.0, 0.82, 0.42), a + 0.6)

	var altar := MeshInstance3D.new()
	altar.name = "SummitAltar"
	altar.mesh = builder.commit()
	altar.material_override = _get_prop_material()
	add_child(altar)

	var glow_node := MeshInstance3D.new()
	glow_node.name = "AltarGlow"
	glow_node.mesh = glow.commit()
	glow_node.material_override = _get_altar_glow_material()
	glow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow_node)

	var ember_node := MeshInstance3D.new()
	ember_node.name = "AltarEmbers"
	ember_node.mesh = embers.commit()
	ember_node.material_override = _get_altar_ember_material()
	ember_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ember_node)

	var light := OmniLight3D.new()
	light.name = "AltarLight"
	light.position = Vector3(center.x, top_y + 2.4, center.y)
	light.light_color = Color(0.48, 0.92, 0.78)
	light.light_energy = 1.1
	light.omni_range = 16.0
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	add_child(light)


func _add_ring(builder: FlatMeshBuilder, center: Vector3, axis: Vector3, right: Vector3, outer_r: float, inner_r: float, thickness: float, segments: int, color: Color, color_light: Color, color_dark: Color) -> void:
	var half_t := thickness * 0.5
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var up := Vector3(0.0, 1.0, 0.0)
		var r0 := right * cos(a0) + up * sin(a0)
		var r1 := right * cos(a1) + up * sin(a1)
		var o0f := center + r0 * outer_r + axis * half_t
		var o1f := center + r1 * outer_r + axis * half_t
		var i0f := center + r0 * inner_r + axis * half_t
		var i1f := center + r1 * inner_r + axis * half_t
		var o0b := center + r0 * outer_r - axis * half_t
		var o1b := center + r1 * outer_r - axis * half_t
		var i0b := center + r0 * inner_r - axis * half_t
		var i1b := center + r1 * inner_r - axis * half_t
		var shade := 0.9 + 0.14 * (0.5 + 0.5 * sin(float(i) * 1.9))
		var front_col := Color(color.r * shade, color.g * shade, color.b * shade, 1.0)
		var back_col := Color(color_dark.r * shade, color_dark.g * shade, color_dark.b * shade, 1.0)
		builder.add_quad(o0f, o1f, i1f, i0f, front_col, axis)
		builder.add_quad(o1b, o0b, i0b, i1b, back_col, -axis)
		var mid_dir := (r0 + r1).normalized()
		builder.add_quad(o0b, o1b, o1f, o0f, color_light, mid_dir)
		builder.add_quad(i1b, i0b, i0f, i1f, color_dark, -mid_dir)


# ============================================================================
# 石滩：低模石块 + 卵石 + 漂木
# ============================================================================

func _build_beach_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 7
	var builder := LowPolyBuilder.new()
	var colors := [
		Color(0.72, 0.64, 0.52),
		Color(0.58, 0.53, 0.45),
		Color(0.82, 0.74, 0.60),
		Color(0.45, 0.43, 0.40),
	]
	var center := QingqiuTerrainGenerator.BEACH_CENTER
	var placed := 0
	var attempts := 0
	while placed < 26 and attempts < 240:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(10.0, 48.0)
		var p := center + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 244.0 or absf(p.y) > 244.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.5:
			continue
		var radius := rng.randf_range(0.55, 1.95)
		var height := radius * rng.randf_range(0.58, 1.05)
		var yaw := rng.randf() * TAU
		var col: Color = colors[rng.randi_range(0, colors.size() - 1)]
		var base := Vector3(p.x, generator.surface_height(p.x, p.y) - 0.16, p.y)
		_add_boulder(builder, base, radius, height, col, colors[(placed + 1) % colors.size()], yaw, placed + 11, true)
		placed += 1
	var rocks := MeshInstance3D.new()
	rocks.name = "BeachRocks"
	rocks.mesh = builder.commit()
	rocks.material_override = _get_rock_material()
	add_child(rocks)

	# 石滩卵石（MultiMesh）
	var pebble_transforms: Array[Transform3D] = []
	var prng := RandomNumberGenerator.new()
	prng.seed = terrain_seed + 17
	var pattempts := 0
	while pebble_transforms.size() < 95 and pattempts < 6000:
		pattempts += 1
		var a := prng.randf() * TAU
		var d := sqrt(prng.randf()) * 50.0
		var p := center + Vector2(cos(a), sin(a)) * d
		if absf(p.x) > 244.0 or absf(p.y) > 244.0:
			continue
		if generator.region_weight(p, "beach") < 0.30:
			continue
		if p.distance_to(QingqiuTerrainGenerator.SPAWN_POINT) < 9.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.35:
			continue
		var s := prng.randf_range(0.55, 1.45)
		var basis := Basis(Vector3.UP, prng.randf() * TAU).scaled(Vector3(s, s * prng.randf_range(0.5, 0.85), s))
		pebble_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.04, p.y)))
	_add_multimesh("BeachPebbles", pebble_transforms, FoliageVisuals.build_pebble_mesh(), FoliageVisuals.get_grass_material(0.0), false)

	# 石滩漂木（近水线的几根倒木 + 枝杈）
	var drift_builder := LowPolyBuilder.new()
	var wood := Color(0.40, 0.33, 0.25)
	var wood_light := Color(0.55, 0.46, 0.35)
	var wood_dark := Color(0.27, 0.22, 0.17)
	var drng := RandomNumberGenerator.new()
	drng.seed = terrain_seed + 27
	var logs := 0
	var dattempts := 0
	while logs < 5 and dattempts < 900:
		dattempts += 1
		var a := drng.randf() * TAU
		var d := drng.randf_range(20.0, 44.0)
		var p := center + Vector2(cos(a), sin(a)) * d
		if absf(p.x) > 240.0 or absf(p.y) > 240.0:
			continue
		if generator.region_weight(p, "beach") < 0.22:
			continue
		if p.distance_to(QingqiuTerrainGenerator.SPAWN_POINT) < 27.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.25 or h > QingqiuTerrainGenerator.WATER_LEVEL + 1.6:
			continue
		var yaw := drng.randf() * TAU
		var length := drng.randf_range(1.7, 2.9)
		var thick := drng.randf_range(0.13, 0.22)
		var base := Vector3(p.x, generator.surface_height(p.x, p.y) + thick * 0.55, p.y)
		# 主干用 3 段略有偏折的盒体拼接
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		for seg in 3:
			var off := float(seg - 1) * length * 0.32
			var seg_pos := base + dir * off + Vector3(0.0, 0.04 * float(seg % 2), 0.0)
			var seg_col: Color = wood if seg != 1 else wood_light
			drift_builder.add_box(seg_pos, Vector3(thick * 2.0, thick * 1.5, length * 0.36), seg_col, yaw + 0.05 * float(seg - 1))
		# 枝杈
		drift_builder.add_box(base + dir * length * 0.22 + Vector3(-dir.z, 0.0, dir.x) * thick * 1.1 + Vector3(0.0, 0.32, 0.0),
			Vector3(thick * 0.8, thick * 0.8, length * 0.32), wood_dark, yaw + 0.8)
		drift_builder.add_box(base - dir * length * 0.20 + Vector3(dir.z, 0.0, -dir.x) * thick * 0.9,
			Vector3(thick * 0.7, thick * 0.7, length * 0.26), wood, yaw - 0.7)
		logs += 1
	var drift := MeshInstance3D.new()
	drift.name = "BeachDriftwood"
	drift.mesh = drift_builder.commit()
	drift.material_override = _get_prop_material()
	add_child(drift)


# ============================================================================
# 招摇林：190 棵视觉树（4 种树形，位置不变）+ 竹海 + 巨树 + 林下蕨类 / 灌木
# ============================================================================

func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 101
	_visual_tree_points.clear()
	# 树形分配：idx % 5 → 0/1 锥形针叶，2 团簇阔叶，3 伞盖古木，4 虬枝老松。
	# RNG 调用顺序与 v0.1.5 / v0.1.6 完全一致，保证 190 棵视觉树位置与可砍桂树避让结果不变。
	var conifers: Array[Transform3D] = []
	var clusters: Array[Transform3D] = []
	var umbrellas: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	var lists: Array = [conifers, clusters, umbrellas, pines]
	var target := 190
	var attempts := 0
	while _forest_tree_placed_count(lists) < target and attempts < 2200:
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
		var yaw := rng.randf() * TAU
		var sy := rng.randf_range(0.9, 1.15)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * sy, s))
		var tree_transform := Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.15, p.y))
		_visual_tree_points.append(p)
		var idx := _forest_tree_placed_count(lists)
		var variant := 0
		if idx % 5 < 2:
			variant = 0
		elif idx % 5 == 2:
			variant = 1
		elif idx % 5 == 3:
			variant = 2
		else:
			variant = 3
		if variant == 0:
			# 高大针叶树：基础高约 10.6m，纵向缩放 1.45–2.35 → 15–25m；X/Z 位置完全不变
			var h_scale := clampf(s * sy * 1.62, 1.45, 2.25)
			basis = Basis(Vector3.UP, yaw).scaled(Vector3(s, h_scale, s))
			tree_transform = Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.15, p.y))
		else:
			# 其余 3 种树形也拉高到 11–19m，形成林冠遮蔽（位置仍逐点不变）
			var h_scale2 := clampf(s * sy * 1.85, 1.55, 2.55)
			basis = Basis(Vector3.UP, yaw).scaled(Vector3(s, h_scale2, s))
			tree_transform = Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.15, p.y))
		(lists[variant] as Array).append(tree_transform)

	var forest_material: Material = FoliageVisuals.get_forest_material()
	_add_multimesh("ForestTrees", conifers, FoliageVisuals.build_forest_tree_mesh(0), forest_material, true)
	_add_multimesh("ForestTreesClusters", clusters, FoliageVisuals.build_forest_tree_mesh(1), forest_material, true)
	_add_multimesh("ForestTreesUmbrella", umbrellas, FoliageVisuals.build_forest_tree_mesh(2), forest_material, true)
	_add_multimesh("ForestTreesPines", pines, FoliageVisuals.build_forest_tree_mesh(3), forest_material, true)


func _forest_tree_placed_count(lists: Array) -> int:
	var total := 0
	for l in lists:
		total += (l as Array).size()
	return total


func _build_bamboo_and_giants() -> void:
	_giant_tree_points.clear()
	var foliage_material: Material = FoliageVisuals.get_foliage_material()
	var forest_material: Material = FoliageVisuals.get_forest_material()
	# 1–2 棵巨树：在招摇林内挑选离既有树较远的林间空地
	var grng := RandomNumberGenerator.new()
	grng.seed = terrain_seed + 707
	var giant_mesh := FoliageVisuals.build_giant_tree_mesh()
	var g_attempts := 0
	while _giant_tree_points.size() < 2 and g_attempts < 8000:
		g_attempts += 1
		var angle := grng.randf() * TAU
		var dist := sqrt(grng.randf()) * 58.0
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 238.0 or absf(p.y) > 238.0:
			continue
		if generator.region_weight(p, "forest") < 0.48:
			continue
		if generator.region_weight(p, "mountain") > 0.40 or generator.region_weight(p, "pond") > 0.06:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 3.0 or h > 31.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.5:
			continue
		var too_close := false
		for tp in _visual_tree_points:
			if p.distance_to(tp) < 7.0:
				too_close = true
				break
		if too_close:
			continue
		for gp in _giant_tree_points:
			if p.distance_to(gp) < 26.0:
				too_close = true
				break
		if too_close:
			continue
		_giant_tree_points.append(p)
		var gi := MeshInstance3D.new()
		gi.name = "GiantTreeA" if _giant_tree_points.size() == 1 else "GiantTreeB"
		gi.mesh = giant_mesh
		gi.material_override = forest_material
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var gs := 1.52 if _giant_tree_points.size() == 1 else 1.28
		gi.position = Vector3(p.x, generator.surface_height(p.x, p.y) - 0.25, p.y)
		gi.rotation.y = grng.randf() * TAU
		gi.scale = Vector3(gs, gs * 1.05, gs)
		add_child(gi)

	# 成片竹海：4 片竹林，每片 38–46 丛细竹（MultiMesh）
	var patches := [
		Vector2(-48.0, -40.0), Vector2(-118.0, -44.0), Vector2(-42.0, -100.0), Vector2(-106.0, -96.0),
	]
	var bamboo_transforms: Array[Transform3D] = []
	var brng := RandomNumberGenerator.new()
	brng.seed = terrain_seed + 606
	for patch_v in patches:
		var patch: Vector2 = patch_v
		var placed_in_patch := 0
		var b_attempts := 0
		while placed_in_patch < 42 and b_attempts < 500:
			b_attempts += 1
			var a := brng.randf() * TAU
			var d := sqrt(brng.randf()) * 21.0
			var p := patch + Vector2(cos(a), sin(a)) * d
			if absf(p.x) > 242.0 or absf(p.y) > 242.0:
				continue
			if generator.region_weight(p, "forest") < 0.30:
				continue
			if generator.region_weight(p, "mountain") > 0.45 or generator.region_weight(p, "pond") > 0.07:
				continue
			var h := generator.ground_height(p.x, p.y)
			if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.6 or h > 35.0:
				continue
			var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
			var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
			if Vector2(dhx, dhz).length() / 4.0 > 0.72:
				continue
			var blocked := false
			for tp in _visual_tree_points:
				if p.distance_to(tp) < 2.2:
					blocked = true
					break
			if not blocked:
				for gp in _giant_tree_points:
					if p.distance_to(gp) < 3.2:
						blocked = true
						break
			if blocked:
				continue
			var s := brng.randf_range(0.78, 1.28)
			var basis := Basis(Vector3.UP, brng.randf() * TAU).scaled(Vector3(s, s * brng.randf_range(0.9, 1.25), s))
			bamboo_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.05, p.y)))
			placed_in_patch += 1
	_add_multimesh("BambooGrove", bamboo_transforms, FoliageVisuals.build_bamboo_mesh(), foliage_material, true)


func _build_understory() -> void:
	# 林下蕨类
	var fern_transforms: Array[Transform3D] = []
	var frng := RandomNumberGenerator.new()
	frng.seed = terrain_seed + 808
	var f_attempts := 0
	while fern_transforms.size() < 1750 and f_attempts < 55000:
		f_attempts += 1
		var angle := frng.randf() * TAU
		var dist := sqrt(frng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 8.0)
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if TerrainSplat.near_path(p, 0.35):
			continue
		if generator.region_weight(p, "forest") < 0.30:
			continue
		if generator.region_weight(p, "mountain") > 0.45 or generator.region_weight(p, "pond") > 0.08:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.85:
			continue
		var blocked := false
		for tp in _visual_tree_points:
			if p.distance_to(tp) < 1.15:
				blocked = true
				break
		if blocked:
			continue
		var s := frng.randf_range(0.42, 0.92)
		var basis := Basis(Vector3.UP, frng.randf() * TAU).scaled(Vector3(s, s * frng.randf_range(0.85, 1.15), s))
		fern_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.03, p.y)))
	_add_multimesh("ForestFerns", fern_transforms, FoliageVisuals.build_fern_mesh(), FoliageVisuals.get_grass_material(0.028), false)

	# 林下灌木 + 草甸灌木
	var shrub_transforms: Array[Transform3D] = []
	var srng := RandomNumberGenerator.new()
	srng.seed = terrain_seed + 818
	var s_attempts := 0
	while shrub_transforms.size() < 520 and s_attempts < 22000:
		s_attempts += 1
		var angle := srng.randf() * TAU
		var dist := sqrt(srng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 8.0)
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if TerrainSplat.near_path(p, 0.55):
			continue
		if generator.region_weight(p, "forest") < 0.30:
			continue
		if generator.region_weight(p, "mountain") > 0.45 or generator.region_weight(p, "pond") > 0.08:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var blocked := false
		for tp in _visual_tree_points:
			if p.distance_to(tp) < 1.3:
				blocked = true
				break
		if blocked:
			continue
		var s := srng.randf_range(0.75, 1.55)
		var basis := Basis(Vector3.UP, srng.randf() * TAU).scaled(Vector3(s, s * srng.randf_range(0.85, 1.2), s))
		shrub_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.04, p.y)))
	# 草甸边缘的零星灌木
	var m_attempts := 0
	while shrub_transforms.size() < 570 and m_attempts < 16000:
		m_attempts += 1
		var angle := srng.randf() * TAU
		var dist := sqrt(srng.randf()) * (QingqiuTerrainGenerator.MEADOW_RADIUS - 10.0)
		var p := QingqiuTerrainGenerator.MEADOW_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if generator.region_weight(p, "meadow") < 0.32:
			continue
		if generator.region_weight(p, "forest") > 0.30 or generator.region_weight(p, "mountain") > 0.30 or generator.region_weight(p, "beach") > 0.30 or generator.region_weight(p, "pond") > 0.08:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h < QingqiuTerrainGenerator.WATER_LEVEL + 1.5 or h > 26.0:
			continue
		if p.distance_to(QingqiuTerrainGenerator.SPAWN_POINT) < 8.0:
			continue
		var s := srng.randf_range(0.55, 1.05)
		var basis := Basis(Vector3.UP, srng.randf() * TAU).scaled(Vector3(s, s * srng.randf_range(0.78, 1.08), s))
		shrub_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.04, p.y)))
	_add_multimesh("ForestShrubs", shrub_transforms, FoliageVisuals.build_shrub_mesh(), FoliageVisuals.get_grass_material(0.018), false)


# ============================================================================
# 招摇林林下细节：蘑菇丛 / 垂挂藤蔓
# ============================================================================

func _build_forest_details() -> void:
	# 蘑菇丛：林下阴湿处成簇（MultiMesh）
	var mrng := RandomNumberGenerator.new()
	mrng.seed = terrain_seed + 909
	var mushroom_transforms: Array[Transform3D] = []
	var m_attempts := 0
	while mushroom_transforms.size() < 300 and m_attempts < 24000:
		m_attempts += 1
		var angle := mrng.randf() * TAU
		var dist := sqrt(mrng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 8.0)
		var p := QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if TerrainSplat.near_path(p, 0.55):
			continue
		if generator.region_weight(p, "forest") < 0.45:
			continue
		if generator.region_weight(p, "mountain") > 0.45 or generator.region_weight(p, "pond") > 0.07:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.4 or h > 34.0:
			continue
		var blocked := false
		for tp in _visual_tree_points:
			if p.distance_to(tp) < 1.0:
				blocked = true
				break
		if blocked:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.85:
			continue
		var s := mrng.randf_range(0.62, 1.28)
		var basis := Basis(Vector3.UP, mrng.randf() * TAU).scaled(Vector3(s, s, s))
		mushroom_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.02, p.y)))
	_add_multimesh("ForestMushrooms", mushroom_transforms, FoliageVisuals.build_mushroom_mesh(), FoliageVisuals.get_grass_material(0.0), false)

	# 垂挂藤蔓：每棵树 0–2 条，从枝干高度向下垂（MultiMesh）
	var vrng := RandomNumberGenerator.new()
	vrng.seed = terrain_seed + 919
	var vine_transforms: Array[Transform3D] = []
	for tp in _visual_tree_points:
		var roll := vrng.randf()
		var count := 1
		if roll > 0.62:
			count = 2
		elif roll < 0.10:
			count = 0
		for vi in count:
			var a := vrng.randf() * TAU
			var rad := vrng.randf_range(0.42, 0.92)
			var p := tp + Vector2(cos(a), sin(a)) * rad
			var h := generator.surface_height(tp.x, tp.y)
			var y := h + vrng.randf_range(4.2, 6.4)
			var s := vrng.randf_range(0.78, 1.22)
			var basis := Basis(Vector3.UP, vrng.randf() * TAU).scaled(Vector3(s, s * vrng.randf_range(0.85, 1.25), s))
			vine_transforms.append(Transform3D(basis, Vector3(p.x, y, p.y)))
	_add_multimesh("ForestVines", vine_transforms, FoliageVisuals.build_vine_mesh(), FoliageVisuals.get_foliage_material(), false)


# ============================================================================
# 招摇林土路：路边岩石 + 英雄区路旁铜矿露头（青蓝发光矿脉）
# ============================================================================

## 土路两侧地被过渡：落叶层（暖褐 + 金黄两色）、枯枝、苔藓斑块、路边小蕨。
## 它们让土路边缘从“踩实泥土”自然过渡到林下地被，不再是一条生硬色带。
func _build_path_edge_details() -> void:
	var path := TerrainSplat.PATH_POINTS
	# 1) 落叶层：沿路两侧 1.75–4.8m 散布，另在林中树下零星铺开
	var lrng := RandomNumberGenerator.new()
	lrng.seed = terrain_seed + 1111
	var brown: Array[Transform3D] = []
	var gold: Array[Transform3D] = []
	var l_attempts := 0
	while brown.size() + gold.size() < 1700 and l_attempts < 30000:
		l_attempts += 1
		var p: Vector2
		var from_path := lrng.randf() < 0.68
		if from_path:
			var seg := lrng.randi_range(0, path.size() - 2)
			var a: Vector2 = path[seg]
			var b: Vector2 = path[seg + 1]
			var dirv := (b - a).normalized()
			var perp := Vector2(-dirv.y, dirv.x)
			var side := 1.0 if lrng.randf() < 0.5 else -1.0
			p = a.lerp(b, lrng.randf()) + perp * side * lrng.randf_range(1.75, 4.8)
		else:
			var angle := lrng.randf() * TAU
			var dist := sqrt(lrng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 8.0)
			p = QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if not from_path and generator.region_weight(p, "forest") < 0.34:
			continue
		if TerrainSplat.near_path(p, 0.10):
			continue
		if generator.region_weight(p, "pond") > 0.08 or generator.region_weight(p, "mountain") > 0.42:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.82:
			continue
		var s := lrng.randf_range(0.62, 1.08)
		var basis := Basis(Vector3.UP, lrng.randf() * TAU).scaled(Vector3(s, s, s))
		var tr := Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) + 0.015, p.y))
		if lrng.randf() < 0.24:
			gold.append(tr)
		else:
			brown.append(tr)
	_add_multimesh("ForestLeafLitter", brown, FoliageVisuals.build_leaf_litter_mesh(0), FoliageVisuals.get_grass_material(0.0), false)
	_add_multimesh("ForestLeafLitterGold", gold, FoliageVisuals.build_leaf_litter_mesh(1), FoliageVisuals.get_grass_material(0.0), false)

	# 2) 枯枝：路缘与林下
	var trng := RandomNumberGenerator.new()
	trng.seed = terrain_seed + 1121
	var twigs: Array[Transform3D] = []
	var t_attempts := 0
	while twigs.size() < 440 and t_attempts < 12000:
		t_attempts += 1
		var p: Vector2
		if trng.randf() < 0.72:
			var seg := trng.randi_range(0, path.size() - 2)
			var a: Vector2 = path[seg]
			var b: Vector2 = path[seg + 1]
			var dirv := (b - a).normalized()
			var perp := Vector2(-dirv.y, dirv.x)
			var side := 1.0 if trng.randf() < 0.5 else -1.0
			p = a.lerp(b, trng.randf()) + perp * side * trng.randf_range(1.7, 4.4)
		else:
			var angle := trng.randf() * TAU
			var dist := sqrt(trng.randf()) * (QingqiuTerrainGenerator.FOREST_RADIUS - 8.0)
			p = QingqiuTerrainGenerator.FOREST_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if TerrainSplat.near_path(p, 0.08):
			continue
		if generator.region_weight(p, "forest") < 0.30 or generator.region_weight(p, "pond") > 0.08 or generator.region_weight(p, "mountain") > 0.45:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var s := trng.randf_range(0.7, 1.35)
		var basis := Basis(Vector3.UP, trng.randf() * TAU).scaled(Vector3(s, s, s))
		twigs.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) + 0.01, p.y)))
	_add_multimesh("ForestTwigs", twigs, FoliageVisuals.build_twig_mesh(), FoliageVisuals.get_grass_material(0.0), false)

	# 3) 苔藓斑块：树干基部与路缘
	var mrng := RandomNumberGenerator.new()
	mrng.seed = terrain_seed + 1131
	var moss: Array[Transform3D] = []
	var m_attempts := 0
	while moss.size() < 300 and m_attempts < 9000:
		m_attempts += 1
		var p: Vector2
		if _visual_tree_points.size() > 0 and mrng.randf() < 0.62:
			var tp: Vector2 = _visual_tree_points[mrng.randi_range(0, _visual_tree_points.size() - 1)]
			var a := mrng.randf() * TAU
			p = tp + Vector2(cos(a), sin(a)) * mrng.randf_range(0.55, 1.45)
		else:
			var seg := mrng.randi_range(0, path.size() - 2)
			var a2: Vector2 = path[seg]
			var b2: Vector2 = path[seg + 1]
			var dirv := (b2 - a2).normalized()
			var perp := Vector2(-dirv.y, dirv.x)
			var side := 1.0 if mrng.randf() < 0.5 else -1.0
			p = a2.lerp(b2, mrng.randf()) + perp * side * mrng.randf_range(1.65, 3.6)
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if TerrainSplat.near_path(p, 0.05):
			continue
		if generator.region_weight(p, "forest") < 0.30 or generator.region_weight(p, "pond") > 0.08 or generator.region_weight(p, "mountain") > 0.45:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var s := mrng.randf_range(0.55, 1.25)
		var basis := Basis(Vector3.UP, mrng.randf() * TAU).scaled(Vector3(s, 1.0, s))
		moss.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) + 0.015, p.y)))
	_add_multimesh("ForestMossPatches", moss, FoliageVisuals.build_moss_patch_mesh(), FoliageVisuals.get_grass_material(0.0), false)

	# 4) 路边小蕨：贴着路缘但留出路面
	var frng := RandomNumberGenerator.new()
	frng.seed = terrain_seed + 1141
	var edge_ferns: Array[Transform3D] = []
	var f_attempts := 0
	while edge_ferns.size() < 340 and f_attempts < 12000:
		f_attempts += 1
		var seg := frng.randi_range(0, path.size() - 2)
		var a: Vector2 = path[seg]
		var b: Vector2 = path[seg + 1]
		var dirv := (b - a).normalized()
		var perp := Vector2(-dirv.y, dirv.x)
		var side := 1.0 if frng.randf() < 0.5 else -1.0
		var p := a.lerp(b, frng.randf()) + perp * side * frng.randf_range(1.85, 4.6)
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if generator.region_weight(p, "forest") < 0.32 or generator.region_weight(p, "pond") > 0.08 or generator.region_weight(p, "mountain") > 0.45:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 1.2 or h > 35.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.85:
			continue
		var s := frng.randf_range(0.32, 0.62)
		var basis := Basis(Vector3.UP, frng.randf() * TAU).scaled(Vector3(s, s * frng.randf_range(0.85, 1.15), s))
		edge_ferns.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.02, p.y)))
	_add_multimesh("ForestEdgeFerns", edge_ferns, FoliageVisuals.build_fern_mesh(), FoliageVisuals.get_grass_material(0.028), false)


func _build_forest_path_rocks() -> void:
	var rock_colors := [
		Color(0.40, 0.44, 0.42),
		Color(0.31, 0.36, 0.35),
		Color(0.48, 0.50, 0.44),
		Color(0.36, 0.40, 0.36),
	]
	# 沿土路两侧散布苔石（合并网格，rock_moss 材质）
	var builder := LowPolyBuilder.new()
	var rrng := RandomNumberGenerator.new()
	rrng.seed = terrain_seed + 1001
	var path := TerrainSplat.PATH_POINTS
	var placed := 0
	var attempts := 0
	while placed < 34 and attempts < 1600:
		attempts += 1
		var seg := rrng.randi_range(0, path.size() - 2)
		var t := rrng.randf()
		var a: Vector2 = path[seg]
		var b: Vector2 = path[seg + 1]
		var dirv := (b - a).normalized()
		var perp := Vector2(-dirv.y, dirv.x)
		var side := 1.0 if rrng.randf() < 0.5 else -1.0
		var off := rrng.randf_range(2.15, 3.8)
		var p := a.lerp(b, t) + perp * side * off
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if generator.region_weight(p, "forest") < 0.30:
			continue
		if TerrainSplat.near_path(p, 0.2):
			continue
		var too_close := false
		for tp in _visual_tree_points:
			if p.distance_to(tp) < 1.2:
				too_close = true
				break
		if too_close:
			continue
		var h := generator.surface_height(p.x, p.y)
		var radius := rrng.randf_range(0.36, 0.96)
		var height := radius * rrng.randf_range(0.72, 1.18)
		var yaw := rrng.randf() * TAU
		var col: Color = rock_colors[rrng.randi_range(0, rock_colors.size() - 1)]
		var dark: Color = rock_colors[(placed + 1) % rock_colors.size()]
		# 多块圆润苔石组合 + 顶苔 + 旁边散石
		_add_boulder(builder, Vector3(p.x, h - 0.12, p.y), radius, height, col, dark, yaw, placed)
		var pebble_off := Vector2(cos(yaw - 0.9), sin(yaw - 0.9)) * radius * 1.55
		var pp := p + pebble_off
		var prad := rrng.randf_range(0.13, 0.26)
		_add_boulder(builder, Vector3(pp.x, generator.surface_height(pp.x, pp.y) - 0.04, pp.y), prad, prad * 1.15, rock_colors[(placed + 2) % rock_colors.size()], dark, yaw + 0.8, placed + 3, false)
		placed += 1
	var rocks := MeshInstance3D.new()
	rocks.name = "ForestPathRocks"
	rocks.mesh = builder.commit()
	rocks.material_override = _get_rock_material()
	rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(rocks)

	# 英雄区路旁铜矿露头：大块苔石 + 青蓝发光矿脉 / 晶簇 + 点光（不可采集的景观露头）
	var outcrop_center := Vector2(-78.35, -83.85)
	var base_y := generator.surface_height(outcrop_center.x, outcrop_center.y)
	var rock_b := LowPolyBuilder.new()
	var rock_specs := [
		[Vector2(-0.2, 0.0), 1.55, 2.45, 7, 0.3],
		[Vector2(1.05, 0.55), 1.15, 1.75, 6, 1.1],
		[Vector2(-0.95, 0.42), 0.95, 1.35, 6, 0.7],
		[Vector2(0.45, -1.0), 0.7, 0.9, 5, 1.9],
		[Vector2(-1.55, -0.75), 0.55, 0.75, 5, 0.4],
		[Vector2(1.85, -0.40), 0.62, 0.86, 5, 2.4],
		[Vector2(-0.35, -1.65), 0.44, 0.58, 5, 1.2],
		[Vector2(0.35, 1.25), 0.52, 0.70, 5, 2.9],
	]
	for ri in rock_specs.size():
		var rs: Array = rock_specs[ri]
		var c: Vector2 = rs[0]
		var r: float = rs[1]
		var hh: float = rs[2]
		var yaw := float(rs[4])
		# 圆润苔石（椭球叠块，避免方形石板感）
		rock_b.add_ellipsoid(Vector3(c.x, hh * 0.46, c.y), Vector3(r, hh * 0.56, r * 0.86), 5, 8, rock_colors[ri % rock_colors.size()], rock_colors[(ri + 1) % rock_colors.size()], yaw)
		rock_b.add_ellipsoid(Vector3(c.x + r * 0.42, hh * 0.30, c.y - r * 0.25), Vector3(r * 0.66, hh * 0.42, r * 0.62), 4, 7, rock_colors[(ri + 2) % rock_colors.size()], rock_colors[ri % rock_colors.size()], yaw + 0.6)
		# 顶部苔藓
		rock_b.add_ellipsoid(Vector3(c.x - r * 0.12, hh * 0.92, c.y + r * 0.08), Vector3(r * 0.52, hh * 0.14, r * 0.48), 4, 7, Color(0.15, 0.28, 0.15), Color(0.10, 0.19, 0.11), yaw)
	# 石缝 / 裂纹（深色窄条）与散落碎石
	for ci in 5:
		var ca := 0.4 + float(ci) * 0.62
		var c0 := Vector3(cos(ca) * 1.15, 0.25 + float(ci % 3) * 0.45, sin(ca) * 0.95)
		var c1 := Vector3(cos(ca + 0.35) * 0.92, 0.55 + float(ci % 3) * 0.45, sin(ca + 0.35) * 0.78)
		var caxis := (c1 - c0)
		var cmid := (c0 + c1) * 0.5
		rock_b.add_box(cmid, Vector3(caxis.length(), 0.035, 0.035), Color(0.16, 0.19, 0.18), atan2(-caxis.z, caxis.x))
	rock_b.add_prism(Vector3(-1.2, 0.2, -0.85), 0.42, 0.28, 0.55, 6, rock_colors[1], 0.6, true)
	rock_b.add_prism(Vector3(0.75, 0.1, -0.55), 0.38, 0.24, 0.48, 6, rock_colors[2], 1.3, true)

	var glow_b := LowPolyBuilder.new()
	var cyan := Color(0.24, 0.86, 1.0)
	var cyan_soft := Color(0.42, 0.92, 1.0)
	# 露头西南面（面向路径来向）的矿脉折线：沿巨石表面斜向延伸
	_add_glow_vein(glow_b, [Vector3(-1.25, 2.0, -0.85), Vector3(-1.05, 1.55, -1.1), Vector3(-1.18, 1.05, -1.05), Vector3(-0.95, 0.55, -1.18)], 0.06, Vector3(-0.7, 0.25, -0.65).normalized(), cyan)
	_add_glow_vein(glow_b, [Vector3(-1.05, 1.55, -1.1), Vector3(-0.55, 1.42, -1.32), Vector3(-0.38, 1.05, -1.36)], 0.045, Vector3(-0.5, 0.25, -0.8).normalized(), cyan_soft)
	_add_glow_vein(glow_b, [Vector3(-0.45, 2.15, -0.95), Vector3(-0.72, 1.85, -1.12), Vector3(-0.55, 1.5, -1.28)], 0.04, Vector3(-0.35, 0.4, -0.82).normalized(), cyan_soft)
	_add_glow_vein(glow_b, [Vector3(0.55, 1.55, -0.7), Vector3(0.25, 1.35, -0.98), Vector3(0.48, 0.95, -1.0)], 0.05, Vector3(0.1, 0.25, -0.95).normalized(), cyan)
	_add_glow_vein(glow_b, [Vector3(1.45, 1.35, 0.3), Vector3(1.15, 1.05, -0.05), Vector3(1.28, 0.7, -0.1)], 0.045, Vector3(0.65, 0.25, -0.7).normalized(), cyan)
	_add_glow_vein(glow_b, [Vector3(-1.72, 1.1, 0.25), Vector3(-1.45, 0.95, -0.2), Vector3(-1.42, 0.55, -0.35)], 0.045, Vector3(-0.85, 0.25, -0.4).normalized(), cyan_soft)
	# 晶簇：从石缝中伸出的青蓝晶柱（更细更含蓄）
	var crystal_specs := [
		[Vector3(-0.85, 2.2, -0.62), 0.038, 0.28, 0.2], [Vector3(-0.62, 2.3, -0.72), 0.032, 0.22, 1.1],
		[Vector3(0.55, 1.58, -0.78), 0.036, 0.24, 0.6], [Vector3(1.3, 1.3, 0.12), 0.032, 0.22, 0.9],
		[Vector3(-1.5, 0.9, 0.16), 0.028, 0.19, 0.3], [Vector3(0.15, 0.3, -1.38), 0.032, 0.23, 0.7],
	]
	for cs in crystal_specs:
		var cp: Vector3 = cs[0]
		var cr: float = cs[1]
		var ch: float = cs[2]
		glow_b.add_prism(cp, cr, cr * 0.35, ch, 5, cyan if int(float(cs[3]) * 10.0) % 2 == 0 else cyan_soft, float(cs[3]), true)

	var outcrop := Node3D.new()
	outcrop.name = "HeroCopperOutcrop"
	outcrop.position = Vector3(outcrop_center.x, base_y, outcrop_center.y)
	add_child(outcrop)
	var rock_mi := MeshInstance3D.new()
	rock_mi.name = "OutcropRock"
	rock_mi.mesh = rock_b.commit()
	rock_mi.material_override = _get_rock_material()
	rock_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	outcrop.add_child(rock_mi)
	var glow_mi := MeshInstance3D.new()
	glow_mi.name = "OutcropGlow"
	glow_mi.mesh = glow_b.commit()
	glow_mi.material_override = GlowMaterial.get_cyan()
	glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outcrop.add_child(glow_mi)
	var light := OmniLight3D.new()
	light.name = "OutcropLight"
	light.position = Vector3(-0.9, 1.6, -0.9)
	light.light_color = Color(0.30, 0.86, 1.0)
	light.light_energy = 0.22
	light.omni_range = 6.0
	light.omni_attenuation = 1.45
	light.shadow_enabled = false
	outcrop.add_child(light)
	var light2 := OmniLight3D.new()
	light2.name = "OutcropLightBack"
	light2.position = Vector3(0.8, 1.2, 0.4)
	light2.light_color = Color(0.34, 0.88, 1.0)
	light2.light_energy = 0.10
	light2.omni_range = 4.8
	light2.omni_attenuation = 1.5
	light2.shadow_enabled = false
	outcrop.add_child(light2)


## 圆润多块苔石：主石 + 1–2 块伴生小石 + 顶部苔盖，替代原先的多边形棱柱疙瘩。
## 使用平滑椭球叠加（随 rock_moss 三平面贴图产生苔石 / 裂纹层次）。
func _add_boulder(builder: LowPolyBuilder, base: Vector3, radius: float, height: float, col_light: Color, col_dark: Color, yaw: float, seed_v: int, with_moss: bool = true) -> void:
	var seg := 8 if radius > 0.7 else 6
	var rings := 5 if radius > 0.7 else 4
	var main_c := Vector3(base.x, base.y + height * 0.40, base.z)
	builder.add_ellipsoid(main_c, Vector3(radius, height * 0.52, radius * 0.84), rings, seg, col_light, col_dark, yaw)
	# 伴生石块：错位叠放，让轮廓不规则
	var dir := Vector2(cos(yaw + 0.9), sin(yaw + 0.9))
	var lobe_off := dir * radius * 0.58
	var lobe_r := radius * (0.52 + 0.08 * sin(float(seed_v) * 1.7))
	var lobe_h := height * (0.62 + 0.10 * cos(float(seed_v) * 1.3))
	builder.add_ellipsoid(Vector3(base.x + lobe_off.x, base.y + lobe_h * 0.34, base.z + lobe_off.y),
		Vector3(lobe_r, lobe_h * 0.46, lobe_r * 0.88), 4, 7, col_dark.lerp(col_light, 0.45), col_dark, yaw + 0.7)
	if radius > 0.55:
		var d2 := Vector2(cos(yaw - 1.1), sin(yaw - 1.1))
		var off2 := d2 * radius * 0.50
		builder.add_ellipsoid(Vector3(base.x + off2.x, base.y + height * 0.22, base.z + off2.y),
			Vector3(radius * 0.42, height * 0.34, radius * 0.40), 3, 6, col_light, col_dark, yaw + 1.5)
	# 顶部苔盖（不规则的压扁椭球，略偏一侧）
	if with_moss:
		var mp := Vector2(cos(yaw + 2.2), sin(yaw + 2.2)) * radius * 0.10
		var moss_c := Vector3(base.x + mp.x, base.y + height * 0.86, base.z + mp.y)
		builder.add_ellipsoid(moss_c, Vector3(radius * 0.58, height * 0.14, radius * 0.50), 3, 7,
			Color(0.20, 0.34, 0.19), Color(0.10, 0.19, 0.11), yaw + 0.4)


func _add_glow_vein(builder: LowPolyBuilder, points: Array, width: float, outward: Vector3, color: Color) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i] + outward * 0.05
		var c: Vector3 = points[i + 1] + outward * 0.05
		var dir := (c - a).normalized()
		var side := dir.cross(outward).normalized() * width * 0.5
		builder.add_quad(a - side, a + side, c + side, c - side, color, outward)


# ============================================================================
# 草丛 / 小花
# ============================================================================

## 草甸 / 林下草丛与零星小花：MultiMesh 批量铺设。
func _build_grass() -> void:
	_build_meadow_grass()
	_build_near_grass()
	_build_forest_grass()
	_build_wildflowers()


func _build_meadow_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 303
	var transforms: Array[Transform3D] = []
	var gold_transforms: Array[Transform3D] = []
	var target := 20000
	var attempts := 0
	while transforms.size() + gold_transforms.size() < target and attempts < 200000:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * (QingqiuTerrainGenerator.MEADOW_RADIUS - 4.0)
		var p := QingqiuTerrainGenerator.MEADOW_CENTER + Vector2(cos(angle), sin(angle)) * dist
		if not _is_grass_point_ok(p, 0):
			continue
		# 成片的黄绿 / 枯黄草带，让草甸颜色有冷暖区块变化
		var dry := sin(p.x * 0.062 + sin(p.y * 0.041) * 2.1) + cos(p.y * 0.083 + p.x * 0.021)
		var to_gold := dry > 0.82 and gold_transforms.size() < 4200
		var s := rng.randf_range(0.74, 1.30)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.86, 1.14), s))
		var tr := Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.025, p.y))
		if to_gold:
			gold_transforms.append(tr)
		else:
			transforms.append(tr)
	_add_multimesh("MeadowGrass", transforms, FoliageVisuals.build_grass_tuft_mesh(0), FoliageVisuals.get_grass_material(0.07), false)
	_add_multimesh("MeadowGrassGold", gold_transforms, FoliageVisuals.build_grass_tuft_mesh(2), FoliageVisuals.get_grass_material(0.07), false)


## 近处（出生点周边与草甸近景）加密的黄绿草丛，让近景不显得光秃。
func _build_near_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 353
	var transforms: Array[Transform3D] = []
	var target := 18000
	var attempts := 0
	while transforms.size() < target and attempts < 220000:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * 34.0
		var p := QingqiuTerrainGenerator.SPAWN_POINT + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > QingqiuTerrainGenerator.HALF_SIZE - 8.0 or absf(p.y) > QingqiuTerrainGenerator.HALF_SIZE - 8.0:
			continue
		if generator.region_weight(p, "pond") > 0.10 or generator.region_weight(p, "mountain") > 0.25:
			continue
		if generator.region_weight(p, "beach") > 0.84:
			continue
		if p.distance_to(QingqiuTerrainGenerator.SPAWN_POINT) < 2.8:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h <= QingqiuTerrainGenerator.WATER_LEVEL + 0.9 or h > 30.0:
			continue
		var dhx := generator.ground_height(p.x + 2.0, p.y) - generator.ground_height(p.x - 2.0, p.y)
		var dhz := generator.ground_height(p.x, p.y + 2.0) - generator.ground_height(p.x, p.y - 2.0)
		if Vector2(dhx, dhz).length() / 4.0 > 0.88:
			continue
		var s := rng.randf_range(0.66, 1.16)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.84, 1.10), s))
		transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.025, p.y)))
	_add_multimesh("MeadowGrassNear", transforms, FoliageVisuals.build_grass_tuft_mesh(2), FoliageVisuals.get_grass_material(0.075), false)


func _build_forest_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 404
	var transforms: Array[Transform3D] = []
	var target := 9000
	var attempts := 0
	while transforms.size() < target and attempts < 150000:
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
		var s := rng.randf_range(0.70, 1.24)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.88, 1.16), s))
		transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.025, p.y)))
	_add_multimesh("ForestGrass", transforms, FoliageVisuals.build_grass_tuft_mesh(1), FoliageVisuals.get_grass_material(0.055), false)


func _is_grass_point_ok(p: Vector2, kind: int) -> bool:
	if absf(p.x) > QingqiuTerrainGenerator.HALF_SIZE - 8.0 or absf(p.y) > QingqiuTerrainGenerator.HALF_SIZE - 8.0:
		return false
	if kind == 1 and TerrainSplat.near_path(p, 0.25):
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
	Color(0.92, 0.92, 0.84),  # 月白
	Color(0.92, 0.78, 0.28),  # 鹅黄
	Color(0.36, 0.50, 0.78),  # 靛蓝
	Color(0.78, 0.26, 0.18),  # 朱砂
]
const WILDFLOWER_NAMES: Array[String] = [
	"WildflowersWhite", "WildflowersYellow", "WildflowersBlue", "WildflowersCinnabar",
]


func _build_wildflowers() -> void:
	for ci in WILDFLOWER_COLORS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = terrain_seed + 505 + ci * 37
		var transforms: Array[Transform3D] = []
		var target := 120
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
			transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y), p.y)))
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


# ============================================================================
# 水边细节：芦苇 / 水草 + 潭边岩石（含浅滩卵石）
# ============================================================================

func _build_shore_details() -> void:
	var pond := QingqiuTerrainGenerator.POND_CENTER
	# 芦苇 / 水草：MultiMesh，沿水潭浅水边缘
	var reed_transforms: Array[Transform3D] = []
	var rrng := RandomNumberGenerator.new()
	rrng.seed = terrain_seed + 211
	var attempts := 0
	while reed_transforms.size() < 190 and attempts < 40000:
		attempts += 1
		var angle := rrng.randf() * TAU
		var dist := sqrt(rrng.randf()) * 68.0
		var p := pond + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if generator.region_weight(p, "pond") < 0.22:
			continue
		# 避开瀑布落水区
		if p.x < pond.x - 20.0 and absf(p.y - pond.y) < 14.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h < QingqiuTerrainGenerator.WATER_LEVEL - 0.35 or h > QingqiuTerrainGenerator.WATER_LEVEL + 0.72:
			continue
		var s := rrng.randf_range(0.75, 1.45)
		var basis := Basis(Vector3.UP, rrng.randf() * TAU).scaled(Vector3(s, s * rrng.randf_range(0.85, 1.25), s))
		reed_transforms.append(Transform3D(basis, Vector3(p.x, generator.surface_height(p.x, p.y) - 0.04, p.y)))
	_add_multimesh("PondReeds", reed_transforms, FoliageVisuals.build_reed_mesh(), FoliageVisuals.get_grass_material(0.045), false)

	# 潭边 / 浅滩岩石（合并网格）
	var rock_builder := LowPolyBuilder.new()
	var colors := [
		Color(0.38, 0.43, 0.42),
		Color(0.27, 0.34, 0.35),
		Color(0.52, 0.48, 0.39),
		Color(0.44, 0.47, 0.44),
	]
	var b_rng := RandomNumberGenerator.new()
	b_rng.seed = terrain_seed + 222
	var placed := 0
	var b_attempts := 0
	while placed < 34 and b_attempts < 3000:
		b_attempts += 1
		var angle := b_rng.randf() * TAU
		var dist := b_rng.randf_range(28.0, 66.0)
		var p := pond + Vector2(cos(angle), sin(angle)) * dist
		if absf(p.x) > 242.0 or absf(p.y) > 242.0:
			continue
		if p.x < pond.x - 20.0 and absf(p.y - pond.y) < 14.0:
			continue
		var h := generator.ground_height(p.x, p.y)
		if h < QingqiuTerrainGenerator.WATER_LEVEL - 0.6 or h > QingqiuTerrainGenerator.WATER_LEVEL + 1.4:
			continue
		var radius := b_rng.randf_range(0.50, 1.75)
		var height := radius * b_rng.randf_range(0.62, 1.12)
		var base_y := maxf(generator.surface_height(p.x, p.y), QingqiuTerrainGenerator.WATER_LEVEL - 0.45) - 0.18
		var col: Color = colors[b_rng.randi_range(0, colors.size() - 1)]
		var yaw := b_rng.randf() * TAU
		_add_boulder(rock_builder, Vector3(p.x, base_y, p.y), radius, height, col, colors[(placed + 1) % colors.size()], yaw, placed, h > QingqiuTerrainGenerator.WATER_LEVEL)
		placed += 1
	var pond_rocks := MeshInstance3D.new()
	pond_rocks.name = "PondRocks"
	pond_rocks.mesh = rock_builder.commit()
	pond_rocks.material_override = _get_rock_material()
	add_child(pond_rocks)


# ============================================================================
# 云雾 / 云海
# ============================================================================

func _build_mist_and_clouds() -> void:
	var mountain := QingqiuTerrainGenerator.MOUNTAIN_CENTER
	var forest := QingqiuTerrainGenerator.FOREST_CENTER
	var pond := QingqiuTerrainGenerator.POND_CENTER
	# 青丘山山腰云带：三层水平雾面，轻而薄（压淡避免侧看成为生硬的白色细带）
	_add_mist_plane("MountainMistLow", Vector3(mountain.x, 39.0, mountain.y), Vector2(210.0, 210.0), 0.32,
		Color(0.82, 0.90, 0.94), 0.011, 0.012, 0.34, 0.24, 0.60)
	_add_mist_plane("MountainMistMid", Vector3(mountain.x, 48.0, mountain.y), Vector2(196.0, 196.0), 0.27,
		Color(0.85, 0.91, 0.95), 0.013, 0.010, 0.36, 0.24, 0.60)
	_add_mist_plane("MountainMistHigh", Vector3(mountain.x, 58.0, mountain.y), Vector2(170.0, 170.0), 0.22,
		Color(0.88, 0.93, 0.96), 0.015, 0.008, 0.38, 0.24, 0.60)
	# 招摇林林间薄雾：两层，低密度
	_add_mist_plane("ForestMistLow", Vector3(forest.x, 21.5, forest.y), Vector2(150.0, 150.0), 0.30,
		Color(0.86, 0.92, 0.91), 0.020, 0.018, 0.42, 0.22, 0.55)
	_add_mist_plane("ForestMistHigh", Vector3(forest.x, 28.0, forest.y), Vector2(145.0, 145.0), 0.24,
		Color(0.88, 0.93, 0.92), 0.024, 0.014, 0.44, 0.22, 0.55)
	# 飞瀑潭水面薄雾
	_add_mist_plane("PondMistLow", Vector3(pond.x, QingqiuTerrainGenerator.WATER_LEVEL + 0.9, pond.y), Vector2(74.0, 70.0), 0.46,
		Color(0.90, 0.94, 0.95), 0.032, 0.035, 0.34, 0.18, 0.36)
	_add_mist_plane("PondMistHigh", Vector3(pond.x, QingqiuTerrainGenerator.WATER_LEVEL + 2.8, pond.y), Vector2(64.0, 60.0), 0.32,
		Color(0.92, 0.95, 0.96), 0.040, 0.028, 0.38, 0.18, 0.36)

	# 局部雾体积（Forward+）：招摇林低空薄雾 + 瀑布潭水汽，带高度衰减
	_add_fog_volume("ForestFogVolume", Vector3(forest.x, 21.0, forest.y), Vector3(176.0, 26.0, 176.0), 0.011, Color(0.84, 0.90, 0.86))
	_add_fog_volume("WaterfallFogVolume", Vector3(pond.x - 22.0, 7.5, pond.y), Vector3(52.0, 20.0, 48.0), 0.022, Color(0.88, 0.94, 0.95))

	# 远山云海：低模云团绕外圈山脚与青丘山腰
	var cloud_mesh := FoliageVisuals.build_cloud_puff_mesh()
	var cloud_material: Material = FoliageVisuals.get_cloud_material(0.44)
	var waist_cloud_material: Material = FoliageVisuals.get_cloud_material(0.38)
	var crng := RandomNumberGenerator.new()
	crng.seed = terrain_seed + 8080
	var sea_transforms: Array[Transform3D] = []
	# 外圈低空云海：宽扁、半透明的层状云带，沿外圈分批叠成一片
	for i in 56:
		var angle := TAU * float(i) / 56.0 + crng.randf_range(-0.09, 0.09)
		var ring_pick := float(i % 3) / 2.0
		var radius := crng.randf_range(330.0, 400.0) + ring_pick * 120.0
		var p := Vector3(cos(angle) * radius, crng.randf_range(5.0, 16.0) + ring_pick * 6.0, sin(angle) * radius)
		var s := crng.randf_range(20.0, 36.0)
		var basis := Basis(Vector3.UP, crng.randf() * TAU).scaled(Vector3(s * crng.randf_range(0.85, 1.1), s * crng.randf_range(0.30, 0.46), s * crng.randf_range(0.85, 1.15)))
		sea_transforms.append(Transform3D(basis, p))
	_add_multimesh("CloudSea", sea_transforms, cloud_mesh, cloud_material, false)

	# 青丘山腰云带：贴着山腰上下成层，更扁更薄，和水平雾面一起形成云海层次
	var waist_transforms: Array[Transform3D] = []
	for i in 36:
		var angle := TAU * float(i) / 36.0 + crng.randf_range(-0.20, 0.20)
		var radius := crng.randf_range(24.0, 82.0)
		var layer_y := 32.0 + float(i % 4) * 6.2 + crng.randf_range(-2.0, 2.0)
		var p := Vector3(mountain.x + cos(angle) * radius, layer_y, mountain.y + sin(angle) * radius)
		var s := crng.randf_range(14.0, 24.0)
		var basis := Basis(Vector3.UP, crng.randf() * TAU).scaled(Vector3(s, s * crng.randf_range(0.28, 0.42), s * crng.randf_range(0.85, 1.1)))
		waist_transforms.append(Transform3D(basis, p))
	_add_multimesh("MountainClouds", waist_transforms, cloud_mesh, waist_cloud_material, false)


# ============================================================================
# 晨光光柱：招摇林 / 草甸上方的体积光聚光（Forward+ volumetric fog 可见光柱）
# ============================================================================

func _build_sun_shafts() -> void:
	var shafts := [
		["SunShaftForestA", Vector3(-90.0, 41.0, -101.0), Vector3(-82.2, 21.2, -85.5), 15.0, 2.0, 1.7],
		["SunShaftForestB", Vector3(-77.0, 38.0, -92.0), Vector3(-80.4, 21.0, -78.5), 13.0, 1.6, 1.3],
		["SunShaftMeadow", Vector3(36.0, 40.0, 66.0), Vector3(28.0, 9.0, 54.0), 18.0, 1.6, 1.2],
	]
	for sh in shafts:
		var light := SpotLight3D.new()
		light.name = String(sh[0])
		light.light_color = Color(1.0, 0.86, 0.62)
		light.light_energy = float(sh[4])
		light.light_volumetric_fog_energy = float(sh[5])
		light.light_specular = 0.2
		light.spot_range = 54.0
		light.spot_angle = float(sh[3])
		light.spot_angle_attenuation = 0.9
		light.spot_attenuation = 1.1
		light.shadow_enabled = true
		light.shadow_bias = 0.05
		light.shadow_normal_bias = 1.5
		add_child(light)
		light.global_position = sh[1]
		light.look_at(sh[2], Vector3.UP)

	# 显式斜向光带卡片（加法混合，模拟穿过林冠的晨光光柱）
	var beam_specs := [
		["SunBeamForestA", Vector3(-89.0, 42.0, -100.0), Vector3(-82.0, 21.0, -85.0), 1.1, 5.2, 0.115],
		["SunBeamForestB", Vector3(-76.0, 40.0, -91.0), Vector3(-79.8, 20.8, -77.5), 0.9, 3.8, 0.085],
		["SunBeamForestC", Vector3(-95.0, 44.0, -108.0), Vector3(-87.0, 23.0, -94.0), 1.2, 4.6, 0.09],
		["SunBeamMeadow", Vector3(34.0, 39.0, 64.0), Vector3(27.5, 9.2, 52.0), 1.2, 5.0, 0.08],
	]
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = load("res://scripts/visuals/sunbeam.gdshader")
	beam_mat.set_shader_parameter("noise_tex", ProceduralTextures.get_paper())
	for bs in beam_specs:
		var builder := LowPolyBuilder.new()
		var top: Vector3 = bs[1]
		var bottom: Vector3 = bs[2]
		var w_top: float = float(bs[3])
		var w_bot: float = float(bs[4])
		var dir := (bottom - top).normalized()
		var right_a := dir.cross(Vector3.UP)
		if right_a.length_squared() < 0.0001:
			right_a = Vector3(1.0, 0.0, 0.0)
		right_a = right_a.normalized()
		var right_b := dir.cross(right_a).normalized()
		for right in [right_a, right_b]:
			var r: Vector3 = right
			var a0 := top - r * w_top * 0.5
			var b0 := top + r * w_top * 0.5
			var b1 := bottom + r * w_bot * 0.5
			var a1 := bottom - r * w_bot * 0.5
			builder.add_quad_uv(a0, b0, b1, a1,
				Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
				Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector3(0.0, 1.0, 0.0))
		var mi := MeshInstance3D.new()
		mi.name = String(bs[0])
		mi.mesh = builder.commit()
		var mat := beam_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("beam_color", Color(1.0, 0.86, 0.62, float(bs[5])))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	# 光柱落点的暖色补光（照亮林间小路、蕨类与行者）
	var patch_specs := [
		["SunPatchForest", Vector3(-82.0, 23.2, -86.0), 1.6, 14.0],
		["SunPatchForestB", Vector3(-79.6, 22.6, -78.0), 0.95, 10.0],
		["SunPatchMeadow", Vector3(27.5, 11.0, 52.0), 1.2, 13.0],
	]
	for ps in patch_specs:
		var patch := OmniLight3D.new()
		patch.name = String(ps[0])
		patch.position = ps[1]
		patch.light_color = Color(1.0, 0.86, 0.64)
		patch.light_energy = float(ps[2])
		patch.omni_range = float(ps[3])
		patch.omni_attenuation = 1.3
		patch.shadow_enabled = false
		add_child(patch)


## 局部雾体积（Forward+ volumetric fog）：低密度、带高度衰减与边缘淡出。
func _add_fog_volume(node_name: String, center: Vector3, size: Vector3, density: float, tint: Color) -> void:
	var vol := FogVolume.new()
	vol.name = node_name
	vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	vol.size = size
	vol.position = center
	var fm := FogMaterial.new()
	fm.density = density
	fm.albedo = tint
	fm.height_falloff = 0.18
	fm.edge_fade = 0.35
	vol.material = fm
	add_child(vol)


func _add_mist_plane(node_name: String, center: Vector3, size: Vector2, density: float, tint: Color, noise_scale: float, speed: float, threshold: float, sharpness: float, fade_start: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var mat := ShaderMaterial.new()
	mat.shader = load(MIST_SHADER_PATH)
	mat.set_shader_parameter("density", density)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("noise_scale", noise_scale)
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("threshold", threshold)
	mat.set_shader_parameter("sharpness", sharpness)
	mat.set_shader_parameter("fade_start", fade_start)
	mat.set_shader_parameter("soft_tex", ProceduralTextures.get_mist_radial())
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = plane
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ============================================================================
# 工具与统计
# ============================================================================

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
	for node_name in ["ForestTrees", "ForestTreesClusters", "ForestTreesUmbrella", "ForestTreesPines"]:
		var node := get_node_or_null(node_name) as MultiMeshInstance3D
		if node != null and node.multimesh != null:
			total += node.multimesh.instance_count
	return total


func get_grass_clump_count() -> int:
	var total := 0
	for node_name in ["MeadowGrass", "MeadowGrassGold", "MeadowGrassNear", "ForestGrass"]:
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
			generator.surface_height(crate.position.x, crate.position.z) + 0.75,
			crate.position.z
		)
	var pillar := parent.get_node_or_null("PillarA") as Node3D
	if pillar != null:
		pillar.position = Vector3(
			pillar.position.x,
			generator.surface_height(pillar.position.x, pillar.position.z) + 1.5,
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


func _get_rock_material() -> ShaderMaterial:
	return RockMaterial.get_material()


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


func _get_altar_glow_material() -> StandardMaterial3D:
	if _altar_glow_material == null:
		_altar_glow_material = StandardMaterial3D.new()
		_altar_glow_material.vertex_color_use_as_albedo = true
		_altar_glow_material.vertex_color_is_srgb = false
		_altar_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_altar_glow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_altar_glow_material.emission_enabled = true
		_altar_glow_material.emission = Color(0.32, 0.78, 0.62)
		_altar_glow_material.emission_energy_multiplier = 1.25
	return _altar_glow_material


func _get_altar_ember_material() -> StandardMaterial3D:
	if _altar_ember_material == null:
		_altar_ember_material = StandardMaterial3D.new()
		_altar_ember_material.vertex_color_use_as_albedo = true
		_altar_ember_material.vertex_color_is_srgb = false
		_altar_ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_altar_ember_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _altar_ember_material


## 水潭 mask（256×256）：R=岸边浅水白沫带，G=水深；供水面 Shader 做岸边泡沫与深浅变化。
func _build_water_mask() -> void:
	if _water_mask_texture != null:
		return
	var res := 256
	var center := QingqiuTerrainGenerator.POND_CENTER
	var half := Vector2(66.0, 78.0)
	var data := PackedByteArray()
	data.resize(res * res * 4)
	for py in res:
		var wz := center.y - half.y + (float(py) + 0.5) / float(res) * half.y * 2.0
		for px in res:
			var wx := center.x - half.x + (float(px) + 0.5) / float(res) * half.x * 2.0
			var p2 := Vector2(wx, wz)
			var h := generator.surface_height(wx, wz)
			var pw := generator.region_weight(p2, "pond")
			var pond_mask := clampf(pw * 2.6, 0.0, 1.0)
			# 岸线泡沫：只在紧贴水线的浅滩边缘出现（更细的 0.18m 泡沫带 + 外侧一圈淡淡湿岸）
			var band := clampf(1.0 - absf(h - (QingqiuTerrainGenerator.WATER_LEVEL + 0.02)) / 0.18, 0.0, 1.0)
			var foam := pow(band, 1.35) * pond_mask
			var depth := clampf((QingqiuTerrainGenerator.WATER_LEVEL - h) / 3.8, 0.0, 1.0) * pond_mask
			var i := (py * res + px) * 4
			data[i] = int(clampf(foam, 0.0, 1.0) * 255.0)
			data[i + 1] = int(clampf(depth, 0.0, 1.0) * 255.0)
			data[i + 2] = 0
			data[i + 3] = 255
	var img := Image.create_from_data(res, res, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	_water_mask_texture = ImageTexture.create_from_image(img)


func _get_water_material() -> ShaderMaterial:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = load(WATER_SHADER_PATH)
		_water_material.set_shader_parameter("shallow_color", Color(0.19, 0.47, 0.47))
		_water_material.set_shader_parameter("deep_color", Color(0.045, 0.22, 0.30))
		_water_material.set_shader_parameter("foam_color", Color(0.93, 0.97, 0.96))
		_water_material.set_shader_parameter("sky_color", Color(0.44, 0.64, 0.76))
		_water_material.set_shader_parameter("glint_color", Color(0.86, 0.95, 0.94))
		_water_material.set_shader_parameter("base_alpha", 0.52)
		_water_material.set_shader_parameter("glint_strength", 0.20)
		_water_material.set_shader_parameter("mask_tex", _water_mask_texture)
		_water_material.set_shader_parameter("pond_center", QingqiuTerrainGenerator.POND_CENTER)
		_water_material.set_shader_parameter("pond_half", Vector2(66.0, 78.0))
		_water_material.set_shader_parameter("fall_pos", Vector2(QingqiuTerrainGenerator.POND_CENTER.x - 26.2, QingqiuTerrainGenerator.POND_CENTER.y))
	return _water_material


func _get_waterfall_material() -> ShaderMaterial:
	if _waterfall_material == null:
		_waterfall_material = ShaderMaterial.new()
		_waterfall_material.shader = load(WATERFALL_SHADER_PATH)
		_waterfall_material.set_shader_parameter("water_color", Color(0.62, 0.80, 0.84))
		_waterfall_material.set_shader_parameter("foam_color", Color(0.95, 0.99, 0.99))
		_waterfall_material.set_shader_parameter("flow_speed", 1.15)
		_waterfall_material.set_shader_parameter("density", 0.92)
		_waterfall_material.set_shader_parameter("center_z", QingqiuTerrainGenerator.POND_CENTER.y)
		_waterfall_material.set_shader_parameter("ribbon_half_width", 3.0)
	return _waterfall_material


func _get_waterfall_front_material() -> ShaderMaterial:
	if _waterfall_front_material == null:
		_waterfall_front_material = ShaderMaterial.new()
		_waterfall_front_material.shader = load(WATERFALL_SHADER_PATH)
		_waterfall_front_material.set_shader_parameter("water_color", Color(0.80, 0.90, 0.92))
		_waterfall_front_material.set_shader_parameter("foam_color", Color(1.0, 1.0, 1.0))
		_waterfall_front_material.set_shader_parameter("flow_speed", 1.75)
		_waterfall_front_material.set_shader_parameter("density", 0.80)
		_waterfall_front_material.set_shader_parameter("center_z", QingqiuTerrainGenerator.POND_CENTER.y)
		_waterfall_front_material.set_shader_parameter("ribbon_half_width", 1.7)
	return _waterfall_front_material


func _get_waterfall_back_material() -> ShaderMaterial:
	if _waterfall_back_material == null:
		_waterfall_back_material = ShaderMaterial.new()
		_waterfall_back_material.shader = load(WATERFALL_SHADER_PATH)
		_waterfall_back_material.set_shader_parameter("water_color", Color(0.46, 0.65, 0.72))
		_waterfall_back_material.set_shader_parameter("foam_color", Color(0.86, 0.94, 0.96))
		_waterfall_back_material.set_shader_parameter("flow_speed", 0.78)
		_waterfall_back_material.set_shader_parameter("density", 0.86)
		_waterfall_back_material.set_shader_parameter("center_z", QingqiuTerrainGenerator.POND_CENTER.y)
		_waterfall_back_material.set_shader_parameter("ribbon_half_width", 2.35)
	return _waterfall_back_material


func _get_distant_mountain_material() -> ShaderMaterial:
	if _distant_mountain_material == null:
		_distant_mountain_material = ShaderMaterial.new()
		_distant_mountain_material.shader = load(DISTANT_MOUNTAIN_SHADER_PATH)
		_distant_mountain_material.set_shader_parameter("paper_tex", ProceduralTextures.get_paper())
		_distant_mountain_material.set_shader_parameter("haze_low", Color(0.76, 0.84, 0.86))
		_distant_mountain_material.set_shader_parameter("haze_high", Color(0.52, 0.67, 0.75))
	return _distant_mountain_material


func _get_foam_material() -> ShaderMaterial:
	if _foam_material == null:
		_foam_material = ShaderMaterial.new()
		_foam_material.shader = load(FOAM_SHADER_PATH)
		_foam_material.set_shader_parameter("foam_color", Color(0.95, 0.99, 1.0))
		_foam_material.set_shader_parameter("mist_color", Color(0.72, 0.88, 0.90))
		_foam_material.set_shader_parameter("density", 0.82)
		_foam_material.set_shader_parameter("half_x", 7.5)
		_foam_material.set_shader_parameter("half_z", 6.0)
	return _foam_material
