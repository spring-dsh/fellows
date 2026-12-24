class_name PlayerVisual
extends Node3D

## 行者程序化形象（v0.1.10 精修）：写实向水墨冒险者。
## 比例：脚底 y≈0、兜帽顶 y≈1.80；肩宽（含肩甲）≈0.63、髋高 0.93、大腿 0.42、小腿 0.51。
## 配色：深靛 / 墨青连帽斗篷 + 赭石 / 棕色分层皮甲 + 朱砂点缀 + 深色长裤 + 缠布绑腿 + 皮靴。
## 材质：所有网格共用 character.gdshader 的同一 ShaderMaterial；顶点色 alpha 约定——
##   alpha≈0 = 皮革（shader 内采样 leather_cloth 明度纹理），alpha≈1 = 布料 / 皮肤 / 金属 / 竹木。
## 节点式程序化动画：待机呼吸、走路 / 跑步摆腿 + 膝弯 + 重心起伏、采集俯身、披风 / 腰带垂布 / 矛缨 / 帽饰摆动。
## 角色面朝 -Z（Godot 前向），相机在 +Z 后方看到兜帽、披风、背后长剑与右后腰小竹篓。
## 碰撞胶囊（0.4 / 1.8）与第三人称相机参数完全不变；未改动 scenes/player.tscn、scripts/player.gd。

# --- 比例基准（米） ---
const HIP_Y := 0.93
const THIGH_LEN := 0.42
const SHOULDER_X := 0.225
const SHOULDER_Y := 0.46
const HEAD_PIVOT_Y := 0.52

# --- 色板（线性顶点色；shader 不再整体 1.55x，所以取偏亮的中低明度色） ---
const SKIN := Color(0.84, 0.55, 0.36)
const SKIN_LIGHT := Color(0.95, 0.70, 0.47)
const SKIN_DARK := Color(0.50, 0.30, 0.19)
const SKIN_SHADOW := Color(0.30, 0.17, 0.105)
const HAIR := Color(0.058, 0.045, 0.034)
const EYE := Color(0.075, 0.055, 0.04)

const CLOAK := Color(0.12, 0.18, 0.215)
const CLOAK_LIGHT := Color(0.205, 0.285, 0.32)
const CLOAK_DARK := Color(0.048, 0.078, 0.098)
const CLOAK_DEEP := Color(0.032, 0.062, 0.072)

const TUNIC := Color(0.30, 0.25, 0.19)
const TUNIC_DARK := Color(0.16, 0.13, 0.10)
const TUNIC_LIGHT := Color(0.40, 0.35, 0.28)
const PANTS := Color(0.19, 0.20, 0.245)
const PANTS_DARK := Color(0.095, 0.10, 0.125)
const PANTS_LIGHT := Color(0.27, 0.28, 0.33)

const WRAP := Color(0.42, 0.36, 0.27)
const WRAP_LIGHT := Color(0.53, 0.45, 0.34)
const WRAP_DARK := Color(0.27, 0.22, 0.16)

const LEATHER_BLACK := Color(0.115, 0.07, 0.042)
const LEATHER_DARK := Color(0.23, 0.145, 0.085)
const LEATHER_MID := Color(0.50, 0.33, 0.18)
const LEATHER_LIGHT := Color(0.66, 0.47, 0.25)
const OCHRE := Color(0.62, 0.44, 0.23)
const OCHRE_DARK := Color(0.35, 0.24, 0.13)

const CINNABAR := Color(0.65, 0.145, 0.08)
const CINNABAR_DARK := Color(0.33, 0.065, 0.04)
const CINNABAR_LIGHT := Color(0.82, 0.27, 0.15)

const BAMBOO := Color(0.70, 0.56, 0.35)
const BAMBOO_LIGHT := Color(0.86, 0.73, 0.48)
const BAMBOO_DARK := Color(0.37, 0.27, 0.155)
const WOOD := Color(0.34, 0.23, 0.14)
const WOOD_DARK := Color(0.20, 0.13, 0.08)
const STEEL := Color(0.70, 0.73, 0.74)
const STEEL_DARK := Color(0.30, 0.33, 0.35)
const BRASS := Color(0.78, 0.61, 0.30)
const BRASS_DARK := Color(0.36, 0.26, 0.12)
const SOLE := Color(0.055, 0.045, 0.04)
const JADE := Color(0.34, 0.62, 0.52)
const JADE_DARK := Color(0.18, 0.37, 0.30)
const HERB := Color(0.22, 0.32, 0.16)
const HERB_DARK := Color(0.11, 0.18, 0.085)

var _material: ShaderMaterial
var _model: Node3D
var _torso: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _spear_pivot: Node3D
var _spear_tassel: Node3D
var _cape_1: Node3D
var _cape_2: Node3D
var _sash_pivot: Node3D
var _hat_tassel: Node3D
var _time: float = 0.0
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _run_blend: float = 0.0
var _gather_blend: float = 0.0


func _ready() -> void:
	_build()


func _get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://scripts/visuals/character.gdshader")
		_material.set_shader_parameter("paper_tex", ProceduralTextures.get_paper())
		_material.set_shader_parameter("leather_tex", AITextures.get_texture("leather_cloth"))
		_material.set_shader_parameter("leather_strength", 0.36)
		_material.set_shader_parameter("leather_tex_scale", 2.4)
		_material.set_shader_parameter("leather_gain", 1.06)
		_material.set_shader_parameter("cloth_noise", 0.045)
		_material.set_shader_parameter("edge_strength", 0.10)
		_material.set_shader_parameter("albedo_gain", 1.0)
		_material.set_shader_parameter("shadow_lift", 0.09)
		_material.set_shader_parameter("rim_strength", 0.16)
		_material.set_shader_parameter("rim_power", 2.6)
	return _material


## 皮革 / 金属等需要 leather_cloth 纹理的部件：alpha=0 作为 shader 的材质掩码。
func _le(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


func _mul(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), c.a)


func _attach(parent: Node3D, builder: LowPolyBuilder, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = builder.commit()
	mi.material_override = _get_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _build() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)

	_leg_l = _build_leg(-1.0)
	_leg_r = _build_leg(1.0)

	_torso = Node3D.new()
	_torso.name = "TorsoPivot"
	_torso.position = Vector3(0.0, HIP_Y, 0.0)
	_model.add_child(_torso)

	_build_torso_mesh()
	_build_basket_mesh()
	_build_sword()
	_build_sash_and_cape()

	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)
	_arm_l.name = "ArmLeftPivot"
	_arm_r.name = "ArmRightPivot"
	_torso.add_child(_arm_l)
	_torso.add_child(_arm_r)
	_build_spear(_arm_r)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, HEAD_PIVOT_Y, 0.0)
	_torso.add_child(_head_pivot)
	_build_head_mesh()


# =====================================================================
# 几何辅助
# =====================================================================

## 椭圆截面棱柱：base 为底面圆心，向上生长。比圆形 add_prism 更贴合躯干 / 四肢的自然截面。
func _add_ellipse_prism(b: LowPolyBuilder, base: Vector3, rx_bottom: float, rz_bottom: float, rx_top: float, rz_top: float, height: float, segments: int, col_bottom: Color, col_top: Color, yaw: float = 0.0, cap_top: bool = false, cap_bottom: bool = false) -> void:
	var top_center := base + Vector3(0.0, height, 0.0)
	for i in segments:
		var a0 := yaw + TAU * float(i) / float(segments)
		var a1 := yaw + TAU * float(i + 1) / float(segments)
		var mid := (a0 + a1) * 0.5
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var b0 := base + Vector3(d0.x * rx_bottom, 0.0, d0.z * rz_bottom)
		var b1 := base + Vector3(d1.x * rx_bottom, 0.0, d1.z * rz_bottom)
		var t0 := top_center + Vector3(d0.x * rx_top, 0.0, d0.z * rz_top)
		var t1 := top_center + Vector3(d1.x * rx_top, 0.0, d1.z * rz_top)
		var outward := Vector3(cos(mid) / maxf((rx_bottom + rx_top) * 0.5, 0.001), 0.0, sin(mid) / maxf((rz_bottom + rz_top) * 0.5, 0.001)).normalized()
		b.add_quad_colors(b0, b1, t1, t0, col_bottom, col_bottom, col_top, col_top, outward)
		if cap_top:
			b.add_triangle(top_center, t0, t1, _mul(col_top, 1.04), Vector3.UP)
		if cap_bottom:
			b.add_triangle(base, b1, b0, _mul(col_bottom, 0.72), Vector3.DOWN)


