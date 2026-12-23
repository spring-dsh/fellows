class_name HudIcon
extends Control

## 物资 / HUD 图标：全部用程序化 _draw() 绘制，不引入额外贴图资源。

var item_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_item(id: String) -> void:
	if id == item_id:
		return
	item_id = id
	queue_redraw()


func _draw() -> void:
	if item_id == "":
		return
	var s := minf(size.x, size.y) / 40.0
	var c := size * 0.5
	match item_id:
		"gui_mu":
			_draw_log(c, s, -0.55)
			_draw_log(c + Vector2(-4.0, 6.0) * s, s * 0.82, 0.35)
		"gui_guo":
			_draw_berry(c, s)
		"shi_tou":
			_draw_stone(c, s)
		"ge_ma":
			_draw_fiber(c, s)
		"zhu_yu":
			_draw_herb(c, s)
		"sui_shi":
			_draw_flint(c, s)
		"tong_kuang":
			_draw_copper(c, s)
		_:
			draw_circle(c, 8.0 * s, Color(0.8, 0.8, 0.8))


func _draw_log(c: Vector2, s: float, ang: float) -> void:
	var dir := Vector2(cos(-0.6 + ang), sin(-0.6 + ang))
	var nrm := Vector2(-dir.y, dir.x)
	var a := c - dir * 13.0 * s
	var b := c + dir * 11.0 * s
	draw_line(a, b, Color(0.34, 0.20, 0.08), 10.5 * s, true)
	draw_line(a, b, Color(0.58, 0.37, 0.17), 7.5 * s, true)
	draw_line(a + nrm * 1.2 * s, b + nrm * 1.2 * s, Color(0.70, 0.48, 0.24), 1.6 * s, true)
	draw_line(a - nrm * 2.4 * s, b - nrm * 2.4 * s, Color(0.30, 0.18, 0.07), 1.4 * s, true)
	# 截面年轮
	draw_circle(b, 5.2 * s, Color(0.82, 0.64, 0.38))
	draw_circle(b, 3.4 * s, Color(0.66, 0.47, 0.26))
	draw_circle(b, 1.6 * s, Color(0.50, 0.32, 0.16))


func _draw_berry(c: Vector2, s: float) -> void:
	draw_line(c + Vector2(0, 2) * s, c + Vector2(3, -12) * s, Color(0.32, 0.42, 0.20), 2.0 * s, true)
	# 叶片
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(3, -10) * s, c + Vector2(12, -14) * s, c + Vector2(9, -6) * s,
	]), Color(0.30, 0.50, 0.24))
	var pos := [Vector2(-6, 3), Vector2(4, 4), Vector2(-1, 10), Vector2(-2, -2)]
	var cols := [Color(0.96, 0.70, 0.20), Color(0.88, 0.58, 0.14), Color(0.99, 0.80, 0.30), Color(1.0, 0.84, 0.40)]
	for i in pos.size():
		var p: Vector2 = c + (pos[i] as Vector2) * s
		draw_circle(p, 5.2 * s, cols[i])
		draw_circle(p + Vector2(-1.5, -1.6) * s, 1.6 * s, Color(1.0, 0.95, 0.72, 0.85))


func _draw_stone(c: Vector2, s: float) -> void:
	var poly := PackedVector2Array([
		c + Vector2(-13, 5) * s, c + Vector2(-9, -8) * s, c + Vector2(1, -12) * s,
		c + Vector2(12, -5) * s, c + Vector2(13, 6) * s, c + Vector2(3, 12) * s, c + Vector2(-8, 11) * s,
	])
	draw_colored_polygon(poly, Color(0.40, 0.44, 0.45))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-9, -8) * s, c + Vector2(1, -12) * s, c + Vector2(12, -5) * s,
		c + Vector2(2, 1) * s, c + Vector2(-7, -1) * s,
	]), Color(0.62, 0.66, 0.65))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(2, 1) * s, c + Vector2(12, -5) * s, c + Vector2(13, 6) * s, c + Vector2(3, 12) * s,
	]), Color(0.48, 0.52, 0.52))
	draw_line(c + Vector2(-6, 4) * s, c + Vector2(2, 7) * s, Color(0.28, 0.32, 0.33), 1.4 * s, true)


