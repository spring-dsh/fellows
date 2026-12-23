class_name LowPolyBuilder
extends RefCounted

## 低多边形平面着色网格构建器：逐面法线与顶点色，供资源点占位模型使用。
## 与地形同风格（无贴图、顶点色、平直着色）。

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


## 带逐顶点颜色的三角面（用于草叶 / 花瓣等颜色渐变）。
func add_triangle_colors(a: Vector3, b: Vector3, c: Vector3, color_a: Color, color_b: Color, color_c: Color, outward: Vector3 = Vector3.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	if outward != Vector3.ZERO and n.dot(outward) < 0.0:
		var tmp := b
		b = c
		c = tmp
		var tc := color_b
		color_b = color_c
		color_c = tc
		n = -n
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	normals.append(n)
	normals.append(n)
	normals.append(n)
	colors.append(color_a)
	colors.append(color_b)
	colors.append(color_c)


## 带逐顶点颜色的四边面（拆成两个三角面）。
func add_quad_colors(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color_a: Color, color_b: Color, color_c: Color, color_d: Color, outward: Vector3 = Vector3.ZERO) -> void:
	add_triangle_colors(a, b, c, color_a, color_b, color_c, outward)
	add_triangle_colors(a, c, d, color_a, color_c, color_d, outward)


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