## 三段色渐变的光滑椭球：用于头部——帽檐下压暗的上半脸 / 面中暖肤色 / 下巴阴影。
## 仍是同一套顶点色 + 平直 / 光滑法线数据，不引入额外材质或贴图。
func _add_shaded_ellipsoid(b: LowPolyBuilder, center: Vector3, radii: Vector3, rings: int, segments: int, color_top: Color, color_mid: Color, color_bottom: Color, mid_t: float = 0.56) -> void:
	var ring_count: int = maxi(rings, 3)
	var seg_count: int = maxi(segments, 4)
	var grid: Array = []
	for r in ring_count + 1:
		var phi := PI * float(r) / float(ring_count)
		var row: Array = []
		for sg in seg_count + 1:
			var theta := TAU * float(sg) / float(seg_count)
			var nx := sin(phi) * cos(theta)
			var ny := cos(phi)
			var nz := sin(phi) * sin(theta)
			var t := 1.0 - float(r) / float(ring_count)
			var c: Color
			if t >= mid_t:
				c = color_mid.lerp(color_top, (t - mid_t) / maxf(1.0 - mid_t, 0.001))
			else:
				c = color_bottom.lerp(color_mid, t / maxf(mid_t, 0.001))
			row.append({
				"p": center + Vector3(nx * radii.x, ny * radii.y, nz * radii.z),
				"n": Vector3(nx / maxf(radii.x, 0.001), ny / maxf(radii.y, 0.001), nz / maxf(radii.z, 0.001)).normalized(),
				"c": c,
			})
		grid.append(row)
	for r in ring_count:
		for sg in seg_count:
			var a: Dictionary = grid[r][sg]
			var b2: Dictionary = grid[r + 1][sg]
			var c2: Dictionary = grid[r + 1][sg + 1]
			var d: Dictionary = grid[r][sg + 1]
			var pa: Vector3 = a["p"]
			var pb: Vector3 = b2["p"]
			var pc: Vector3 = c2["p"]
			var pd: Vector3 = d["p"]
			var na: Vector3 = a["n"]
			var nb: Vector3 = b2["n"]
			var nc: Vector3 = c2["n"]
			var nd: Vector3 = d["n"]
			var ca: Color = a["c"]
			var cb: Color = b2["c"]
			var cc: Color = c2["c"]
			var cd: Color = d["c"]
			_push_smooth_tri(b, pa, pb, pc, na, nb, nc, ca, cb, cc, center)
			_push_smooth_tri(b, pa, pc, pd, na, nc, nd, ca, cc, cd, center)


## 直接写入平滑法线三角面（与 LowPolyBuilder.add_ellipsoid 同样的数据布局，但允许三段顶点色）。
func _push_smooth_tri(b: LowPolyBuilder, a: Vector3, c: Vector3, d: Vector3, na: Vector3, nc: Vector3, nd: Vector3, ca: Color, cc: Color, cd: Color, center: Vector3) -> void:
	var centroid := (a + c + d) / 3.0
	if (c - a).cross(d - a).dot(centroid - center) < 0.0:
		var tmp := c
		c = d
		d = tmp
		var tn := nc
		nc = nd
		nd = tn
		var tc := cc
		cc = cd
		cd = tc
	b.vertices.append(a)
	b.vertices.append(c)
	b.vertices.append(d)
	b.normals.append(na)
	b.normals.append(nc)
	b.normals.append(nd)
	b.colors.append(ca)
	b.colors.append(cc)
	b.colors.append(cd)
	b.uvs.append(Vector2.ZERO)
	b.uvs.append(Vector2.ZERO)
	b.uvs.append(Vector2.ZERO)


## 沿任意轴的矩形条（a→c），half_w 为宽度（face_ref 与轴的外积方向），half_t 为厚度（法向）。
func _add_oriented_bar(b: LowPolyBuilder, a: Vector3, c: Vector3, half_w: float, half_t: float, color: Color, face_ref: Vector3) -> void:
	_add_tapered_bar(b, a, c, half_w, half_w, half_t, half_t, color, face_ref)


## 两端宽度可不同的条状几何：剑鞘收尖、布带、剑穗等。
func _add_tapered_bar(b: LowPolyBuilder, a: Vector3, c: Vector3, half_w_a: float, half_w_c: float, half_t_a: float, half_t_c: float, color: Color, face_ref: Vector3) -> void:
	var axis := c - a
	if axis.length_squared() < 0.000001:
		return
	var dir := axis.normalized()
	var side := dir.cross(face_ref)
	if side.length_squared() < 0.000001:
		side = dir.cross(Vector3(0.0, 1.0, 0.0))
	side = side.normalized()
	var thick := side.cross(dir).normalized()
	var p := [
		a - side * half_w_a - thick * half_t_a, a + side * half_w_a - thick * half_t_a,
		a + side * half_w_a + thick * half_t_a, a - side * half_w_a + thick * half_t_a,
		c - side * half_w_c - thick * half_t_c, c + side * half_w_c - thick * half_t_c,
		c + side * half_w_c + thick * half_t_c, c - side * half_w_c + thick * half_t_c,
	]
	var faces := [
		[0, 1, 2, 3, -thick], [5, 4, 7, 6, thick], [4, 0, 3, 7, -side],
		[1, 5, 6, 2, side], [3, 2, 6, 7, dir], [4, 5, 1, 0, -dir],
	]
	for f in faces:
		var out: Vector3 = f[4]
		b.add_quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], color, out)


## 叶形矛头：菱形截面的两段收尖，比四棱锥更像石刃 / 铁刃。
func _add_leaf_blade(b: LowPolyBuilder, base_center: Vector3, half_w: float, half_t: float, height: float, color: Color, face_color: Color, yaw: float = 0.0) -> void:
	var sections := [
		[0.0, 0.30, 0.50],
		[0.30, 1.00, 1.00],
		[0.62, 0.74, 0.62],
	]
	var cs := cos(yaw)
	var sn := sin(yaw)
	var rings: Array = []
	for s in sections:
		var y := height * float(s[0])
		var w := half_w * float(s[1])
		var t := half_t * float(s[2])
		rings.append([
			base_center + Vector3(-w * cs, y, -w * sn),
			base_center + Vector3(0.0, y, -t),
			base_center + Vector3(w * cs, y, w * sn),
			base_center + Vector3(0.0, y, t),
		])
	var tip := base_center + Vector3(0.0, height, 0.0)
	for r in range(rings.size() - 1):
		var ring_a: Array = rings[r]
		var ring_b: Array = rings[r + 1]
		for k in 4:
			var k2 := (k + 1) % 4
			var a: Vector3 = ring_a[k]
			var b2: Vector3 = ring_a[k2]
			var c: Vector3 = ring_b[k2]
			var d: Vector3 = ring_b[k]
			var mid_dir: Vector3 = ((a + b2 + c + d) * 0.25 - (base_center + Vector3(0.0, (a.y + d.y) * 0.5, 0.0)))
			var face_col: Color = face_color if k % 2 == 0 else color
			b.add_quad(a, b2, c, d, face_col, Vector3(mid_dir.x, 0.0, mid_dir.z))
	var last: Array = rings[rings.size() - 1]
	for k in 4:
		var k2 := (k + 1) % 4
		var face_col: Color = face_color if k % 2 == 0 else color
		var p0: Vector3 = last[k]
		var p1: Vector3 = last[k2]
		var mid_dir2: Vector3 = ((p0 + p1) * 0.5 - Vector3(base_center.x, (p0.y + p1.y) * 0.5, base_center.z))
		b.add_triangle(p0, p1, tip, face_col, Vector3(mid_dir2.x, 0.2, mid_dir2.z))


## 平铺布料面片（腰带垂布等），带竖向褶皱与渐变。
func _add_flat_cloth(b: LowPolyBuilder, x_left: float, x_right: float, y_top: float, y_bottom: float, z_top: float, z_bottom: float, cols: int, rows: int, col_top: Color, col_mid: Color, col_bottom: Color, fold: float) -> void:
	var grid: Array = []
	for r in rows + 1:
		var v := float(r) / float(rows)
		var row: Array = []
		var y := lerpf(y_top, y_bottom, v)
		var hw := (x_right - x_left) * 0.5
		var cx := (x_left + x_right) * 0.5
		for c in cols + 1:
			var u := float(c) / float(cols)
			var x := cx + lerpf(-hw, hw, u)
			var z := lerpf(z_top, z_bottom, v) + sin(u * PI * 2.0 + v * 2.4) * fold * (0.5 + 0.5 * v)
			var base_col: Color = col_top.lerp(col_mid, v * 2.0) if v < 0.5 else col_mid.lerp(col_bottom, (v - 0.5) * 2.0)
			var shade := 0.92 + 0.12 * absf(sin(u * PI * 2.0 + v * 2.4))
			row.append({"p": Vector3(x, y, z), "c": _mul(base_col, shade)})
		grid.append(row)
	for r in rows:
		for c in cols:
			var a: Dictionary = grid[r][c]
			var d: Dictionary = grid[r][c + 1]
			var e: Dictionary = grid[r + 1][c + 1]
			var f: Dictionary = grid[r + 1][c]
			b.add_quad_colors(a["p"], d["p"], e["p"], f["p"], a["c"], d["c"], e["c"], f["c"], Vector3(0.0, 0.0, 1.0))