func _draw_fiber(c: Vector2, s: float) -> void:
	for i in 5:
		var x := -10.0 + float(i) * 5.0
		var a := c + Vector2(x * s, 14.0 * s)
		var b := c + Vector2((x * 1.5 + 3.0) * s, -12.0 * s)
		var mid := c + Vector2((x + 2.0) * s, 1.0 * s)
		var col := Color(0.34, 0.52, 0.22) if i % 2 == 0 else Color(0.48, 0.64, 0.30)
		draw_line(a, mid, col, 2.4 * s, true)
		draw_line(mid, b, col.lightened(0.12), 2.0 * s, true)
	# 束带
	draw_line(c + Vector2(-10, 3) * s, c + Vector2(10, 1) * s, Color(0.52, 0.36, 0.18), 3.0 * s, true)


func _draw_herb(c: Vector2, s: float) -> void:
	draw_line(c + Vector2(0, 13) * s, c + Vector2(0, -10) * s, Color(0.32, 0.46, 0.22), 2.4 * s, true)
	for i in 3:
		var side := -1.0 if i % 2 == 0 else 1.0
		var y := -4.0 + float(i) * 5.0
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, y) * s,
			c + Vector2(side * 12.0, (y - 5.0)) * s,
			c + Vector2(side * 9.0, (y + 2.5)) * s,
		]), Color(0.34, 0.60, 0.28) if i % 2 == 0 else Color(0.46, 0.70, 0.34))
	# 淡金花穗
	for i in 3:
		draw_circle(c + Vector2((float(i) - 1.0) * 4.0, -12.0 - float(i % 2) * 2.0) * s, 2.6 * s, Color(0.94, 0.86, 0.46))
	draw_circle(c + Vector2(0, -13) * s, 2.0 * s, Color(1.0, 0.96, 0.68))


func _draw_flint(c: Vector2, s: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-4, -13) * s, c + Vector2(8, -8) * s, c + Vector2(11, 5) * s,
		c + Vector2(1, 13) * s, c + Vector2(-11, 6) * s, c + Vector2(-10, -6) * s,
	]), Color(0.22, 0.25, 0.31))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-4, -13) * s, c + Vector2(8, -8) * s, c + Vector2(2, 0) * s, c + Vector2(-10, -6) * s,
	]), Color(0.40, 0.45, 0.53))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(2, 0) * s, c + Vector2(11, 5) * s, c + Vector2(1, 13) * s,
	]), Color(0.32, 0.36, 0.44))
	draw_line(c + Vector2(-8, -6) * s, c + Vector2(1, -11) * s, Color(0.72, 0.78, 0.86), 1.6 * s, true)
	draw_circle(c + Vector2(7, -2) * s, 1.8 * s, Color(0.95, 0.80, 0.42))


func _draw_copper(c: Vector2, s: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-12, 5) * s, c + Vector2(-8, -7) * s, c + Vector2(2, -11) * s,
		c + Vector2(11, -4) * s, c + Vector2(12, 7) * s, c + Vector2(1, 12) * s,
	]), Color(0.34, 0.35, 0.34))
	# 铜矿块
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-7, 4) * s, c + Vector2(-3, -4) * s, c + Vector2(5, -2) * s,
		c + Vector2(7, 5) * s, c + Vector2(0, 9) * s,
	]), Color(0.82, 0.46, 0.19))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-3, -4) * s, c + Vector2(5, -2) * s, c + Vector2(2, 3) * s, c + Vector2(-5, 2) * s,
	]), Color(0.96, 0.64, 0.30))
	# 青蓝矿脉
	draw_line(c + Vector2(-6, 6) * s, c + Vector2(-1, 1) * s, Color(0.35, 0.92, 1.0), 2.2 * s, true)
	draw_line(c + Vector2(-1, 1) * s, c + Vector2(4, 3) * s, Color(0.55, 0.96, 1.0), 1.8 * s, true)
	draw_circle(c + Vector2(-1, 1) * s, 2.0 * s, Color(0.75, 0.98, 1.0))