## 斗篷面片：绕后背的圆弧包裹 + 竖褶 + 自上而下渐变；可选皮革包边下摆。
func _add_cloak_panel(b: LowPolyBuilder, half_w_top: float, half_w_bottom: float, y_top: float, y_bottom: float, z_top: float, z_bottom: float, arc_top: float, arc_bottom: float, cols: int, rows: int, col_top: Color, col_mid: Color, col_bottom: Color, fold_count: float, fold_amp: float, hem_color: Color = Color(0.0, 0.0, 0.0, 0.0), hem_height: float = 0.0, hem_drop: float = 0.0) -> void:
	var grid: Array = []
	for r in rows + 1:
		var v := float(r) / float(rows)
		var row: Array = []
		var hw: float = lerpf(half_w_top, half_w_bottom, v)
		var y: float = lerpf(y_top, y_bottom, v)
		var zc: float = lerpf(z_top, z_bottom, v)
		var arc: float = lerpf(arc_top, arc_bottom, v)
		var s_arc: float = maxf(sin(arc), 0.001)
		for c in cols + 1:
			var u := float(c) / float(cols)
			var s := (u - 0.5) * 2.0
			var theta := s * arc
			var x := sin(theta) * hw / s_arc
			var z := zc - (1.0 - cos(theta)) * hw / s_arc
			var fold_phase := u * PI * 2.0 * fold_count + v * 2.0
			var fold_wave := sin(fold_phase)
			z += fold_wave * fold_amp * (0.25 + 0.75 * v)
			x += sin(fold_phase * 0.5 + 0.8) * 0.010 * v
			y += sin(u * PI * 3.0 + 0.6) * 0.010 * v * v
			# 下摆中央略垂，形成披风的浅尖摆；两侧略短
			y -= hem_drop * pow(1.0 - absf(s), 2.0) * v * v
			var base_col: Color = col_top.lerp(col_mid, v * 2.0) if v < 0.5 else col_mid.lerp(col_bottom, (v - 0.5) * 2.0)
			# 褶谷压暗并偏向墨绿暗部，褶脊提亮：从背面能读出 2~3 道大褶
			base_col = base_col.lerp(col_bottom, (0.5 - 0.5 * fold_wave) * 0.30)
			var shade := 0.86 + 0.16 * absf(fold_wave)
			shade *= 1.0 - 0.10 * s * s
			row.append({"p": Vector3(x, y, z), "c": _mul(base_col, shade)})
		grid.append(row)
	for r in rows:
		for c in cols:
			var a: Dictionary = grid[r][c]
			var d: Dictionary = grid[r][c + 1]
			var e: Dictionary = grid[r + 1][c + 1]
			var f: Dictionary = grid[r + 1][c]
			b.add_quad_colors(a["p"], d["p"], e["p"], f["p"], a["c"], d["c"], e["c"], f["c"], Vector3(0.0, 0.0, 1.0))
	if hem_height > 0.001:
		for c in cols:
			var h0: Dictionary = grid[rows][c]
			var h1: Dictionary = grid[rows][c + 1]
			var p0: Vector3 = h0["p"]
			var p1: Vector3 = h1["p"]
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var s0 := sin(u0 * PI * 2.0 * fold_count + 2.0)
			var s1 := sin(u1 * PI * 2.0 * fold_count + 2.0)
			var c0a := _mul(hem_color, 0.90 + 0.10 * absf(s0))
			var c1a := _mul(hem_color, 0.90 + 0.10 * absf(s1))
			b.add_quad_colors(p0, p1, p1 + Vector3(0.0, -hem_height, 0.004), p0 + Vector3(0.0, -hem_height, 0.004), c0a, c1a, c1a, c0a, Vector3(0.0, 0.0, 1.0))


# =====================================================================
# 双腿
# =====================================================================

func _build_leg(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "LegLeftPivot" if side < 0.0 else "LegRightPivot"
	pivot.position = Vector3(0.105 * side, HIP_Y, 0.0)
	_model.add_child(pivot)

	var b := LowPolyBuilder.new()
	# 深色长裤大腿：髋部略宽、膝上收窄
	_add_ellipse_prism(b, Vector3(0.0, -THIGH_LEN, 0.0), 0.070, 0.078, 0.098, 0.108, THIGH_LEN, 10, PANTS_DARK, PANTS, 0.0, false)
	# 外侧裤缝（略浅的布条，给大腿一道竖向结构）
	b.add_box(Vector3(0.082 * side, -0.215, -0.012), Vector3(0.011, 0.28, 0.030), PANTS_LIGHT, 0.0)
	# 右腿多一道皮革腿带 + 铜扣，打破对称、呼应皮甲
	if side > 0.0:
		_add_ellipse_prism(b, Vector3(0.0, -0.31, 0.0), 0.083, 0.091, 0.087, 0.095, 0.042, 10, _le(LEATHER_DARK), _le(LEATHER_DARK), 0.0, false)
		b.add_box(Vector3(0.080, -0.289, -0.050), Vector3(0.020, 0.030, 0.014), BRASS, 0.0)
	_attach(pivot, b, "LegMesh")

	var knee := Node3D.new()
	knee.name = "KneePivot"
	knee.position = Vector3(0.0, -THIGH_LEN, 0.0)
	pivot.add_child(knee)
	var kb := LowPolyBuilder.new()
	# 圆形皮护膝（缩小、压暗，避免成为浮在裤子上的浅色圆块）
	kb.add_ellipsoid(Vector3(0.0, 0.0, -0.058), Vector3(0.054, 0.055, 0.026), 5, 9, _le(LEATHER_MID.lerp(LEATHER_DARK, 0.30)), _le(LEATHER_DARK))
	# 缠布绑腿：布基 + 三道较薄的交错缠带（不再像白袜）
	_add_ellipse_prism(kb, Vector3(0.0, -0.33, 0.0), 0.052, 0.058, 0.072, 0.078, 0.33, 10, WRAP_DARK, WRAP, 0.15, false)
	_add_ellipse_prism(kb, Vector3(0.0, -0.258, 0.0), 0.060, 0.066, 0.063, 0.069, 0.030, 10, WRAP_LIGHT, _mul(WRAP_LIGHT, 1.05), 0.42, false)
	_add_ellipse_prism(kb, Vector3(0.0, -0.175, 0.0), 0.065, 0.071, 0.068, 0.074, 0.030, 10, WRAP_DARK, _mul(WRAP_DARK, 1.15), 0.66, false)
	_add_ellipse_prism(kb, Vector3(0.0, -0.092, 0.0), 0.070, 0.076, 0.073, 0.079, 0.030, 10, WRAP_LIGHT, _mul(WRAP_LIGHT, 1.05), 0.18, false)
	# 靴筒（压暗）+ 翻口 + 脚踝绑带
	_add_ellipse_prism(kb, Vector3(0.0, -0.47, 0.0), 0.062, 0.070, 0.075, 0.082, 0.20, 10, _le(LEATHER_BLACK), _le(LEATHER_DARK.lerp(LEATHER_MID, 0.35)), 0.0, true)
	_add_ellipse_prism(kb, Vector3(0.0, -0.298, 0.0), 0.080, 0.088, 0.084, 0.092, 0.032, 10, _le(LEATHER_DARK), _le(LEATHER_MID), 0.0, true)
	_add_ellipse_prism(kb, Vector3(0.0, -0.274, 0.0), 0.085, 0.093, 0.083, 0.091, 0.012, 10, _le(OCHRE_DARK), _le(LEATHER_DARK), 0.0, false)
	_add_ellipse_prism(kb, Vector3(0.0, -0.410, 0.0), 0.072, 0.080, 0.073, 0.081, 0.020, 10, _le(OCHRE_DARK), _le(OCHRE), 0.0, false)
	kb.add_box(Vector3(0.070 * side, -0.395, -0.045), Vector3(0.020, 0.028, 0.016), BRASS, 0.0)
	# 靴面 + 鞋头 + 鞋底
	kb.add_ellipsoid(Vector3(0.0, -0.442, -0.045), Vector3(0.068, 0.055, 0.135), 5, 10, _le(LEATHER_MID.lerp(LEATHER_DARK, 0.35)), _le(LEATHER_DARK))
	kb.add_ellipsoid(Vector3(0.0, -0.452, -0.147), Vector3(0.060, 0.047, 0.055), 4, 9, _le(LEATHER_MID.lerp(LEATHER_LIGHT, 0.30)), _le(LEATHER_MID))
	# 靴筒正面缝线（窄皮条）
	kb.add_box(Vector3(0.0, -0.385, -0.080), Vector3(0.010, 0.135, 0.010), _le(LEATHER_DARK), 0.0)
	_add_ellipse_prism(kb, Vector3(0.0, -0.512, -0.045), 0.074, 0.142, 0.074, 0.142, 0.026, 10, SOLE, SOLE, 0.0, true)
	# 脚背绑带 + 铜扣
	kb.add_box(Vector3(0.0, -0.430, -0.100), Vector3(0.132, 0.018, 0.026), _le(OCHRE_DARK), 0.0)
	kb.add_box(Vector3(0.0, -0.428, -0.100), Vector3(0.024, 0.024, 0.030), BRASS, 0.0)
	_attach(knee, kb, "KneeMesh")
	if side < 0.0:
		_knee_l = knee
	else:
		_knee_r = knee
	return pivot


# =====================================================================
# 双臂
# =====================================================================

func _build_arm(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(SHOULDER_X * side, SHOULDER_Y, 0.0)
	var b := LowPolyBuilder.new()
	# 深靛布袖上臂
	_add_ellipse_prism(b, Vector3(0.0, -0.27, 0.0), 0.060, 0.066, 0.082, 0.088, 0.29, 10, CLOAK_DARK, CLOAK, 0.0, false)
	# 肘部袖口翻边
	_add_ellipse_prism(b, Vector3(0.0, -0.285, 0.0), 0.066, 0.072, 0.070, 0.076, 0.028, 10, CLOAK_DARK, CLOAK_LIGHT, 0.0, false)
	# 圆润肩甲 + 下层叠片
	b.add_ellipsoid(Vector3(0.0, 0.008, 0.0), Vector3(0.094, 0.074, 0.102), 5, 10, _le(LEATHER_MID), _le(LEATHER_DARK))
	b.add_ellipsoid(Vector3(0.020 * side, -0.052, 0.0), Vector3(0.085, 0.058, 0.094), 4, 9, _le(LEATHER_DARK), _le(_mul(LEATHER_DARK, 0.82)))
	_add_ellipse_prism(b, Vector3(0.0, -0.086, 0.0), 0.080, 0.088, 0.076, 0.084, 0.022, 10, _le(OCHRE_DARK), _le(LEATHER_LIGHT), 0.0, false)
	# 肩甲铆钉
	b.add_ellipsoid(Vector3(0.060 * side, -0.008, -0.070), Vector3(0.014, 0.014, 0.012), 3, 6, BRASS, BRASS_DARK)
	# 上臂皮革臂环
	_add_ellipse_prism(b, Vector3(0.0, -0.185, 0.0), 0.070, 0.076, 0.074, 0.080, 0.032, 10, _le(LEATHER_DARK), _le(LEATHER_MID), 0.0, false)
	b.add_ellipsoid(Vector3(0.064 * side, -0.169, -0.035), Vector3(0.012, 0.012, 0.010), 3, 6, BRASS, BRASS_DARK)
	_attach(pivot, b, "ArmMesh")

	var elbow := Node3D.new()
	elbow.name = "ElbowPivot"
	elbow.position = Vector3(0.0, -0.27, 0.0)
	pivot.add_child(elbow)
	var eb := LowPolyBuilder.new()
	# 肘下布袖
	_add_ellipse_prism(eb, Vector3(0.0, -0.11, 0.0), 0.055, 0.060, 0.065, 0.070, 0.13, 10, CLOAK, CLOAK_DARK, 0.0, false)
	# 皮革护腕 + 上下包边 + 两道绑带 + 朱砂细绳
	_add_ellipse_prism(eb, Vector3(0.0, -0.29, 0.0), 0.045, 0.050, 0.061, 0.067, 0.19, 10, _le(LEATHER_MID), _le(LEATHER_DARK), 0.0, false)
	_add_ellipse_prism(eb, Vector3(0.0, -0.305, 0.0), 0.050, 0.055, 0.048, 0.053, 0.020, 10, _le(LEATHER_DARK), _le(OCHRE_DARK), 0.0, false)
	_add_ellipse_prism(eb, Vector3(0.0, -0.140, 0.0), 0.060, 0.066, 0.058, 0.064, 0.022, 10, _le(OCHRE_DARK), _le(LEATHER_LIGHT), 0.0, false)
	_add_ellipse_prism(eb, Vector3(0.0, -0.238, 0.0), 0.058, 0.064, 0.058, 0.064, 0.020, 10, _le(LEATHER_LIGHT), _le(OCHRE), 0.0, false)
	_add_ellipse_prism(eb, Vector3(0.0, -0.190, 0.0), 0.060, 0.066, 0.060, 0.066, 0.018, 10, _le(LEATHER_LIGHT), _le(OCHRE), 0.0, false)
	_add_ellipse_prism(eb, Vector3(0.0, -0.268, 0.0), 0.047, 0.052, 0.047, 0.052, 0.012, 10, CINNABAR_DARK, CINNABAR, 0.0, false)
	eb.add_ellipsoid(Vector3(0.052 * side, -0.228, -0.040), Vector3(0.013, 0.013, 0.011), 3, 6, BRASS, BRASS_DARK)
	# 手 + 拇指
	eb.add_ellipsoid(Vector3(0.0, -0.345, -0.005), Vector3(0.043, 0.055, 0.050), 5, 9, SKIN, SKIN_DARK)
	eb.add_ellipsoid(Vector3(-0.035 * side, -0.330, -0.045), Vector3(0.022, 0.032, 0.026), 4, 7, SKIN, SKIN_DARK)
	_attach(elbow, eb, "ForearmMesh")
	if side < 0.0:
		_elbow_l = elbow
	else:
		_elbow_r = elbow
	return pivot


# =====================================================================
# 躯干：布袍 / 分层皮甲 / 皮带 / 斜挎带 / 兜帽披肩
# =====================================================================

func _build_torso_mesh() -> void:
	var b := LowPolyBuilder.new()
	# --- 下摆布袍 + 包边，覆盖到膝上 ---
	_add_ellipse_prism(b, Vector3(0.0, -0.24, 0.0), 0.172, 0.140, 0.156, 0.122, 0.34, 12, TUNIC_DARK, TUNIC, 0.0, false, false)
	_add_ellipse_prism(b, Vector3(0.0, -0.256, 0.0), 0.176, 0.144, 0.174, 0.142, 0.028, 12, _le(OCHRE_DARK), _le(LEATHER_DARK), 0.0, false, false)
	# 布袍前襟两道竖向皮边
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.030 * s, -0.085, -0.132), Vector3(0.014, 0.29, 0.014), _le(OCHRE_DARK), 0.0)
	# --- 布衣躯干 ---
	_add_ellipse_prism(b, Vector3(0.0, 0.05, 0.0), 0.150, 0.114, 0.188, 0.128, 0.27, 12, TUNIC_DARK, TUNIC, 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.30, 0.0), 0.188, 0.128, 0.196, 0.122, 0.17, 12, TUNIC, TUNIC, 0.0, false)
	# 肩部布衣的浅色织边
	_add_ellipse_prism(b, Vector3(0.0, 0.428, 0.0), 0.198, 0.126, 0.196, 0.122, 0.028, 12, TUNIC_LIGHT, TUNIC, 0.0, false)

	# --- 分层皮甲：腹甲 / 肋甲 / 胸甲，逐层外扩叠压 + 皮革包边 ---
	_add_ellipse_prism(b, Vector3(0.0, 0.145, 0.0), 0.178, 0.136, 0.183, 0.143, 0.090, 12, _le(LEATHER_DARK), _le(LEATHER_MID), 0.0, true)
	_add_ellipse_prism(b, Vector3(0.0, 0.225, 0.0), 0.188, 0.145, 0.194, 0.150, 0.100, 12, _le(LEATHER_MID), _le(LEATHER_MID.lerp(LEATHER_LIGHT, 0.18)), 0.0, true)
	_add_ellipse_prism(b, Vector3(0.0, 0.315, 0.0), 0.198, 0.153, 0.196, 0.142, 0.110, 12, _le(LEATHER_MID.lerp(LEATHER_LIGHT, 0.12)), _le(LEATHER_LIGHT.lerp(LEATHER_MID, 0.35)), 0.0, true)
	# 甲片包边（略大于甲片，压在层缝上）
	_add_ellipse_prism(b, Vector3(0.0, 0.138, 0.0), 0.186, 0.144, 0.186, 0.144, 0.025, 12, _le(OCHRE_DARK), _le(LEATHER_LIGHT), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.218, 0.0), 0.196, 0.152, 0.196, 0.152, 0.025, 12, _le(OCHRE_DARK), _le(LEATHER_LIGHT), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.308, 0.0), 0.205, 0.160, 0.205, 0.160, 0.025, 12, _le(OCHRE_DARK), _le(LEATHER_LIGHT), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.408, 0.0), 0.200, 0.146, 0.198, 0.143, 0.022, 12, _le(LEATHER_MID), _le(LEATHER_DARK), 0.0, false)
	# 胸甲中线皮条（两段贴合胸甲弧面）+ 两颗铜钉；不用 V 形装饰，避免与斜挎带叠成杂乱 X
	_add_oriented_bar(b, Vector3(0.0, 0.150, -0.141), Vector3(0.0, 0.300, -0.155), 0.024, 0.007, _le(LEATHER_MID.lerp(LEATHER_DARK, 0.35)), Vector3(0.0, 0.0, -1.0))
	_add_oriented_bar(b, Vector3(0.0, 0.300, -0.155), Vector3(0.0, 0.405, -0.148), 0.024, 0.007, _le(LEATHER_MID.lerp(LEATHER_DARK, 0.35)), Vector3(0.0, 0.0, -1.0))
	b.add_ellipsoid(Vector3(0.0, 0.186, -0.148), Vector3(0.013, 0.013, 0.010), 3, 6, BRASS, BRASS_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.382, -0.154), Vector3(0.013, 0.013, 0.010), 3, 6, BRASS, BRASS_DARK)
	# 甲片铆钉（左右各两枚）
	for s: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.145 * s, 0.400, -0.104), Vector3(0.014, 0.014, 0.011), 3, 6, BRASS, BRASS_DARK)
		b.add_ellipsoid(Vector3(0.150 * s, 0.270, -0.112), Vector3(0.014, 0.014, 0.011), 3, 6, BRASS, BRASS_DARK)

	# --- 斜挎胸带（右肩到左腰）+ 铜扣 ---
	_add_oriented_bar(b, Vector3(0.130, 0.445, -0.102), Vector3(0.020, 0.310, -0.158), 0.023, 0.008, _le(LEATHER_DARK), Vector3(0.0, 0.0, -1.0))
	_add_oriented_bar(b, Vector3(0.020, 0.310, -0.158), Vector3(-0.110, 0.155, -0.115), 0.023, 0.008, _le(LEATHER_DARK), Vector3(0.0, 0.0, -1.0))
	var chest_dir := (Vector3(0.020, 0.310, -0.158) - Vector3(0.130, 0.445, -0.102)).normalized()
	var chest_side := chest_dir.cross(Vector3(0.0, 0.0, -1.0)).normalized()
	_add_oriented_bar(b, Vector3(0.020, 0.310, -0.156) - chest_side * 0.032, Vector3(0.020, 0.310, -0.156) + chest_side * 0.032, 0.012, 0.010, BRASS, Vector3(0.0, 0.0, -1.0))

	# --- 腰带 + 赭色压边 + 朱砂细腰绳 + 大铜扣（嵌朱砂） ---
	_add_ellipse_prism(b, Vector3(0.0, 0.060, 0.0), 0.176, 0.136, 0.168, 0.128, 0.068, 12, _le(LEATHER_BLACK), _le(LEATHER_DARK), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.100, 0.0), 0.174, 0.134, 0.171, 0.131, 0.027, 12, _le(LEATHER_LIGHT), _le(OCHRE), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.128, 0.0), 0.170, 0.130, 0.174, 0.134, 0.022, 12, CINNABAR_DARK, CINNABAR, 0.0, false)
	b.add_box(Vector3(0.0, 0.088, -0.142), Vector3(0.074, 0.060, 0.020), BRASS, 0.0)
	b.add_box(Vector3(0.0, 0.088, -0.154), Vector3(0.036, 0.028, 0.010), _le(LEATHER_BLACK), 0.0)
	b.add_ellipsoid(Vector3(0.0, 0.088, -0.160), Vector3(0.016, 0.016, 0.010), 3, 7, CINNABAR, CINNABAR_DARK)
	b.add_box(Vector3(0.0, 0.075, -0.150), Vector3(0.010, 0.050, 0.010), BRASS_DARK, 0.0)

	# --- 右前腰皮囊（翻盖 + 铜钉 + 缝线）---
	b.add_box(Vector3(0.128, 0.000, -0.110), Vector3(0.085, 0.105, 0.060), _le(LEATHER_MID), 0.10)
	b.add_box(Vector3(0.128, 0.052, -0.114), Vector3(0.092, 0.036, 0.066), _le(LEATHER_LIGHT), 0.10)
	b.add_box(Vector3(0.128, 0.048, -0.149), Vector3(0.062, 0.006, 0.008), _le(OCHRE_DARK), 0.10)
	b.add_ellipsoid(Vector3(0.128, 0.032, -0.151), Vector3(0.012, 0.012, 0.008), 3, 6, BRASS, BRASS_DARK)

	# --- 左前腰玉佩 + 朱砂绳 ---
	b.add_box(Vector3(-0.115, 0.050, -0.112), Vector3(0.012, 0.062, 0.012), CINNABAR, 0.0)
	b.add_ellipsoid(Vector3(-0.115, 0.008, -0.118), Vector3(0.028, 0.038, 0.018), 4, 8, JADE, JADE_DARK)
	b.add_box(Vector3(-0.115, 0.050, -0.118), Vector3(0.030, 0.014, 0.020), BRASS, 0.0)

	# --- 兜帽披肩（cowl）：深靛布料绕颈，向下展开盖住肩线 ---
	_add_ellipse_prism(b, Vector3(0.0, 0.430, 0.0), 0.168, 0.136, 0.108, 0.101, 0.100, 12, CLOAK, CLOAK_LIGHT, 0.0, true)
	_add_ellipse_prism(b, Vector3(0.0, 0.510, 0.0), 0.114, 0.106, 0.108, 0.100, 0.032, 12, _mul(CLOAK_LIGHT, 0.88), CLOAK_LIGHT, 0.0, true)
	# 领口铜扣 + 朱砂系带
	b.add_box(Vector3(0.0, 0.455, -0.132), Vector3(0.046, 0.036, 0.018), BRASS, 0.0)
	b.add_box(Vector3(0.0, 0.455, -0.142), Vector3(0.022, 0.018, 0.010), _le(LEATHER_BLACK), 0.0)
	b.add_box(Vector3(-0.070, 0.452, -0.125), Vector3(0.040, 0.012, 0.012), CINNABAR, 0.35)
	b.add_box(Vector3(0.070, 0.452, -0.125), Vector3(0.040, 0.012, 0.012), CINNABAR, -0.35)

	# --- 朱砂领巾（薄薄一圈 + 左胸短垂尾），把视线引到脸部 ---
	_add_ellipse_prism(b, Vector3(0.0, 0.470, 0.0), 0.150, 0.128, 0.120, 0.111, 0.038, 12, CINNABAR_DARK, CINNABAR, 0.0, false)
	b.add_ellipsoid(Vector3(-0.072, 0.480, -0.112), Vector3(0.032, 0.030, 0.028), 4, 8, CINNABAR, CINNABAR_DARK)
	_add_flat_cloth(b, -0.110, -0.044, 0.462, 0.330, -0.136, -0.160, 3, 4, CINNABAR, CINNABAR_DARK, _mul(CINNABAR_DARK, 0.82), 0.012)
	b.add_box(Vector3(-0.077, 0.332, -0.161), Vector3(0.064, 0.016, 0.016), _le(OCHRE_DARK), 0.0)

	_attach(_torso, b, "TorsoMesh")


# =====================================================================
# 右后腰小竹篓
# =====================================================================

func _build_basket_mesh() -> void:
	var b := LowPolyBuilder.new()
	var bx := 0.294
	var by := -0.050
	var bz := 0.190
	# 篓身：椭圆截面，上宽下窄
	_add_ellipse_prism(b, Vector3(bx, by, bz), 0.078, 0.060, 0.088, 0.070, 0.190, 10, BAMBOO_DARK, BAMBOO, 0.0, false, true)
	# 横向篾箍（交错竹色 + 轻微错位）
	for i in 4:
		var t := float(i) / 3.0
		var yy := by + 0.030 + 0.045 * float(i)
		var rx := lerpf(0.082, 0.092, t)
		var rz := lerpf(0.064, 0.074, t)
		var cc := BAMBOO_LIGHT if i % 2 == 0 else BAMBOO
		_add_ellipse_prism(b, Vector3(bx, yy, bz), rx, rz, rx, rz, 0.020, 10, cc, _mul(cc, 1.05), 0.0, false)
	# 背面纵向竹条
	for i in 6:
		var tmp := float(i) / 5.0
		var ang := lerpf(PI * 0.22, PI * 0.78, tmp)
		var px := bx + cos(ang) * 0.090
		var pz := bz + sin(ang) * 0.072
		b.add_box(Vector3(px, by + 0.095, pz), Vector3(0.012, 0.180, 0.010), BAMBOO_LIGHT if i % 2 == 0 else BAMBOO_DARK, PI * 0.5 - ang)
	# 皮革箍带 + 铜扣（肩背带）
	_add_ellipse_prism(b, Vector3(bx, by + 0.132, bz), 0.094, 0.076, 0.094, 0.076, 0.024, 10, _le(LEATHER_DARK), _le(LEATHER_MID), 0.0, false)
	b.add_box(Vector3(bx - 0.094, by + 0.144, bz), Vector3(0.018, 0.030, 0.026), BRASS, 0.0)
	# 篓口 + 卷布 + 草药
	_add_ellipse_prism(b, Vector3(bx, by + 0.186, bz), 0.094, 0.076, 0.092, 0.074, 0.026, 10, BAMBOO_LIGHT, _mul(BAMBOO_LIGHT, 1.06), 0.0, true)
	_add_ellipse_prism(b, Vector3(bx - 0.030, by + 0.200, bz), 0.031, 0.029, 0.030, 0.028, 0.120, 7, OCHRE, _mul(OCHRE, 1.10), 0.0, true)
	_add_ellipse_prism(b, Vector3(bx - 0.030, by + 0.262, bz), 0.033, 0.031, 0.033, 0.031, 0.018, 7, CINNABAR_DARK, CINNABAR, 0.0, false)
	_add_ellipse_prism(b, Vector3(bx + 0.032, by + 0.200, bz + 0.012), 0.026, 0.024, 0.025, 0.023, 0.095, 7, TUNIC_LIGHT, TUNIC, 0.0, true)
	for i in 3:
		var ang2 := 0.6 + float(i) * 1.0
		b.add_ellipsoid(Vector3(bx + cos(ang2) * 0.045, by + 0.262 + 0.012 * float(i), bz + sin(ang2) * 0.035), Vector3(0.030, 0.042, 0.018), 4, 7, HERB, HERB_DARK, ang2)
	# 侧面葫芦水壶
	var gx := bx + 0.104
	var gz := bz - 0.008
	b.add_ellipsoid(Vector3(gx, by + 0.015, gz), Vector3(0.036, 0.048, 0.033), 5, 8, BAMBOO_LIGHT, BAMBOO)
	b.add_ellipsoid(Vector3(gx, by + 0.086, gz), Vector3(0.024, 0.030, 0.023), 4, 8, BAMBOO_LIGHT, BAMBOO)
	_add_ellipse_prism(b, Vector3(gx, by + 0.064, gz), 0.021, 0.020, 0.021, 0.020, 0.016, 7, CINNABAR_DARK, CINNABAR, 0.0, false)
	b.add_box(Vector3(gx - 0.010, by + 0.126, gz), Vector3(0.040, 0.010, 0.016), _le(LEATHER_DARK), 0.0)
	_attach(_torso, b, "BasketMesh")


# =====================================================================
# 背后长剑
# =====================================================================

func _build_sword() -> void:
	var b := LowPolyBuilder.new()
	# 斜跨后背：剑鞘自左腰斜向右肩，鞘先收尖，护手与剑柄高出右肩
	var tip := Vector3(-0.205, -0.075, 0.275)
	var guard := Vector3(0.205, 0.565, 0.245)
	var face := Vector3(0.0, 0.0, 1.0)
	var dir := (guard - tip).normalized()
	var g_side := dir.cross(face).normalized()
	# 鞘尾铜包头（收尖），皮革鞘从包头内接出，保证尖端利落
	_add_tapered_bar(b, tip, tip + dir * 0.098, 0.008, 0.028, 0.006, 0.015, BRASS_DARK, face)
	# 剑鞘：皮革，向鞘尾收窄
	var sheath_start := tip + dir * 0.082
	_add_tapered_bar(b, sheath_start, guard, 0.024, 0.036, 0.011, 0.015, _le(LEATHER_DARK), face)
	# 鞘口铜件
	_add_oriented_bar(b, guard - dir * 0.085, guard - dir * 0.028, 0.040, 0.018, BRASS_DARK, face)
	_add_oriented_bar(b, guard - dir * 0.075, guard - dir * 0.050, 0.043, 0.020, BRASS, face)
	# 鞘身两道皮箍
	for t: float in [0.36, 0.66]:
		var c: Vector3 = tip.lerp(guard, float(t))
		_add_oriented_bar(b, c - dir * 0.020, c + dir * 0.020, 0.040, 0.019, _le(OCHRE), face)
		_add_oriented_bar(b, c - dir * 0.008, c + dir * 0.008, 0.043, 0.022, _le(LEATHER_LIGHT), face)
	# 护手：略弯的横挡 + 两端上翘
	_add_oriented_bar(b, guard - g_side * 0.086, guard + g_side * 0.086, 0.017, 0.022, BRASS, face)
	_add_oriented_bar(b, guard - g_side * 0.086, guard - g_side * 0.086 + dir * 0.042, 0.015, 0.020, BRASS, face)
	_add_oriented_bar(b, guard + g_side * 0.086, guard + g_side * 0.086 + dir * 0.042, 0.015, 0.020, BRASS, face)
	b.add_ellipsoid(guard, Vector3(0.030, 0.026, 0.030), 4, 8, BRASS, BRASS_DARK)
	# 握柄 + 缠带（其中一圈朱砂）+ 圆头
	var grip_start := guard + dir * 0.012
	var grip_end := guard + dir * 0.190
	_add_oriented_bar(b, grip_start, grip_end, 0.021, 0.019, _le(LEATHER_MID), face)
	for i in 4:
		var gp: Vector3 = grip_start.lerp(grip_end, 0.20 + 0.20 * float(i))
		var wrap_col: Color = CINNABAR_DARK if i == 1 else LEATHER_LIGHT
		_add_oriented_bar(b, gp - dir * 0.012, gp + dir * 0.012, 0.029, 0.023, _le(wrap_col), face)
	b.add_ellipsoid(grip_end + dir * 0.018, Vector3(0.032, 0.032, 0.030), 4, 8, BRASS, BRASS_DARK)
	# 护手处朱砂剑穗（两缕）
	for i in 2:
		var tie := guard + g_side * (0.055 + 0.016 * float(i)) - Vector3(0.0, 0.004, -0.026)
		_add_oriented_bar(b, tie, tie + Vector3(0.012 * float(i) - 0.006, -0.16 - 0.03 * float(i), 0.01), 0.012, 0.008, CINNABAR_DARK if i == 0 else CINNABAR, face)
	# 剑鞘固定皮带（斜挎，压过剑鞘，带两道小铜扣）
	_add_oriented_bar(b, Vector3(0.185, 0.495, 0.262), Vector3(-0.155, 0.085, 0.318), 0.026, 0.008, _le(LEATHER_DARK), face)
	for t2: float in [0.30, 0.62]:
		var hc: Vector3 = Vector3(0.185, 0.495, 0.262).lerp(Vector3(-0.155, 0.085, 0.318), float(t2))
		b.add_ellipsoid(hc, Vector3(0.016, 0.016, 0.012), 3, 6, BRASS, BRASS_DARK)
	_attach(_torso, b, "SwordMesh")


# =====================================================================
# 披风 + 腰带垂布
# =====================================================================

func _build_sash_and_cape() -> void:
	# --- 斗篷上段：肩后到臀下，绕背包裹 + 竖褶 ---
	_cape_1 = Node3D.new()
	_cape_1.name = "CapePivot1"
	_cape_1.position = Vector3(0.0, 0.465, 0.135)
	_torso.add_child(_cape_1)
	var cb := LowPolyBuilder.new()
	_add_cloak_panel(cb, 0.265, 0.300, 0.020, -0.420, 0.055, 0.110, 0.56, 0.92, 11, 6, CLOAK_LIGHT.lerp(CLOAK, 0.35), CLOAK, CLOAK_DARK, 2.4, 0.034)
	# 肩背皮革过肩条（压住披风上缘，给肩线一道皮边）
	_add_cloak_panel(cb, 0.268, 0.272, 0.025, -0.014, 0.060, 0.064, 0.58, 0.60, 11, 1, _le(LEATHER_DARK), _le(LEATHER_DARK), _le(LEATHER_MID), 3.0, 0.012)
	_attach(_cape_1, cb, "CapeMesh1")

	# --- 斗篷下段：内收叠进上段下摆，长度到膝上 ---
	_cape_2 = Node3D.new()
	_cape_2.name = "CapePivot2"
	_cape_2.position = Vector3(0.0, -0.405, 0.004)
	_cape_1.add_child(_cape_2)
	var cb2 := LowPolyBuilder.new()
	_add_cloak_panel(cb2, 0.294, 0.345, 0.015, -0.325, 0.098, 0.155, 0.86, 1.12, 11, 5, CLOAK.lerp(CLOAK_DARK, 0.30), CLOAK_DARK, CLOAK_DEEP, 2.8, 0.040, _le(OCHRE_DARK), 0.036, 0.045)
	# 披风下段两道竖向浅色织边（前侧缘）
	for s2: float in [-1.0, 1.0]:
		var edge_x := 0.292 * s2
		_add_oriented_bar(cb2, Vector3(edge_x, 0.010, 0.052), Vector3(0.335 * s2, -0.300, 0.120), 0.011, 0.006, CLOAK_LIGHT, Vector3(0.0, 0.0, 1.0))
	_attach(_cape_2, cb2, "CapeMesh2")

	# --- 左腰朱砂垂布（两节摆动保留 SashPivot / SashMesh） ---
	_sash_pivot = Node3D.new()
	_sash_pivot.name = "SashPivot"
	_sash_pivot.position = Vector3(-0.178, 0.100, 0.0)
	_torso.add_child(_sash_pivot)
	var sb := LowPolyBuilder.new()
	_add_flat_cloth(sb, -0.050, 0.038, 0.0, -0.360, 0.0, 0.022, 4, 6, CINNABAR_DARK, CINNABAR, _mul(CINNABAR, 0.82), 0.024)
	_add_flat_cloth(sb, -0.012, 0.062, 0.0, -0.255, 0.030, 0.044, 3, 4, _mul(CINNABAR_DARK, 0.78), CINNABAR_DARK, _mul(CINNABAR_DARK, 0.85), 0.016)
	# 腰结 + 皮革束带 + 赭色摆边
	sb.add_ellipsoid(Vector3(0.0, 0.004, 0.010), Vector3(0.046, 0.040, 0.046), 4, 8, CINNABAR, CINNABAR_DARK)
	sb.add_box(Vector3(0.0, -0.020, 0.020), Vector3(0.100, 0.024, 0.054), _le(LEATHER_DARK), 0.0)
	sb.add_box(Vector3(-0.006, -0.362, 0.028), Vector3(0.088, 0.026, 0.046), _le(OCHRE_DARK), 0.0)
	_attach(_sash_pivot, sb, "SashMesh")


# =====================================================================
# 头部 / 兜帽 / 脸部
# =====================================================================

func _build_head_mesh() -> void:
	var b := LowPolyBuilder.new()
	# 脖子
	_add_ellipse_prism(b, Vector3(0.0, -0.080, 0.0), 0.052, 0.050, 0.060, 0.056, 0.140, 10, SKIN_DARK, SKIN, 0.0, false)
	# 头 + 下颌（三段色：帽檐压暗的上半脸 → 面中暖肤色 → 下巴阴影，避免“平白面具”）
	_add_shaded_ellipsoid(b, Vector3(0.0, 0.145, -0.010), Vector3(0.094, 0.118, 0.102), 9, 14, SKIN_SHADOW, SKIN, SKIN_DARK.lerp(SKIN, 0.25), 0.54)
	b.add_ellipsoid(Vector3(0.0, 0.064, -0.022), Vector3(0.068, 0.055, 0.075), 5, 10, SKIN_DARK.lerp(SKIN, 0.35), SKIN_SHADOW.lerp(SKIN_DARK, 0.45))
	# 鼻（更小、更低的鼻梁，暖色、不高光刺眼） / 耳
	b.add_ellipsoid(Vector3(0.0, 0.132, -0.102), Vector3(0.015, 0.026, 0.019), 4, 8, SKIN.lerp(SKIN_LIGHT, 0.15), SKIN_DARK.lerp(SKIN, 0.55))
	for s: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.094 * s, 0.140, 0.004), Vector3(0.015, 0.032, 0.025), 3, 7, SKIN, SKIN_DARK)
	# 眉 / 眼（深棕而非纯黑，压在帽檐阴影下但仍可读） / 嘴
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.038 * s, 0.174, -0.100), Vector3(0.042, 0.006, 0.010), HAIR, 0.10 * s)
		b.add_ellipsoid(Vector3(0.036 * s, 0.155, -0.100), Vector3(0.018, 0.009, 0.007), 3, 7, EYE.lerp(SKIN_DARK, 0.35), EYE.lerp(SKIN_DARK, 0.15))
	b.add_box(Vector3(0.0, 0.073, -0.099), Vector3(0.036, 0.007, 0.012), Color(0.36, 0.18, 0.13), 0.0)
	# 头发：帽檐下一线额发 / 后脑（鬓角不再做粗黑竖条，交给兜帽侧片压住）
	b.add_ellipsoid(Vector3(0.0, 0.221, -0.060), Vector3(0.083, 0.034, 0.050), 4, 10, HAIR, HAIR)
	b.add_ellipsoid(Vector3(0.0, 0.110, 0.085), Vector3(0.080, 0.085, 0.035), 4, 9, HAIR, HAIR)

	# --- 兜帽：后脑壳 / 前檐 / 两侧护脸 / 垂领 / 后垂帽尖 ---
	b.add_ellipsoid(Vector3(0.0, 0.185, 0.060), Vector3(0.136, 0.160, 0.123), 8, 14, CLOAK_LIGHT, CLOAK_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.264, -0.040), Vector3(0.133, 0.062, 0.083), 6, 12, CLOAK_LIGHT, CLOAK)
	for s: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.124 * s, 0.135, 0.018), Vector3(0.034, 0.140, 0.112), 6, 10, CLOAK, CLOAK_DARK)
		b.add_ellipsoid(Vector3(0.104 * s, 0.052, 0.020), Vector3(0.040, 0.088, 0.086), 5, 9, CLOAK, CLOAK_DARK)
	# 帽檐皮革包边 + 两侧铜钉（给兜帽一圈明暗层次）
	b.add_ellipsoid(Vector3(0.0, 0.214, -0.098), Vector3(0.117, 0.014, 0.040), 3, 10, _le(LEATHER_MID), _le(LEATHER_DARK))
	for s: float in [-1.0, 1.0]:
		b.add_ellipsoid(Vector3(0.078 * s, 0.214, -0.126), Vector3(0.011, 0.011, 0.008), 3, 6, BRASS, BRASS_DARK)
	# 帽后垂尖
	b.add_ellipsoid(Vector3(0.0, 0.235, 0.135), Vector3(0.060, 0.085, 0.072), 5, 9, CLOAK, CLOAK_DARK)
	b.add_ellipsoid(Vector3(0.0, 0.292, 0.185), Vector3(0.034, 0.042, 0.048), 4, 8, CLOAK, CLOAK_DARK)
	# 帽顶一圈深色缝线（以扁椭球皮带压住，形成层次）
	b.add_ellipsoid(Vector3(0.0, 0.300, 0.050), Vector3(0.112, 0.012, 0.095), 3, 10, _le(LEATHER_DARK), _le(LEATHER_DARK))
	_attach(_head_pivot, b, "HeadMesh")

	# 兜帽侧边小挂饰（保留 HatTasselPivot 节点与摆动动画）
	_hat_tassel = Node3D.new()
	_hat_tassel.name = "HatTasselPivot"
	_hat_tassel.position = Vector3(0.139, 0.085, 0.055)
	_head_pivot.add_child(_hat_tassel)
	var hb := LowPolyBuilder.new()
	hb.add_ellipsoid(Vector3(0.0, 0.0, 0.0), Vector3(0.020, 0.022, 0.020), 3, 7, BRASS, BRASS_DARK)
	for i in 3:
		hb.add_box(Vector3(-0.012 + 0.012 * float(i), -0.075, 0.004), Vector3(0.016, 0.120 + 0.020 * float(i % 2), 0.014), CINNABAR if i != 1 else CINNABAR_DARK, 0.0)
	_attach(_hat_tassel, hb, "HatTasselMesh")


# =====================================================================
# 木矛 + 矛缨
# =====================================================================

func _build_spear(arm: Node3D) -> void:
	_spear_pivot = Node3D.new()
	_spear_pivot.name = "SpearPivot"
	_spear_pivot.position = Vector3(0.0, -0.60, -0.020)
	arm.add_child(_spear_pivot)
	var b := LowPolyBuilder.new()
	# 木矛杆：比上一版短一截、更细
	b.add_prism(Vector3(0.0, -0.460, 0.0), 0.022, 0.018, 1.550, 6, WOOD, 0.0, false)
	# 杆尾铜箍
	_add_ellipse_prism(b, Vector3(0.0, -0.485, 0.0), 0.025, 0.025, 0.023, 0.023, 0.032, 6, _le(BRASS_DARK), _le(BRASS), 0.0, false)
	# 握把缠皮 + 朱砂细绳 + 箍环
	_add_ellipse_prism(b, Vector3(0.0, -0.090, 0.0), 0.026, 0.026, 0.025, 0.025, 0.160, 7, _le(LEATHER_DARK), _le(LEATHER_MID), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, -0.020, 0.0), 0.028, 0.028, 0.028, 0.028, 0.014, 7, CINNABAR_DARK, CINNABAR, 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 0.070, 0.0), 0.027, 0.027, 0.027, 0.027, 0.018, 7, _le(BAMBOO_DARK), _le(BAMBOO), 0.0, false)
	# 矛头座：竹节 + 铜箍
	_add_ellipse_prism(b, Vector3(0.0, 1.060, 0.0), 0.026, 0.026, 0.031, 0.031, 0.036, 7, _le(LEATHER_DARK), _le(BAMBOO_DARK), 0.0, false)
	_add_ellipse_prism(b, Vector3(0.0, 1.090, 0.0), 0.030, 0.030, 0.020, 0.020, 0.070, 7, _le(BRASS_DARK), _le(BRASS), 0.0, false)
	# 叶形石 / 铁矛头 + 中脊亮面
	_add_leaf_blade(b, Vector3(0.0, 1.150, 0.0), 0.056, 0.017, 0.285, STEEL, _mul(STEEL, 1.06))
	_attach(_spear_pivot, b, "SpearMesh")

	# 朱砂矛缨（多缕，可摆动；保留节点）
	_spear_tassel = Node3D.new()
	_spear_tassel.name = "SpearTasselPivot"
	_spear_tassel.position = Vector3(0.0, 1.060, 0.046)
	_spear_pivot.add_child(_spear_tassel)
	var tb := LowPolyBuilder.new()
	tb.add_box(Vector3(0.0, 0.0, -0.022), Vector3(0.020, 0.026, 0.052), _le(LEATHER_DARK), 0.0)
	tb.add_box(Vector3(0.0, 0.0, 0.0), Vector3(0.104, 0.050, 0.056), CINNABAR, 0.0)
	for i in 4:
		tb.add_box(Vector3(-0.036 + 0.024 * float(i), -0.110 - 0.018 * float(i % 2), 0.010), Vector3(0.024, 0.210 + 0.035 * float(i % 2), 0.024), CINNABAR if i % 2 == 0 else CINNABAR_DARK, 0.0)
	_attach(_spear_tassel, tb, "SpearTasselMesh")


# =====================================================================
# 动画
# =====================================================================

## 由 player.gd 每帧调用：speed 为水平速度（m/s），gathering 为采集动作进行中。
func animate(delta: float, speed: float, gathering: bool) -> void:
	if _model == null or _torso == null or _head_pivot == null or _leg_l == null or _leg_r == null or _knee_l == null or _knee_r == null or _arm_l == null or _arm_r == null or _elbow_l == null or _elbow_r == null or _spear_pivot == null or _cape_1 == null or _cape_2 == null or _sash_pivot == null or _spear_tassel == null or _hat_tassel == null:
		return
	_time += delta
	var moving := clampf(speed / 6.0, 0.0, 1.0)
	_walk_blend = move_toward(_walk_blend, moving, delta * 5.5)
	var run_target := clampf((speed - 4.6) / 1.4, 0.0, 1.0)
	_run_blend = move_toward(_run_blend, run_target if moving > 0.05 else 0.0, delta * 4.0)
	_gather_blend = move_toward(_gather_blend, 1.0 if gathering else 0.0, delta * 9.0)
	if moving > 0.02:
		_walk_phase += delta * (4.5 + 3.9 * moving + 2.3 * _run_blend)
	var w := _walk_blend
	var r := _run_blend
	var g := _gather_blend
	var step := sin(_walk_phase)
	var cos_step := cos(_walk_phase)
	var idle := sin(_time * 1.9)

	# --- 双腿：髋摆 + 膝盖弯曲（跑步更大步幅与抬膝） ---
	var leg_amp := (0.54 + 0.18 * r) * w * (1.0 - g * 0.62)
	var leg_swing := step * leg_amp
	_leg_l.rotation.x = leg_swing + 0.16 * g
	_leg_r.rotation.x = -leg_swing + 0.10 * g
	var knee_base := (0.09 + 0.10 * r) * w
	var knee_l := knee_base + (0.56 + 0.28 * r) * w * maxf(0.0, cos_step) * (1.0 - g * 0.4)
	var knee_r := knee_base + (0.56 + 0.28 * r) * w * maxf(0.0, -cos_step) * (1.0 - g * 0.4)
	_knee_l.rotation.x = -(knee_l + 0.50 * g)
	_knee_r.rotation.x = -(knee_r + 0.46 * g)

	# --- 躯干：前倾、反向扭腰、呼吸起伏、采集深俯身 ---
	_torso.rotation.x = -0.030 * w - 0.095 * r + idle * 0.010 * (1.0 - w) - 0.46 * g + sin(_time * 11.0) * 0.03 * g
	_torso.rotation.y = step * 0.060 * w
	_torso.rotation.z = step * 0.020 * w
	_torso.scale = Vector3(1.0, 1.0 + idle * 0.008 * (1.0 - w), 1.0)

	# --- 双臂：左臂与左腿反向摆动、采集前伸；右臂持矛小幅摆动 ---
	var arm_swing := step * (0.46 + 0.20 * r) * w * (1.0 - g)
	var reach := g * (0.95 + sin(_time * 11.0) * 0.22)
	_arm_l.rotation.x = -arm_swing + reach + idle * 0.028 * (1.0 - w) - 0.04
	_arm_l.rotation.z = 0.07 + 0.18 * g
	_elbow_l.rotation.x = -0.22 - 0.26 * maxf(0.0, -step) * w * (1.0 - g) - 0.12 * g + idle * 0.02
	_arm_r.rotation.x = arm_swing * 0.30 + 0.12 - 0.10 * g + idle * 0.016
	_arm_r.rotation.z = -0.08 - 0.04 * g
	_elbow_r.rotation.x = -0.32 - 0.08 * w - 0.06 * g
	# 让木矛保持接近竖直（抵消手臂摆动）
	_spear_pivot.rotation.x = -(_arm_r.rotation.x + _elbow_r.rotation.x) * 0.82 + 0.03
	_spear_pivot.rotation.z = 0.045 - _arm_r.rotation.z * 0.5

	# --- 头：轻微点头 / 低头采集 / 呼吸 ---
	_head_pivot.rotation.x = 0.025 * w + 0.04 * r - 0.12 * g + idle * 0.012 * (1.0 - w)
	_head_pivot.rotation.y = -step * 0.03 * w

	# --- 重心起伏：脚步两次起伏 + 待机极小幅呼吸 + 采集下蹲 ---
	var bob := (0.022 + 0.016 * r) * absf(step) * w
	_model.position.y = idle * 0.006 * (1.0 - w * 0.6) + bob - 0.085 * g
	_model.rotation.x = -0.028 * w - 0.040 * r
	_model.position.z = 0.0

	# --- 披风 / 腰带垂布 / 矛缨 / 帽饰 ---
	var flutter := sin(_time * 1.7) * 0.04
	var stride_sway := sin(_walk_phase * 2.0) * 0.08 * w
	_cape_1.rotation.x = -(0.030 + 0.13 * w + 0.19 * r) - flutter - stride_sway * 0.55
	_cape_1.rotation.z = sin(_time * 1.3 + 0.7) * 0.032 + sin(_walk_phase) * 0.024 * w
	_cape_2.rotation.x = -(0.028 + 0.13 * w + 0.17 * r) - sin(_time * 2.1 + 1.1) * 0.055 - sin(_walk_phase * 2.0 - 0.8) * 0.09 * w
	_cape_2.rotation.z = sin(_time * 1.5 + 0.4) * 0.045 + sin(_walk_phase + 0.6) * 0.028 * w
	_sash_pivot.rotation.x = 0.10 + 0.16 * w + sin(_time * 2.0 + 0.5) * 0.10 + sin(_walk_phase * 2.0 + 0.4) * 0.15 * w
	_sash_pivot.rotation.z = -0.10 + sin(_time * 1.6) * 0.06 - 0.08 * w
	_spear_tassel.rotation.x = 0.10 + 0.24 * w + sin(_time * 2.4) * 0.10 + sin(_walk_phase * 2.0) * 0.12 * w
	_spear_tassel.rotation.z = sin(_time * 2.0 + 0.6) * 0.10
	_hat_tassel.rotation.x = sin(_time * 2.2 + 0.3) * 0.14 + 0.12 * w
	_hat_tassel.rotation.z = sin(_time * 1.8 + 0.9) * 0.08 + 0.05 * w
